"""Cross-platform acceptance check for the native moon-facet CLI."""

from __future__ import annotations

import os
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def run(args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, cwd=ROOT, text=True, capture_output=True, check=False)


def require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(message)


def main() -> None:
    built = run(["moon", "build", "--target", "native", "cmd/moon-facet"])
    require(built.returncode == 0, built.stdout + built.stderr)
    suffix = ".exe" if os.name == "nt" else ""
    executable = ROOT / "_build" / "native" / "debug" / "build" / "cmd" / "moon-facet" / f"moon-facet{suffix}"
    require(executable.is_file(), f"CLI artifact not found: {executable}")

    source = ROOT / "examples" / "manuals" / "source.md"
    target = ROOT / "examples" / "manuals" / "target.md"
    gap = run([str(executable), str(source), str(target), "--json"])
    require(gap.returncode == 1, f"expected gap exit 1, got {gap.returncode}: {gap.stdout}{gap.stderr}")
    require('"topic_id":"rollback"' in gap.stdout, gap.stdout)

    baseline = ROOT / "examples" / "manuals" / "baseline.txt"
    accepted = run([str(executable), str(source), str(target), "--baseline", str(baseline)])
    require(accepted.returncode == 0, accepted.stdout + accepted.stderr)

    stale = run([str(executable), str(source), str(source), "--baseline", str(baseline)])
    require(stale.returncode == 2, f"expected stale baseline exit 2, got {stale.returncode}")
    require("stale baseline topic ids: rollback" in stale.stdout, stale.stdout)

    clean = run([str(executable), str(source), str(source)])
    require(clean.returncode == 0, clean.stdout + clean.stderr)
    require("4/4 topics covered" in clean.stdout, clean.stdout)

    with tempfile.TemporaryDirectory(prefix="moon-facet-") as directory:
        malformed = Path(directory) / "bad.md"
        malformed.write_text("# Bad {#has space}\n", encoding="utf-8")
        invalid = run([str(executable), str(source), str(malformed)])
        require(invalid.returncode == 2, f"expected input exit 2, got {invalid.returncode}")
        require("invalid topic annotation" in invalid.stdout, invalid.stdout)

    print("moon-facet CLI acceptance passed: clean=0, gap=1, input/stale-baseline=2")


if __name__ == "__main__":
    main()
