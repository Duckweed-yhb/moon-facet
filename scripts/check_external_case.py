"""Reproduce external open-source documentation cases for moon-facet.

Each case downloads one fixed-commit archive of an unrelated public repository
into a temporary directory (the upstream corpus is never written into this
repository), verifies the license files shipped by that commit, and builds a
"declared list vs actual documents" comparison:

* declared list: the repository's own Markdown table of contents (mdBook
  ``SUMMARY.md`` links), one topic per linked ``.md`` page;
* actual documents: every Markdown file under the same docs root, with a
  deterministic ``{#topic-id}`` annotation added to its first ATX heading in
  the temporary copy (the upstream Markdown does not carry moon-facet's stable
  ID annotations; the derived copy only adds the annotation, it does not edit
  upstream content);
* CLI: ``inventory required.tsv actual.md --json`` run with the native CLI.

The script prints the archive/license provenance, the generated inputs path,
the exact CLI command, its exit code and the coverage / missing / duplicate /
orphan statistics parsed from the CLI JSON. It never copies upstream content
into the repository and never modifies an external repository.

Run (network required; Python standard library only):

    python scripts/check_external_case.py
"""

from __future__ import annotations

from collections import Counter
import hashlib
import json
from pathlib import Path
import posixpath
import re
import subprocess
import sys
import tempfile
import urllib.request
import zipfile


ROOT = Path(__file__).resolve().parents[1]
TEMP_PREFIX = "moon-facet-external-"

CASES = [
    {
        "name": "rust-lang/mdBook",
        "key": "mdbook",
        "repo": "rust-lang/mdBook",
        "tag": "v0.5.4",
        "commit": "2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d",
        "license_files": ["LICENSE"],
        "license": "MPL-2.0",
        "docs_root": "guide/src",
        "summary": "guide/src/SUMMARY.md",
        "id_prefix": "mdbook",
    },
    {
        "name": "rust-lang/book",
        "key": "rust-book",
        "repo": "rust-lang/book",
        "tag": "trpl-v0.3.0",
        "commit": "4717cec4ba387b4925cff394d71e3d95fb36476b",
        "license_files": ["LICENSE-MIT", "LICENSE-APACHE"],
        "license": "MIT OR Apache-2.0",
        "docs_root": "src",
        "summary": "src/SUMMARY.md",
        "id_prefix": "rust-book",
    },
]

LINK_RE = re.compile(r"\[([^\]]*)\]\(([^)]+)\)")
HEADING_RE = re.compile(r"^#{1,6}[ \t]+\S")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 128), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download(url: str, dest: Path) -> None:
    print(f"download {url}")
    request = urllib.request.Request(url, headers={"User-Agent": "moon-facet-external-case"})
    with urllib.request.urlopen(request, timeout=120) as response, dest.open("wb") as handle:
        while True:
            chunk = response.read(1024 * 128)
            if not chunk:
                break
            handle.write(chunk)


def clean_title(text: str, fallback: str) -> str:
    value = " ".join(text.replace("\t", " ").split())
    return value if value else fallback


def slug_for(prefix: str, rel_path: str) -> str:
    stem = rel_path[:-3] if rel_path.endswith(".md") else rel_path
    slug = re.sub(r"[^a-z0-9]+", "-", stem.lower()).strip("-")
    return f"{prefix}-{slug}"


def parse_summary(summary_text: str, summary_rel: str, id_prefix: str) -> list[dict]:
    summary_dir = posixpath.dirname(summary_rel)
    declared: list[dict] = []
    for line in summary_text.splitlines():
        for match in LINK_RE.finditer(line):
            raw_title = match.group(1)
            raw_target = match.group(2).strip()
            if raw_target.startswith("<") and raw_target.endswith(">"):
                raw_target = raw_target[1:-1].strip()
            if not raw_target or raw_target.startswith(("#", "http://", "https://", "mailto:")):
                continue
            target = raw_target.split()[0]
            target = target.split("#", 1)[0].split("?", 1)[0]
            if not target.endswith(".md"):
                continue
            rel_path = posixpath.normpath(posixpath.join(summary_dir, target))
            topic_id = slug_for(id_prefix, rel_path)
            declared.append(
                {
                    "path": rel_path,
                    "topic_id": topic_id,
                    "title": clean_title(raw_title, rel_path),
                }
            )
    return declared


def annotate_first_heading(text: str, topic_id: str) -> tuple[str, str | None]:
    if text.startswith("\ufeff"):
        text = text[1:]
    lines = text.splitlines()
    out: list[str] = []
    in_fence = False
    fence_char = ""
    annotated_title: str | None = None
    for line in lines:
        stripped = line.lstrip()
        if not in_fence and (stripped.startswith("```") or stripped.startswith("~~~")):
            in_fence = True
            fence_char = stripped[:3]
            out.append(line)
            continue
        if in_fence:
            if stripped.startswith(fence_char):
                in_fence = False
            out.append(line)
            continue
        if annotated_title is None and HEADING_RE.match(line):
            title_line = re.sub(r"[ \t]+#+[ \t]*$", "", line.rstrip())
            out.append(title_line + " {#" + topic_id + "}")
            annotated_title = line.lstrip("#").strip()
            continue
        out.append(line)
    result = "\n".join(out)
    if text.endswith("\n"):
        result += "\n"
    return result, annotated_title


def run_case(case: dict, work_root: Path) -> None:
    name = case["name"]
    commit = case["commit"]
    work = work_root / case["key"]
    work.mkdir(parents=True, exist_ok=True)
    archive = work / f"{case['key']}-{commit[:12]}.zip"
    archive_url = f"https://github.com/{case['repo']}/archive/{commit}.zip"
    print(f"=== external case: {name} ===")
    print(f"repo: https://github.com/{case['repo']}")
    print(f"tag: {case['tag']}")
    print(f"commit: {commit}")
    print(f"archive: {archive_url}")
    download(archive_url, archive)
    print(f"archive bytes: {archive.stat().st_size}")
    print(f"archive sha256: {sha256_file(archive)}")

    extract_dir = work / "upstream"
    extract_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as zf:
        zf.extractall(extract_dir)
    tops = [p for p in extract_dir.iterdir() if p.is_dir()]
    if len(tops) != 1:
        raise SystemExit(f"unexpected archive layout for {name}: {tops}")
    repo_root = tops[0]

    for license_file in case["license_files"]:
        license_path = repo_root / license_file
        if not license_path.is_file():
            raise SystemExit(f"missing license file {license_file} in {name}")
        content = license_path.read_text(encoding="utf-8", errors="replace")
        first_line = next((line.strip() for line in content.splitlines() if line.strip()), "")
        print(
            f"license: {case['license']} ({license_file}, {license_path.stat().st_size} bytes, "
            f"first line: {first_line[:80]})"
        )

    summary_rel = case["summary"]
    summary_path = repo_root / summary_rel
    if not summary_path.is_file():
        raise SystemExit(f"missing summary file {summary_rel} in {name}")
    summary_text = summary_path.read_text(encoding="utf-8", errors="replace")
    declared = parse_summary(summary_text, summary_rel, case["id_prefix"])
    declared_ids = {item["topic_id"] for item in declared}
    print(f"declared entries: {len(declared)} (unique paths: {len({d['path'] for d in declared})})")

    docs_root = repo_root / case["docs_root"]
    docs_files = sorted(
        p for p in docs_root.rglob("*.md")
        if p.is_file() and p.resolve() != summary_path.resolve()
    )
    required_lines: list[str] = []
    for item in declared:
        title = " ".join(item["title"].split())
        required_lines.append(f"{item['topic_id']}\t{title}")
    required_path = work / "required.tsv"
    required_path.write_text("\n".join(required_lines) + "\n", encoding="utf-8", newline="\n")

    actual_parts: list[str] = []
    no_heading: list[str] = []
    annotated_files = 0
    for path in docs_files:
        rel_path = path.relative_to(repo_root).as_posix()
        topic_id = slug_for(case["id_prefix"], rel_path)
        text = path.read_text(encoding="utf-8", errors="replace")
        annotated, title = annotate_first_heading(text, topic_id)
        if title is None:
            no_heading.append(rel_path)
        else:
            annotated_files += 1
        actual_parts.append(annotated)
    actual_path = work / "actual.md"
    actual_path.write_text("\n\n".join(actual_parts) + "\n", encoding="utf-8", newline="\n")

    print(f"actual docs files: {len(docs_files)} (docs root: {case['docs_root']}, SUMMARY excluded)")
    print(f"annotated first headings: {annotated_files}; no-heading files: {len(no_heading)}")
    if no_heading:
        print("no-heading paths: " + ", ".join(no_heading))
    print(f"generated required TSV: {required_path} ({len(required_lines)} lines)")
    print(f"generated actual Markdown: {actual_path}")

    command = [
        "moon",
        "run",
        "cmd/moon-facet",
        "--target",
        "native",
        "--",
        "inventory",
        str(required_path),
        str(actual_path),
        "--json",
    ]
    print("$ " + " ".join(command))
    result = subprocess.run(
        command,
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        check=False,
    )
    print(f"exit={result.returncode}")
    if result.stderr.strip():
        print("stderr: " + result.stderr.strip())
    stdout = result.stdout.strip()
    if not stdout:
        raise SystemExit(f"CLI produced no JSON for {name}: {result.stderr}")
    payload = json.loads(stdout)
    issues = payload.get("issues") or []
    kinds = Counter(issue.get("kind", "?") for issue in issues)
    print(
        "stats: "
        f"required={payload.get('required')} "
        f"covered={payload.get('covered')} "
        f"missing={kinds.get('missing', 0)} "
        f"duplicate={kinds.get('duplicate', 0)} "
        f"orphan={kinds.get('orphan', 0)} "
        f"clean={str(payload.get('clean')).lower()}"
    )
    for issue in issues:
        print(
            f"  {issue.get('kind')}: {issue.get('topic_id')} ({issue.get('title')}) "
            f"[{issue.get('document')}]"
        )
    if result.returncode not in (0, 1):
        raise SystemExit(f"unexpected CLI exit code {result.returncode} for {name}")


def main() -> None:
    with tempfile.TemporaryDirectory(prefix=TEMP_PREFIX) as temp:
        work_root = Path(temp)
        print(f"temp work dir: {work_root}")
        for case in CASES:
            run_case(case, work_root)


if __name__ == "__main__":
    sys.exit(main())
