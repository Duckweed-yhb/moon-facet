"""Isolated measurement of response-body residency, one fresh process per case.

Why an isolated measurement: the fetch layer reads a response body chunk by chunk
and stops as soon as the accepted bytes would exceed ``max_bytes``. That bounds what
is *resident*, which is a different claim from "the transfer is streamed", and it
cannot be shown by watching one process: the runtime, the TLS stack and the HTTP
client all contribute a constant baseline.

Method:

* the measurer serves a body of exactly N bytes from a local HTTP server, so the
  body is the only variable and no public network is involved;
* every case runs ``examples/mem-probe`` in a **new** process, which calls
  ``fetch_text`` with an explicit cap and prints only the accepted size;
* a handle to the child is opened before waiting, so the process object outlives
  its exit and ``PeakWorkingSetSize`` can be read afterwards from the operating
  system — an OS high-water mark, not a sample and not a self-report;
* a baseline case runs the same program without fetching, and every reported
  number is that case's peak minus the baseline peak.

Windows only (``GetProcessMemoryInfo``); elsewhere it prints a skip line and exits
0, because CI must not depend on this measurement.

Run: ``python scripts/measure_memory.py``
"""

from __future__ import annotations

import ctypes
import http.server
import json
import subprocess
import sys
import threading
from ctypes import wintypes
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
KIB = 1024
MIB = 1024 * 1024


# (label, body bytes, max_bytes cap)
CASES = [
    ("256 KiB body, 64 MiB cap", 256 * KIB, 64 * MIB),
    ("1 MiB body, 64 MiB cap", 1 * MIB, 64 * MIB),
    ("4 MiB body, 64 MiB cap", 4 * MIB, 64 * MIB),
    ("16 MiB body, 64 MiB cap", 16 * MIB, 64 * MIB),
    ("16 MiB body, 1 MiB cap", 16 * MIB, 1 * MIB),
    ("64 MiB body, 1 MiB cap", 64 * MIB, 1 * MIB),
]


class BodyHandler(http.server.BaseHTTPRequestHandler):
    """Serve exactly ``handler.body`` bytes of plain text."""

    body = b""
    protocol_version = "HTTP/1.1"

    def do_GET(self) -> None:  # noqa: N802 - BaseHTTPRequestHandler API
        payload = self.body
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        # Write in blocks so a large body is not copied into one buffer. A client
        # that hits its own byte cap closes the connection mid-body — that is the
        # behaviour under measurement — so a reset here is expected and ignored.
        block = 64 * KIB
        try:
            for start in range(0, len(payload), block):
                self.wfile.write(payload[start : start + block])
        except (ConnectionResetError, BrokenPipeError):
            pass

    def log_message(self, *_args: object) -> None:
        """Keep the measurement output clean."""


class QuietServer(http.server.ThreadingHTTPServer):
    """A threaded server that stays silent when the client hangs up early.

    A client that stops at its byte cap resets the connection, and the handler
    thread then fails while reading the next request line. That is expected here,
    so it must not print a traceback into the measurement output.
    """

    def handle_error(self, request, client_address) -> None:
        error = sys.exc_info()[1]
        if isinstance(error, (ConnectionResetError, BrokenPipeError)):
            return
        super().handle_error(request, client_address)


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


def open_process(pid: int) -> int:
    """Open a handle kept until the child's counters are read.

    The open handle is what keeps the process object alive after exit, so the peak
    working set can be read once the work is done instead of being sampled while
    the child is still starting up.
    """
    handle = ctypes.windll.kernel32.OpenProcess(
        PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_VM_READ, False, pid
    )
    if not handle:
        raise SystemExit(f"OpenProcess failed for pid {pid}")
    return handle


def peak_working_set(handle: int) -> int | None:
    """Peak working set of an already-opened process handle."""
    counters = PROCESS_MEMORY_COUNTERS()
    counters.cb = ctypes.sizeof(counters)
    ok = ctypes.windll.psapi.GetProcessMemoryInfo(
        handle, ctypes.byref(counters), counters.cb
    )
    if not ok:
        return None
    return int(counters.PeakWorkingSetSize)


def close_process(handle: int) -> None:
    ctypes.windll.kernel32.CloseHandle(handle)


def build_probe() -> Path:
    built = subprocess.run(
        ["moon", "build", "--target", "native", "examples/mem-probe", "--output-json"],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )
    if built.returncode != 0:
        raise SystemExit(built.stdout + built.stderr)
    for line in built.stdout.splitlines():
        try:
            message = json.loads(line)
        except json.JSONDecodeError:
            continue
        if message.get("$message_type") == "artifact":
            return (
                ROOT
                / "_build"
                / "native"
                / "debug"
                / "build"
                / "examples"
                / "mem-probe"
                / Path(message["path"]).name
            )
    raise SystemExit(f"no mem-probe artifact in:\n{built.stdout}")


def run_case(executable: Path, url: str, cap: int) -> tuple[int | None, str]:
    process = subprocess.Popen(
        [str(executable), url, str(cap)],
        cwd=ROOT,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    handle = open_process(process.pid)
    try:
        output, _ = process.communicate()
        peak = peak_working_set(handle)
    finally:
        close_process(handle)
    return peak, output.strip()


def main() -> None:
    if sys.platform != "win32":
        print(
            "measure_memory: skipped, this measurement uses GetProcessMemoryInfo (Windows only)"
        )
        return

    executable = build_probe()
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), BodyHandler)
    port = server.server_address[1]
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        baseline, baseline_out = run_case(executable, f"http://127.0.0.1:{port}/none", 0)
        if baseline is None:
            raise SystemExit("could not read the baseline peak working set")
        print(f"baseline (no fetch): peak {baseline / MIB:.2f} MiB  [{baseline_out}]")
        print()
        print("| case | peer body | cap | outcome | peak MiB | over baseline MiB |")
        print("| --- | --- | --- | --- | --- | --- |")
        rows = []
        for label, body_bytes, cap in CASES:
            BodyHandler.body = b"x" * body_bytes
            url = f"http://127.0.0.1:{port}/body.txt"
            peak, output = run_case(executable, url, cap)
            if peak is None:
                raise SystemExit(f"could not read peak working set for {label}")
            delta = (peak - baseline) / MIB
            rows.append((label, body_bytes, cap, output, peak, delta))
            print(
                f"| {label} | {body_bytes / MIB:.2f} MiB | {cap / MIB:.0f} MiB | "
                f"{output} | {peak / MIB:.2f} | {delta:.2f} |"
            )
        print()
        accepted = [r for r in rows if r[3].startswith("ok")]
        oversized = [r for r in rows if r[3].startswith("err")]
        print(f"accepted cases: {len(accepted)}, oversized cases: {len(oversized)}")
        for label, body_bytes, cap, _output, _peak, delta in oversized:
            print(
                f"oversized {label}: peer offered {body_bytes / MIB:.2f} MiB, rejected, "
                f"residency over baseline {delta:.2f} MiB (cap {cap / MIB:.0f} MiB)"
            )
        print()
        print(
            "note: an accepted N-byte body is resident as a growable read buffer plus "
            "the decoded text, and the buffer doubles while it grows, so at these sizes "
            "it costs about 4N over baseline; the oversized rows matter more, because "
            "there residency is set by the cap, not by how much the peer still wanted "
            "to send."
        )
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
