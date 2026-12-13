"""Time and peak-memory measurement for the 14 MB specification runs.

What it does, per case and per sample:

* runs the built ``examples/spec-probe`` as a real process — the native executable
  directly, and the wasm / wasm-gc artifacts through ``moonrun`` (the host that
  actually runs wasm);
* opens a handle to that process before waiting, so ``PeakWorkingSetSize`` can be
  read from the operating system after it exits;
* reads the probe's own in-program timing from the JSON line it prints.

Machine identity is printed first, so a table is always attributable to a host.

``native`` peaks are the program's own. ``wasm`` / ``wasm-gc`` peaks are the
``moonrun`` process, which contains the wasm program plus its runtime; they are
labelled that way rather than being presented as the program alone.

Run: ``python scripts/measure_spec_perf.py``
"""

from __future__ import annotations

import ctypes
import json
import os
import platform
import shutil
import statistics
import subprocess
import sys
import time
from ctypes import wintypes
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CORPUS = ROOT / "_build" / "spec-corpus"
SAMPLES = 5
SYNTHETIC_CHARS = 14_400_000

ARTIFACTS = {
    "native": ROOT / "_build" / "native" / "debug" / "build" / "examples" / "spec-probe" / "spec-probe.exe",
    "wasm": ROOT / "_build" / "wasm" / "debug" / "build" / "examples" / "spec-probe" / "spec-probe.wasm",
    "wasm-gc": ROOT / "_build" / "wasm-gc" / "debug" / "build" / "examples" / "spec-probe" / "spec-probe.wasm",
}

ARCHIVES = [
    "api.github.com.2022-11-28.json",
    "api.github.com.2026-03-10.json",
]


class PROCESS_MEMORY_COUNTERS(ctypes.Structure):
    _fields_ = [
        ("cb", wintypes.DWORD),
        ("PageFaultCount", wintypes.DWORD),
        ("PeakWorkingSetSize", ctypes.c_size_t),
        ("WorkingSetSize", ctypes.c_size_t),
        ("QuotaPeakPagedPoolUsage", ctypes.c_size_t),
        ("QuotaPagedPoolUsage", ctypes.c_size_t),
        ("QuotaPeakNonPagedPoolUsage", ctypes.c_size_t),
        ("QuotaNonPagedPoolUsage", ctypes.c_size_t),
        ("PagefileUsage", ctypes.c_size_t),
        ("PeakPagefileUsage", ctypes.c_size_t),
    ]


PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
PROCESS_VM_READ = 0x0010


def machine_info() -> str:
    cpu = platform.processor() or platform.machine()
    cores = os.cpu_count()
    ram = "unknown"
    if sys.platform == "win32":
        class MEMORYSTATUSEX(ctypes.Structure):
            _fields_ = [
                ("dwLength", wintypes.DWORD),
                ("dwMemoryLoad", wintypes.DWORD),
                ("ullTotalPhys", ctypes.c_ulonglong),
                ("ullAvailPhys", ctypes.c_ulonglong),
                ("ullTotalPageFile", ctypes.c_ulonglong),
                ("ullAvailPageFile", ctypes.c_ulonglong),
                ("ullTotalVirtual", ctypes.c_ulonglong),
                ("ullAvailVirtual", ctypes.c_ulonglong),
                ("ullAvailExtendedVirtual", ctypes.c_ulonglong),
            ]

        status = MEMORYSTATUSEX()
        status.dwLength = ctypes.sizeof(status)
        if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
            ram = f"{status.ullTotalPhys / (1024 ** 3):.1f} GiB"
    return f"{platform.platform()} | {cpu} | {cores} logical cores | RAM {ram}"


def find_moonrun() -> str:
    found = shutil.which("moonrun")
    if found:
        return found
    candidate = Path.home() / ".moon" / "bin" / ("moonrun.exe" if sys.platform == "win32" else "moonrun")
    if candidate.is_file():
        return str(candidate)
    raise SystemExit("moonrun not found; it ships with the MoonBit toolchain")


def build(target: str) -> None:
    done = subprocess.run(
        ["moon", "build", "--target", target, "examples/spec-probe"],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )
    if done.returncode != 0:
        raise SystemExit(f"build for {target} failed:\n{done.stdout}{done.stderr}")


def open_process(pid: int) -> int:
    handle = ctypes.windll.kernel32.OpenProcess(
        PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_VM_READ, False, pid
    )
    if not handle:
        raise SystemExit(f"OpenProcess failed for pid {pid}")
    return handle


def peak_working_set(handle: int) -> int | None:
    counters = PROCESS_MEMORY_COUNTERS()
    counters.cb = ctypes.sizeof(counters)
    ok = ctypes.windll.psapi.GetProcessMemoryInfo(handle, ctypes.byref(counters), counters.cb)
    if not ok:
        return None
    return int(counters.PeakWorkingSetSize)


def run_sample(command: list[str]) -> tuple[int | None, dict | None, str]:
    process = subprocess.Popen(
        command,
        cwd=ROOT,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    handle = open_process(process.pid)
    try:
        out, err = process.communicate()
        peak = peak_working_set(handle)
    finally:
        ctypes.windll.kernel32.CloseHandle(handle)
    payload = None
    for line in out.splitlines():
        line = line.strip()
        if line.startswith("{"):
            try:
                payload = json.loads(line)
            except json.JSONDecodeError:
                pass
    if payload is None:
        raise SystemExit(f"probe produced no JSON:\n{out}\n{err}")
    return peak, payload, err.strip()


def main() -> None:
    if sys.platform != "win32":
        print("measure_spec_perf: skipped, reads PeakWorkingSetSize (Windows only)")
        return
    print(f"machine: {machine_info()}")
    print(f"samples per case: {SAMPLES}")
    print()

    moonrun = find_moonrun()
    for target in ("native", "wasm", "wasm-gc"):
        if not ARTIFACTS[target].is_file():
            build(target)
    print(f"moonrun: {moonrun}")
    print()

    cases: list[tuple[str, list[str], str]] = []
    for name in ARCHIVES:
        path = CORPUS / name
        if not path.is_file():
            print(f"skip {name}: not downloaded (see docs for the fixed commit)")
            continue
        cases.append(("native", [str(ARTIFACTS["native"]), str(path)], name))
        cases.append(("wasm", [moonrun, str(ARTIFACTS["wasm"]), str(path)], name))
    synthetic = ["--synthetic", str(SYNTHETIC_CHARS)]
    cases.append(("native", [str(ARTIFACTS["native"]), *synthetic], f"synthetic {SYNTHETIC_CHARS} chars"))
    cases.append(("wasm", [moonrun, str(ARTIFACTS["wasm"]), *synthetic], f"synthetic {SYNTHETIC_CHARS} chars"))
    cases.append(("wasm-gc", [moonrun, str(ARTIFACTS["wasm-gc"]), *synthetic], f"synthetic {SYNTHETIC_CHARS} chars"))

    print("| backend | input | bytes | topics | refs | ms (5 samples) | median ms | peak MiB |")
    print("| --- | --- | --- | --- | --- | --- | --- | --- |")
    for target, command, label in cases:
        times: list[int] = []
        peaks: list[int] = []
        payload: dict | None = None
        for _ in range(SAMPLES):
            time.sleep(0.2)
            peak, sample, _err = run_sample(command)
            payload = sample
            if peak is not None:
                peaks.append(peak)
            times.append(int(sample["ms"]))
        assert payload is not None
        peak_text = f"{max(peaks) / (1024 * 1024):.1f}" if peaks else "n/a"
        if target != "native":
            peak_text += "*"
        print(
            f"| {target} | {label} | {payload['bytes']:,} | {payload['topics']} | "
            f"{payload['refs']} | {' / '.join(str(t) for t in times)} | "
            f"{statistics.median(times):.0f} | {peak_text} |"
        )
    print()
    print(
        "* wasm / wasm-gc peaks are the moonrun process (program + runtime), not the "
        "wasm program alone; native peaks are the program itself."
    )


if __name__ == "__main__":
    sys.exit(main())
