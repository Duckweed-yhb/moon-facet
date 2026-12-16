"""Offline capability-evolution check across two real git tags of one repo.

For every configured target pair:
1. read the same capability document at the old and new tag with
   ``git -C <repo> show <tag>:<doc>`` into a temporary directory (the external
   repository worktree is never checked out or modified);
2. extract the real capability tables into two JSON capability inventories with
   stable title-derived IDs;
3. run the repository's own native CLI through
   ``moon run cmd/moon-facet --target native -- ...`` for
   baseline snapshots, inventory comparison, lifecycle diff, trend and SARIF.

If a configured repository directory does not exist on this machine the target
is skipped with a ``SKIP`` line and the script still exits 0, so it is safe to
run on machines that do not have the external repositories.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile


SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent
DEFAULT_WORKSPACE = REPO_ROOT.parent.parent

# Top-level default table: repo paths are relative to --workspace (default:
# the workspace containing 2026-10/2026-11/2026-12), tags and document paths
# are all overridable from the command line.
DEFAULT_TARGETS = [
    {
        "name": "moon-opcua-client",
        "repo": "2026-12/moon-opcua-client",
        "old_tag": "v0.8.0",
        "new_tag": "v0.9.0",
        "doc": "CONFORMANCE.md",
        "rule": "opcua",
        "old_commit": "a2d88a7",
        "new_commit": "8f393f9",
    },
    {
        "name": "moon-mqtt",
        "repo": "2026-10/moon-mqtt",
        "old_tag": "v0.7.3",
        "new_tag": "v0.7.4",
        "doc": "docs/MQTT5_COVERAGE.md",
        "rule": "mqtt5_coverage",
        "old_commit": "506f3e0",
        "new_commit": "ee18572",
    },
    {
        "name": "moon-power-flow",
        "repo": "2026-11/moon-power-flow",
        "old_tag": "v0.5.0",
        "new_tag": "v0.6.0",
        "doc": "docs/SCOPE.md",
        "rule": "power_flow_scope",
    },
]

ID_PREFIX = {
    "opcua": "opcua",
    "mqtt5_coverage": "mqtt",
    "power_flow_scope": "pf",
}


def clean_title(text: str) -> str:
    return " ".join(text.replace("\t", " ").split())


def table_cells(line: str) -> list[str] | None:
    s = line.strip()
    if len(s) < 2 or not (s.startswith("|") and s.endswith("|")):
        return None
    inner = s[1:-1]
    cells: list[str] = []
    cur: list[str] = []
    i = 0
    while i < len(inner):
        c = inner[i]
        if c == "\\" and i + 1 < len(inner) and inner[i + 1] == "|":
            cur.append("|")
            i += 2
            continue
        if c == "|":
            cells.append("".join(cur).strip())
            cur = []
            i += 1
            continue
        cur.append(c)
        i += 1
    cells.append("".join(cur).strip())
    return cells


def stable_topic_id(rule: str, title: str) -> str:
    digest = hashlib.sha1(title.encode("utf-8")).hexdigest()[:12]
    return f"{ID_PREFIX[rule]}-{digest}"


def finish_capabilities(rule: str, titles: list[str], source: str) -> list[dict[str, str]]:
    seen_ids: dict[str, str] = {}
    capabilities: list[dict[str, str]] = []
    for raw in titles:
        title = clean_title(raw)
        if not title:
            continue
        topic_id = stable_topic_id(rule, title)
        if topic_id in seen_ids:
            if seen_ids[topic_id] == title:
                continue
            raise SystemExit(f"duplicate stable id for different titles in {source}: {title!r}")
        seen_ids[topic_id] = title
        capabilities.append({"id": topic_id, "title": title})
    capabilities.sort(key=lambda item: (item["id"], item["title"]))
    return capabilities


def extract_opcua(text: str, source: str) -> list[dict[str, str]]:
    titles: list[str] = []
    section = None
    for line in text.splitlines():
        heading = re.match(r"^#{2,3}\s+(\d+(?:\.\d+)?)[.\s]", line)
        if heading:
            section = heading.group(1)
            continue
        if section not in {"4.2", "4.3", "4.4", "4.5", "4.6", "5"}:
            continue
        cells = table_cells(line)
        if not cells or len(cells) < 2:
            continue
        status = cells[1]
        if status in {"Supported", "Partial"}:
            titles.append(cells[0])
    return finish_capabilities("opcua", titles, source)


def extract_mqtt5_coverage(text: str, source: str) -> list[dict[str, str]]:
    titles: list[str] = []
    for line in text.splitlines():
        cells = table_cells(line)
        if not cells or len(cells) < 2:
            continue
        status_index = None
        for i, cell in enumerate(cells):
            if cell.startswith("已支持") or cell.startswith("部分支持") or cell.startswith("未支持"):
                status_index = i
                break
        if status_index is None:
            continue
        status = cells[status_index]
        if status.startswith("已支持") or status.startswith("部分支持"):
            titles.append(cells[0])
    return finish_capabilities("mqtt5_coverage", titles, source)


def extract_power_flow_scope(text: str, source: str) -> list[dict[str, str]]:
    titles: list[str] = []
    section = None
    for line in text.splitlines():
        heading = re.match(r"^##\s+(\d+)\.", line)
        if heading:
            section = int(heading.group(1))
            continue
        if section != 3:
            continue
        cells = table_cells(line)
        if cells and len(cells) >= 2 and cells[0].isdigit():
            titles.append(cells[1])
    return finish_capabilities("power_flow_scope", titles, source)


EXTRACTORS = {
    "opcua": extract_opcua,
    "mqtt5_coverage": extract_mqtt5_coverage,
    "power_flow_scope": extract_power_flow_scope,
}


def run_command(argv: list[str], cwd: Path, check_exits: tuple[int, ...]) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(
        argv,
        cwd=cwd,
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        check=False,
    )
    if result.returncode not in check_exits:
        print("COMMAND FAILED: " + " ".join(argv), file=sys.stderr)
        print(f"exit={result.returncode} expected one of {check_exits}", file=sys.stderr)
        if result.stdout:
            print(result.stdout, file=sys.stderr)
        if result.stderr:
            print(result.stderr, file=sys.stderr)
        raise SystemExit(1)
    return result


def git_output(repo: Path, args: list[str]) -> str:
    result = subprocess.run(
        ["git", "-C", str(repo), *args],
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip()
        raise SystemExit(f"git -C {repo} {' '.join(args)} failed: {detail}")
    return result.stdout


def snapshot_version(repo: Path, tag: str) -> str:
    module = git_output(repo, ["show", f"{tag}:moon.mod"])
    match = re.search(r'^version\s*=\s*"([^"]+)"', module, re.MULTILINE)
    return match.group(1) if match else "unknown"


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def write_capability_inventory(path: Path, capabilities: list[dict[str, str]]) -> None:
    write_json(path, {"capabilities": capabilities})


def cli_relative(path: Path) -> str:
    try:
        return path.resolve().relative_to(REPO_ROOT.resolve()).as_posix()
    except ValueError:
        return path.resolve().as_posix()


def process_target(target: dict[str, str], workspace: Path, out_root: Path | None) -> bool:
    name = target["name"]
    repo = Path(target["repo"])
    if not repo.is_absolute():
        repo = workspace / repo
    if not repo.is_dir():
        print(f"SKIP {name}: repository path not found: {repo}")
        return True
    rule = target["rule"]
    if rule not in EXTRACTORS:
        raise SystemExit(f"unknown rule {rule!r} for {name}")
    old_tag = target["old_tag"]
    new_tag = target["new_tag"]
    doc = target["doc"]
    old_commit = git_output(repo, ["rev-parse", f"{old_tag}^{{commit}}"]).strip()
    new_commit = git_output(repo, ["rev-parse", f"{new_tag}^{{commit}}"]).strip()
    for label, actual, expected in (
        ("old", old_commit, target.get("old_commit")),
        ("new", new_commit, target.get("new_commit")),
    ):
        if expected and not actual.startswith(expected):
            raise SystemExit(
                f"{name}: {label} tag {target[label + '_tag']} resolves to {actual}, expected commit prefix {expected}"
            )
    old_version = snapshot_version(repo, old_tag)
    new_version = snapshot_version(repo, new_tag)

    with tempfile.TemporaryDirectory(prefix=f"moon-facet-evolution-{name}-") as tmp_name:
        tmp = Path(tmp_name)
        old_doc_text = git_output(repo, ["show", f"{old_tag}:{doc}"])
        new_doc_text = git_output(repo, ["show", f"{new_tag}:{doc}"])
        (tmp / "old.snapshot.md").write_text(old_doc_text, encoding="utf-8")
        (tmp / "new.snapshot.md").write_text(new_doc_text, encoding="utf-8")

        extractor = EXTRACTORS[rule]
        old_caps = extractor(old_doc_text, f"{repo}:{old_tag}:{doc}")
        new_caps = extractor(new_doc_text, f"{repo}:{new_tag}:{doc}")
        if not old_caps:
            raise SystemExit(f"{name}: no capabilities extracted from {old_tag}:{doc}")
        if not new_caps:
            raise SystemExit(f"{name}: no capabilities extracted from {new_tag}:{doc}")

        if out_root is not None:
            target_out = out_root / name
            target_out.mkdir(parents=True, exist_ok=True)
        else:
            target_out = tmp / "out"
            target_out.mkdir(parents=True, exist_ok=True)

        old_json = target_out / "old.json"
        new_json = target_out / "new.json"
        write_capability_inventory(old_json, old_caps)
        write_capability_inventory(new_json, new_caps)

        old_arg = cli_relative(old_json)
        new_arg = cli_relative(new_json)
        base = ["moon", "run", "cmd/moon-facet", "--target", "native", "--"]
        commands = [
            ("baseline.old.json", base + ["inventory", old_arg, old_arg, "--json"], (0,)),
            ("baseline.new.json", base + ["inventory", new_arg, new_arg, "--json"], (0,)),
            ("comparison.json", base + ["inventory", old_arg, new_arg, "--json"], (0, 1)),
            ("diff.json", base + ["diff", old_arg, old_arg, new_arg, "--json"], (0, 1)),
            ("trend.json", base + ["trend", old_arg, old_arg, new_arg, "--json"], (0, 1)),
            ("evolution.sarif", base + ["inventory", old_arg, new_arg, "--sarif"], (0, 1)),
        ]
        command_log: list[dict[str, object]] = []
        for filename, argv, accepted in commands:
            result = run_command(argv, REPO_ROOT, accepted)
            (target_out / filename).write_text(result.stdout, encoding="utf-8")
            command_log.append({"output": filename, "argv": argv, "exit": result.returncode})
            print(f"{name}: {' '.join(argv)} -> exit={result.returncode} ({filename})")

        # Validate the JSON/SARIF artifacts are parseable before declaring success.
        for filename in ("old.json", "new.json", "baseline.old.json", "baseline.new.json", "comparison.json", "diff.json", "trend.json"):
            json.loads((target_out / filename).read_text(encoding="utf-8"))
        sarif = json.loads((target_out / "evolution.sarif").read_text(encoding="utf-8"))
        if sarif.get("version") != "2.1.0":
            raise SystemExit(f"{name}: generated SARIF has version {sarif.get('version')!r}, expected 2.1.0")

        meta = {
            "name": name,
            "repository": str(repo),
            "document": doc,
            "rule": rule,
            "old": {
                "tag": old_tag,
                "commit": old_commit,
                "version": old_version,
                "capabilities": len(old_caps),
                "snapshot_sha256": hashlib.sha256(old_doc_text.encode("utf-8")).hexdigest(),
            },
            "new": {
                "tag": new_tag,
                "commit": new_commit,
                "version": new_version,
                "capabilities": len(new_caps),
                "snapshot_sha256": hashlib.sha256(new_doc_text.encode("utf-8")).hexdigest(),
            },
            "commands": command_log,
        }
        write_json(target_out / "meta.json", meta)
        print(
            f"{name}: old={old_tag}@{(old_commit[:7])} ({len(old_caps)} caps) "
            f"new={new_tag}@{(new_commit[:7])} ({len(new_caps)} caps)"
        )
    return True


def parse_overrides(values: list[str], field: str) -> dict[str, str]:
    result: dict[str, str] = {}
    for item in values:
        if "=" not in item:
            raise SystemExit(f"--{field} expects NAME=VALUE, got {item!r}")
        key, value = item.split("=", 1)
        result[key] = value
    return result


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Compare real capability tables at two git tags with moon-facet (offline, read-only).",
    )
    parser.add_argument(
        "--workspace",
        type=Path,
        default=DEFAULT_WORKSPACE,
        help="workspace root used to resolve relative repository paths (default: two levels above moon-facet)",
    )
    parser.add_argument("--out", type=Path, default=None, help="directory to write per-repo evidence artifacts")
    parser.add_argument("--only", action="append", default=[], help="run only the named target(s) from the default table")
    parser.add_argument("--list", action="store_true", help="print the default target table and exit")
    parser.add_argument("--repo", action="append", default=[], metavar="NAME=PATH", help="override repository path")
    parser.add_argument("--old-tag", action="append", default=[], metavar="NAME=TAG", help="override old tag")
    parser.add_argument("--new-tag", action="append", default=[], metavar="NAME=TAG", help="override new tag")
    parser.add_argument("--doc", action="append", default=[], metavar="NAME=PATH", help="override capability document path")
    parser.add_argument("--rule", action="append", default=[], metavar="NAME=RULE", help="override extraction rule")
    args = parser.parse_args()

    targets = [dict(item) for item in DEFAULT_TARGETS]
    repo_overrides = parse_overrides(args.repo, "repo")
    doc_overrides = parse_overrides(args.doc, "doc")
    rule_overrides = parse_overrides(args.rule, "rule")
    old_overrides = parse_overrides(args.old_tag, "old-tag")
    new_overrides = parse_overrides(args.new_tag, "new-tag")
    for target in targets:
        name = target["name"]
        if name in repo_overrides:
            target["repo"] = repo_overrides[name]
        if name in doc_overrides:
            target["doc"] = doc_overrides[name]
        if name in rule_overrides:
            target["rule"] = rule_overrides[name]
        if name in old_overrides:
            target["old_tag"] = old_overrides[name]
        if name in new_overrides:
            target["new_tag"] = new_overrides[name]
    if args.only:
        wanted = set(args.only)
        known = {target["name"] for target in targets}
        unknown = sorted(wanted - known)
        if unknown:
            raise SystemExit("unknown target(s): " + ", ".join(unknown))
        targets = [target for target in targets if target["name"] in wanted]
    if args.list:
        print(json.dumps(targets, ensure_ascii=False, indent=2))
        return 0
    workspace = args.workspace.resolve()
    out_root = None
    if args.out is not None:
        out_root = args.out if args.out.is_absolute() else (REPO_ROOT / args.out)
        out_root = out_root.resolve()
        out_root.mkdir(parents=True, exist_ok=True)
    for target in targets:
        process_target(target, workspace, out_root)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
