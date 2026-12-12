"""Re-measure the built artifact sizes the README quotes.

Builds the documented targets (including the wasm / wasm-gc test bundles) and prints
one row per artifact, so the size table in the README can be regenerated instead of
copied by hand. Sizes are file sizes in bytes; debug builds unless the row says
release.

Run: ``python scripts/measure_sizes.py``
"""

from __future__ import annotations

import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]

# (target label, moon command that produces the artifact, artifact relative to _build)
ARTIFACTS = [
    (
        "wasm",
        ["test", "--target", "wasm", "--build-only"],
        "wasm/debug/test/remote/remote.blackbox_test.wasm",
    ),
    (
        "wasm",
        ["test", "--target", "wasm", "--build-only"],
        "wasm/debug/test/audit/audit.blackbox_test.wasm",
    ),
    (
        "wasm",
        ["build", "--target", "wasm", "examples/remote-probe"],
        "wasm/debug/build/examples/remote-probe/remote-probe.wasm",
    ),
    (
        "wasm (release)",
        ["build", "--target", "wasm", "--release", "examples/remote-probe"],
        "wasm/release/build/examples/remote-probe/remote-probe.wasm",
    ),
    (
        "wasm",
        ["build", "--target", "wasm", "examples/demo"],
        "wasm/debug/build/examples/demo/demo.wasm",
    ),
    (
        "wasm-gc",
        ["test", "--target", "wasm-gc", "--build-only"],
        "wasm-gc/debug/test/audit/audit.blackbox_test.wasm",
    ),
    (
        "wasm-gc",
        ["build", "--target", "wasm-gc", "examples/demo"],
        "wasm-gc/debug/build/examples/demo/demo.wasm",
    ),
    (
        "js",
        ["build", "--target", "js", "examples/demo"],
        "js/debug/build/examples/demo/demo.js",
    ),
    (
        "native",
        ["build", "--target", "native", "cmd/moon-facet"],
        "native/debug/build/cmd/moon-facet/moon-facet.exe",
    ),
]


def main() -> None:
    print("| target | artifact | bytes | MiB |")
    print("| --- | --- | --- | --- |")
    done: set[tuple[str, ...]] = set()
    for target, build_args, relative in ARTIFACTS:
        key = tuple(build_args)
        if key not in done:
            done.add(key)
            result = subprocess.run(
                ["moon", *build_args], cwd=ROOT, text=True, capture_output=True, check=False
            )
            if result.returncode != 0:
                raise SystemExit(f"{' '.join(build_args)} failed:\n{result.stdout}{result.stderr}")
        path = ROOT / "_build" / relative
        if not path.is_file():
            print(f"| {target} | `{relative}` | missing | missing |")
            continue
        size = path.stat().st_size
        print(f"| {target} | `{relative}` | {size:,} | {size / (1024 * 1024):.2f} |")
    print()
    print(
        "note: the 14 MB figure elsewhere in the docs is the size of the GitHub REST "
        "specification corpus used for trend experiments, not a build artifact."
    )


if __name__ == "__main__":
    main()
