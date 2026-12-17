"""Extract real-repo capability inventories for the cross-repo baseline.

This script only reads three external repositories and never modifies them.
It scans each repository directory (excluding build/VCS caches), then extracts
capability rows verbatim from the repository's own canonical capability table:

* moon-opcua-client: CONFORMANCE.md sections 4.2-4.6 and 5
  - required = in-scope rows with status Supported or Partial
  - actual   = rows with status Supported
  - Out of scope rows are permanent non-goals and are excluded from required
* moon-mqtt: README.md section "能力概览"
  - required = rows with status 已支持 or 待补 (永久不做 excluded)
  - actual   = rows whose status starts with 已支持
* moon-power-flow: docs/SCOPE.md
  - required = section 3 "已支持" rows + section 5 milestone headings M1..M8
  - actual   = section 3 "已支持" rows
  - section 6 permanent non-goals are excluded

The TSV files written to --out contain the exact capability titles from the
real documents; IDs are only deterministic row identifiers. Run
`moon run cmd/moon-facet --target native -- inventory required.tsv actual.tsv`
on the produced files.
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess

EXCLUDE_DIRS = {".git", "_build", ".mooncakes", "node_modules", "target"}


def cells(line: str) -> list[str] | None:
    s = line.strip()
    if len(s) < 2 or not (s.startswith("|") and s.endswith("|")):
        return None
    return [part.strip() for part in s[1:-1].split("|")]


def scan_directory(root: Path) -> tuple[int, int, int]:
    total = 0
    markdown = 0
    markdown_lines = 0
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)
        for filename in sorted(filenames):
            path = Path(dirpath) / filename
            total += 1
            if filename.endswith(".md"):
                markdown += 1
                try:
                    markdown_lines += path.read_text(encoding="utf-8", errors="replace").count("\n") + 1
                except OSError:
                    pass
    return total, markdown, markdown_lines


def clean_title(text: str) -> str:
    return " ".join(text.replace("\t", " ").split())


def extract_opcua(path: Path) -> tuple[list[tuple[str, str]], list[tuple[str, str]]]:
    required: list[tuple[str, str]] = []
    actual: list[tuple[str, str]] = []
    section = None
    row_index = 0
    for raw in path.read_text(encoding="utf-8").splitlines():
        heading = re.match(r"^#{2,3}\s+(\d+(?:\.\d+)?)[.\s]", raw)
        if heading:
            section = heading.group(1)
            continue
        if section not in {"4.2", "4.3", "4.4", "4.5", "4.6", "5"}:
            continue
        row = cells(raw)
        if not row or len(row) < 2 or row[1] not in {"Supported", "Partial", "Out of scope", "Planned"}:
            continue
        row_index += 1
        status = row[1]
        if status not in {"Supported", "Partial", "Planned"}:
            continue
        topic_id = f"opcua-{section.replace('.', '-')}-{row_index:02d}"
        title = clean_title(row[0])
        required.append((topic_id, title))
        if status == "Supported":
            actual.append((topic_id, title))
    return required, actual


def extract_mqtt(path: Path) -> tuple[list[tuple[str, str]], list[tuple[str, str]]]:
    required: list[tuple[str, str]] = []
    actual: list[tuple[str, str]] = []
    in_section = False
    row_index = 0
    for raw in path.read_text(encoding="utf-8").splitlines():
        if raw.startswith("## "):
            in_section = raw.strip() == "## 能力概览"
            continue
        if not in_section:
            continue
        row = cells(raw)
        if not row or len(row) < 4:
            continue
        status = row[3]
        if status.startswith("永久不做"):
            continue
        if not (status.startswith("已支持") or status.startswith("待补")):
            continue
        row_index += 1
        topic_id = f"mqtt-{row_index:02d}"
        title = clean_title(f"{row[0]} / {row[1]}")
        required.append((topic_id, title))
        if status.startswith("已支持"):
            actual.append((topic_id, title))
    return required, actual


def extract_power_flow(path: Path) -> tuple[list[tuple[str, str]], list[tuple[str, str]]]:
    required: list[tuple[str, str]] = []
    actual: list[tuple[str, str]] = []
    section = None
    for raw in path.read_text(encoding="utf-8").splitlines():
        heading = re.match(r"^##\s+(\d+)\.", raw)
        if heading:
            section = int(heading.group(1))
            continue
        if section == 3:
            row = cells(raw)
            if row and len(row) >= 2 and row[0].isdigit():
                number = int(row[0])
                topic_id = f"pf-3-{number:02d}"
                title = clean_title(row[1])
                required.append((topic_id, title))
                actual.append((topic_id, title))
        elif section == 5:
            milestone = re.match(r"^\*\*(M(\d+)\s+.*?)\*\*\s*$", raw.strip())
            if milestone:
                number = int(milestone.group(2))
                topic_id = f"pf-5-m{number:02d}"
                title = clean_title(milestone.group(1))
                required.append((topic_id, title))
    return required, actual


EXTRACTORS = {
    "opcua": (extract_opcua, "CONFORMANCE.md"),
    "mqtt": (extract_mqtt, "README.md"),
    "power_flow": (extract_power_flow, "docs/SCOPE.md"),
}


def repo_version(repo: Path) -> str:
    module = (repo / "moon.mod").read_text(encoding="utf-8")
    match = re.search(r'^version\s*=\s*"([^"]+)"', module, re.MULTILINE)
    return match.group(1) if match else "unknown"


def repo_commit(repo: Path) -> str:
    result = subprocess.run(
        ["git", "-C", str(repo), "rev-parse", "HEAD"],
        text=True,
        capture_output=True,
        check=False,
    )
    return result.stdout.strip() if result.returncode == 0 else "unknown"


def write_tsv(path: Path, rows: list[tuple[str, str]], header: list[str]) -> None:
    lines = [f"# {line}" for line in header]
    lines.extend(f"{topic_id}\t{title}" for topic_id, title in rows)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--rule", choices=sorted(EXTRACTORS), required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    repo = args.repo.resolve()
    extractor, doc_rel = EXTRACTORS[args.rule]
    doc = repo / doc_rel
    required, actual = extractor(doc)
    total, markdown, markdown_lines = scan_directory(repo)
    args.out.mkdir(parents=True, exist_ok=True)
    header = [
        f"repo: {repo.as_posix()}",
        f"version: {repo_version(repo)}",
        f"commit: {repo_commit(repo)}",
        f"source: {doc_rel}",
        "extracted verbatim from the real repository document; IDs are row identifiers",
    ]
    write_tsv(args.out / "required.tsv", required, header)
    write_tsv(args.out / "actual.tsv", actual, header)
    meta = {
        "repo": repo.as_posix(),
        "name": repo.name,
        "version": repo_version(repo),
        "commit": repo_commit(repo),
        "source_document": doc_rel,
        "scanned_files": total,
        "scanned_markdown_files": markdown,
        "scanned_markdown_lines": markdown_lines,
        "required": len(required),
        "actual": len(actual),
        "not_actual": len(required) - len(actual),
    }
    (args.out / "meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(meta, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
