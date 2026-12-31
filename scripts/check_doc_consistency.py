"""Check that current-version anchors across the repository agree.

Read-only checks (no network, no writes):

* ``moon.mod`` declares the current version;
* ``CHANGELOG.md`` has the newest numeric version section equal to it
  (historical sections are never scanned);
* ``README.md`` and ``README_EN.md`` carry ``moon add Duckweed/moon-facet@<version>``
  for the current version (historical-version context lines are explicitly
  whitelisted and skipped);
* ``docs/ACCEPTANCE.md`` header names the current version;
* ``docs/COMPLIANCE.md`` "核实时点" line names ``version = "<current>"``.

Any mismatch prints ``FAIL <file>:<line> ...`` and exits non-zero. Run:

    python scripts/check_doc_consistency.py
"""

from __future__ import annotations

from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[1]
SEMVER = r"[0-9]+\.[0-9]+\.[0-9]+"
HISTORICAL_ANCHOR_MARKERS = ("历史版本", "historical version", "historical versions")


def read_lines(rel_path: str) -> list[str]:
    return (ROOT / rel_path).read_text(encoding="utf-8").splitlines()


def fail(errors: list[str], path: str, line_no: int, message: str) -> None:
    errors.append(f"FAIL {path}:{line_no} {message}")


def current_version(errors: list[str]) -> str | None:
    path = "moon.mod"
    for index, line in enumerate(read_lines(path), start=1):
        match = re.match(r'^version\s*=\s*"([^"]+)"', line)
        if match:
            version = match.group(1)
            print(f"PASS {path}:{index} version {version}")
            return version
    fail(errors, path, 1, "no version declaration found")
    return None


def check_changelog(expected: str, errors: list[str]) -> None:
    path = "CHANGELOG.md"
    for index, line in enumerate(read_lines(path), start=1):
        match = re.match(rf"^## \[({SEMVER})\]", line)
        if match:
            found = match.group(1)
            if found == expected:
                print(f"PASS {path}:{index} newest version section [{found}]")
            else:
                fail(errors, path, index, f"newest CHANGELOG section is [{found}], expected [{expected}]")
            return
    fail(errors, path, 1, "no numeric version section found")


def check_install_anchor(rel_path: str, expected: str, errors: list[str]) -> None:
    found_current = False
    anchors: list[tuple[int, str]] = []
    for index, line in enumerate(read_lines(rel_path), start=1):
        for match in re.finditer(r"moon add Duckweed/moon-facet@([^\s`]+)", line):
            version = match.group(1)
            anchors.append((index, version))
            if version == expected:
                found_current = True
                print(f"PASS {rel_path}:{index} moon add anchor @{version}")
            elif not any(marker in line for marker in HISTORICAL_ANCHOR_MARKERS):
                fail(errors, rel_path, index, f"install anchor @{version} does not match {expected}")
    if not found_current:
        fail(errors, rel_path, 1, f"missing install anchor moon add Duckweed/moon-facet@{expected}")
    elif not anchors:
        fail(errors, rel_path, 1, "no install anchor found")


def check_acceptance(expected: str, errors: list[str]) -> None:
    path = "docs/ACCEPTANCE.md"
    lines = read_lines(path)
    first = lines[0] if lines else ""
    match = re.search(rf"moon-facet\s+({SEMVER})", first)
    if not match:
        fail(errors, path, 1, "header does not contain moon-facet <version>")
    elif match.group(1) != expected:
        fail(errors, path, 1, f"header version {match.group(1)} does not match {expected}")
    else:
        print(f"PASS {path}:1 header moon-facet {expected}")
    current_lines = [
        (index, line)
        for index, line in enumerate(lines[:15], start=1)
        if "当前版本" in line
    ]
    if not current_lines:
        fail(errors, path, 1, "header has no 当前版本 line")
        return
    checked = False
    for index, line in current_lines:
        match = re.search(rf"当前版本\s*`({SEMVER})`", line)
        if match:
            checked = True
            if match.group(1) == expected:
                print(f"PASS {path}:{index} 当前版本 {expected}")
            else:
                fail(errors, path, index, f"当前版本 {match.group(1)} does not match {expected}")
    if not checked:
        fail(errors, path, current_lines[0][0], "当前版本 line has no backticked version")


def check_compliance(expected: str, errors: list[str]) -> None:
    path = "docs/COMPLIANCE.md"
    for index, line in enumerate(read_lines(path), start=1):
        if "核实时点" in line:
            match = re.search(r'version\s*=\s*"([^"]+)"', line)
            if not match:
                fail(errors, path, index, "核实时点 line has no version declaration")
            elif match.group(1) != expected:
                fail(errors, path, index, f"核实时点 version {match.group(1)} does not match {expected}")
            else:
                print(f"PASS {path}:{index} 核实时点 version = \"{expected}\"")
            return
    fail(errors, path, 1, "no 核实时点 line found")


def main() -> int:
    errors: list[str] = []
    version = current_version(errors)
    if version is None:
        for error in errors:
            print(error)
        return 1
    check_changelog(version, errors)
    check_install_anchor("README.md", version, errors)
    check_install_anchor("README_EN.md", version, errors)
    check_acceptance(version, errors)
    check_compliance(version, errors)
    if errors:
        for error in errors:
            print(error)
        print(f"doc consistency failed at {version}: {len(errors)} problem(s)")
        return 1
    print(f"doc consistency passed at {version}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
