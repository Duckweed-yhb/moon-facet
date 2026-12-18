"""Cross-platform acceptance check for the native moon-facet CLI.

Runs the built executable as a real subprocess and verifies:
* stable exit codes 0 (clean, or lock baseline added-only), 1 (findings, or lock
  baseline missing), 2 (usage/input/stale baseline/bad lockfile) and 3 (lock
  baseline drift);
* JSON reports parse and carry topic id and owning document;
* SARIF 2.1.0 reports parse, carry rule id / topic id / artifact location,
  and keep the deterministic issue order.
"""

from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import tempfile


# Windows runners default stdout to a legacy code page; the CLI emits Chinese
# titles in the RST corpus, so pin the report stream to UTF-8 here as well.
for _stream in (sys.stdout, sys.stderr):
    if hasattr(_stream, "reconfigure"):
        _stream.reconfigure(encoding="utf-8", errors="replace")


ROOT = Path(__file__).resolve().parents[1]

RULE_ORDER = {"missing": 0, "duplicate": 1, "orphan": 2}


def run(args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        args,
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        check=False,
    )


def require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(message)


def build_cli() -> Path:
    built = run([
        "moon", "build", "--target", "native", "cmd/moon-facet", "--output-json"
    ])
    require(built.returncode == 0, built.stdout + built.stderr)
    artifacts = []
    for line in built.stdout.splitlines():
        try:
            message = json.loads(line)
        except json.JSONDecodeError:
            continue
        if message.get("$message_type") == "artifact" and message.get("target_backend") == "native":
            # Keep the tool-reported filename but rebuild the path from ROOT.
            # This also avoids Windows console-codepage corruption when the
            # checkout path is non-ASCII.
            artifacts.append(
                ROOT
                / "_build"
                / "native"
                / "debug"
                / "build"
                / "cmd"
                / "moon-facet"
                / Path(message["path"]).name
            )
    require(len(artifacts) == 1, f"expected one native CLI artifact, got {artifacts}\n{built.stdout}{built.stderr}")
    executable = artifacts[0]
    require(executable.is_file(), f"CLI artifact not found: {executable}")
    return executable


def check_sarif(results: list[dict]) -> None:
    previous = None
    for result in results:
        rule = result["ruleId"]
        require(rule in RULE_ORDER, f"unknown ruleId {rule}")
        topic = result["properties"]["topic_id"]
        uri = result["locations"][0]["physicalLocation"]["artifactLocation"]["uri"]
        require(uri, "SARIF result is missing an artifact location")
        key = (RULE_ORDER[rule], topic)
        if previous is not None:
            require(previous <= key, f"SARIF results are not deterministically sorted: {previous} > {key}")
        previous = key


def main() -> None:
    executable = build_cli()

    source = ROOT / "examples" / "manuals" / "source.md"
    target = ROOT / "examples" / "manuals" / "target.md"
    required = ROOT / "examples" / "manuals" / "required.topics.tsv"
    delivered = ROOT / "examples" / "manuals" / "delivered.topics.tsv"

    # Markdown subcommand with JSON output: one missing topic, exit 1.
    gap = run([str(executable), "markdown", str(source), str(target), "--json"])
    require(gap.returncode == 1, f"expected gap exit 1, got {gap.returncode}: {gap.stdout}{gap.stderr}")
    gap_json = json.loads(gap.stdout)
    require(any(i["topic_id"] == "rollback" for i in gap_json["issues"]), gap.stdout)
    require(all("document" in i for i in gap_json["issues"]), gap.stdout)

    # Inventory subcommand with TSV manifests: missing backup, orphan export.
    inv = run([str(executable), "inventory", str(required), str(delivered), "--json"])
    require(inv.returncode == 1, f"expected inventory exit 1, got {inv.returncode}: {inv.stdout}{inv.stderr}")
    inv_json = json.loads(inv.stdout)
    require(
        any(i["topic_id"] == "export" and i["kind"] == "missing" for i in inv_json["issues"]),
        inv.stdout,
    )

    # JSON capability-list adapter: same audit core, non-Markdown input.
    with tempfile.TemporaryDirectory(prefix="moon-facet-json-") as directory:
        root = Path(directory)
        required_json = root / "required.json"
        required_json.write_text(
            '{"capabilities":[{"id":"auth","title":"Authentication"},{"id":"backup","title":"Backup"}]}',
            encoding="utf-8",
        )
        actual_json = root / "actual.json"
        actual_json.write_text(
            '{"capabilities":[{"id":"auth","title":"登录"}]}',
            encoding="utf-8",
        )
        jinv = run([str(executable), "inventory", str(required_json), str(actual_json), "--json"])
        require(jinv.returncode == 1, f"expected JSON inventory exit 1, got {jinv.returncode}: {jinv.stdout}{jinv.stderr}")
        jinv_json = json.loads(jinv.stdout)
        require(
            any(i["topic_id"] == "backup" and i["kind"] == "missing" for i in jinv_json["issues"]),
            jinv.stdout,
        )
        broken_json = root / "broken.json"
        broken_json.write_text('{"capabilities":[{"id":"auth"', encoding="utf-8")
        jbad = run([str(executable), "inventory", str(required_json), str(broken_json)])
        require(jbad.returncode == 2, f"expected malformed JSON exit 2, got {jbad.returncode}")

    # reStructuredText adapter: explicit --format rst, .rst auto-detection, and
    # an explicit override that wins over the extension.
    with tempfile.TemporaryDirectory(prefix="moon-facet-rst-") as directory:
        root = Path(directory)
        rst_source = root / "source.rst"
        rst_source.write_text(
            "账户安全 {#account-security}\n==============================\n",
            encoding="utf-8",
        )
        rst_target = root / "target.rst"
        rst_target.write_text(
            "安全设置 {#account-security}\n==============================\n",
            encoding="utf-8",
        )
        rst_run = run(
            [str(executable), "markdown", str(rst_source), str(rst_target), "--format", "rst"]
        )
        require(rst_run.returncode == 0, f"expected RST clean exit 0, got {rst_run.returncode}: {rst_run.stdout}{rst_run.stderr}")
        require("1/1 topics covered" in rst_run.stdout, rst_run.stdout)

        # Legacy two-file form infers .rst from the extension.
        rst_legacy = run([str(executable), str(rst_source), str(rst_target)])
        require(rst_legacy.returncode == 0, f"expected inferred RST exit 0, got {rst_legacy.returncode}: {rst_legacy.stdout}{rst_legacy.stderr}")
        require("1/1 topics covered" in rst_legacy.stdout, rst_legacy.stdout)

        # Explicit --format overrides an unknown/misleading extension.
        rst_text_source = root / "source.txt"
        rst_text_source.write_text(
            "账户安全 {#account-security}\n==============================\n",
            encoding="utf-8",
        )
        rst_forced = run(
            [str(executable), str(rst_text_source), str(rst_text_source), "--format", "rst"]
        )
        require(rst_forced.returncode == 0, f"expected forced RST exit 0, got {rst_forced.returncode}: {rst_forced.stdout}{rst_forced.stderr}")
        require("1/1 topics covered" in rst_forced.stdout, rst_forced.stdout)

        markdown_in_rst = root / "markdown-in-rst.rst"
        markdown_in_rst.write_text("# Markdown heading {#md-id}\n", encoding="utf-8")
        override_md = run(
            [str(executable), str(markdown_in_rst), str(markdown_in_rst), "--format", "markdown"]
        )
        require(override_md.returncode == 0, f"expected explicit markdown override exit 0, got {override_md.returncode}: {override_md.stdout}{override_md.stderr}")
        require("1/1 topics covered" in override_md.stdout, override_md.stdout)

        bad_format = run([str(executable), str(rst_source), str(rst_target), "--format", "asciidoc"])
        require(bad_format.returncode == 2, f"expected invalid format exit 2, got {bad_format.returncode}")

    # Help snapshot adapter: captured CLI --help text as a second non-Markdown input.
    help_flag = run([str(executable), "--help"])
    require(help_flag.returncode == 0, f"expected --help exit 0, got {help_flag.returncode}")
    require("help-snapshot" in help_flag.stdout, help_flag.stdout)
    with tempfile.TemporaryDirectory(prefix="moon-facet-help-") as directory:
        root = Path(directory)
        snapshot = ROOT / "examples" / "help-snapshot.txt"
        clean = run(
            [str(executable), "help-snapshot", str(snapshot), str(snapshot), "--json"]
        )
        require(clean.returncode == 0, f"expected snapshot clean exit 0, got {clean.returncode}: {clean.stdout}{clean.stderr}")
        clean_json = json.loads(clean.stdout)
        require(clean_json["required"] == 27, clean.stdout)
        require(clean_json["covered"] == 27, clean.stdout)
        trimmed = root / "trimmed.txt"
        trimmed.write_text(
            "\n".join(
                line for line in snapshot.read_text(encoding="utf-8").splitlines() if "trend" not in line
            ),
            encoding="utf-8",
        )
        gap = run([str(executable), "help-snapshot", str(snapshot), str(trimmed), "--json"])
        require(gap.returncode == 1, f"expected snapshot gap exit 1, got {gap.returncode}: {gap.stdout}{gap.stderr}")
        gap_json = json.loads(gap.stdout)
        require(
            any(i["topic_id"] == "cmd-trend" and i["kind"] == "missing" for i in gap_json["issues"]),
            gap.stdout,
        )
        broken = root / "broken.txt"
        broken.write_text("moon-facet login retry --json\n", encoding="utf-8")
        bad = run([str(executable), "help-snapshot", str(snapshot), str(broken)])
        require(bad.returncode == 2, f"expected malformed snapshot exit 2, got {bad.returncode}")

    # OpenAPI 3.x adapter: operations map to stable method+path topic ids.
    with tempfile.TemporaryDirectory(prefix="moon-facet-openapi-") as directory:
        root = Path(directory)
        required_spec = root / "required.openapi.json"
        required_spec.write_text(
            '{"openapi":"3.0.3","paths":{"/users":{"get":{"summary":"List users"},'
            '"post":{"summary":"Create user"}}}}',
            encoding="utf-8",
        )
        delivered_spec = root / "delivered.openapi.json"
        delivered_spec.write_text(
            '{"openapi":"3.0.3","paths":{"/users":{"get":{"summary":"List users"}}}}',
            encoding="utf-8",
        )
        api_run = run(
            [str(executable), "inventory", str(required_spec), str(delivered_spec), "--json"]
        )
        require(api_run.returncode == 1, f"expected OpenAPI exit 1, got {api_run.returncode}: {api_run.stdout}{api_run.stderr}")
        api_json = json.loads(api_run.stdout)
        require(
            any(i["topic_id"] == "post-users" and i["kind"] == "missing" for i in api_json["issues"]),
            api_run.stdout,
        )
        broken_spec = root / "broken.openapi.json"
        broken_spec.write_text('{"paths":{"/users":{"get":[]}}}', encoding="utf-8")
        api_bad = run([str(executable), "inventory", str(required_spec), str(broken_spec)])
        require(api_bad.returncode == 2, f"expected malformed spec exit 2, got {api_bad.returncode}")

    # SARIF 2.1.0 output for the Markdown audit.
    sarif_run = run([str(executable), "markdown", str(source), str(target), "--sarif"])
    require(sarif_run.returncode == 1, f"expected SARIF exit 1, got {sarif_run.returncode}")
    sarif = json.loads(sarif_run.stdout)
    require(sarif["version"] == "2.1.0", sarif)
    results = sarif["runs"][0]["results"]
    check_sarif(results)

    # Legacy two-file form still infers Markdown and supports a baseline.
    baseline = ROOT / "examples" / "manuals" / "baseline.txt"
    accepted = run([str(executable), str(source), str(target), "--baseline", str(baseline)])
    require(accepted.returncode == 0, accepted.stdout + accepted.stderr)

    stale = run([str(executable), str(source), str(source), "--baseline", str(baseline)])
    require(stale.returncode == 2, f"expected stale baseline exit 2, got {stale.returncode}")
    require("stale baseline topic ids: rollback" in stale.stdout, stale.stdout)

    # Lockfile baseline: deterministic `lock` output and missing/added/drift exit codes.
    lock_corpus = ROOT / "examples" / "corpus" / "lock"
    lock_source = lock_corpus / "required.topics.tsv"
    lock_handbook = lock_corpus / "handbook-v0.8.7.md"
    lock_json = lock_corpus / "facet.lock.json"
    with tempfile.TemporaryDirectory(prefix="moon-facet-lock-") as directory:
        out_a = Path(directory) / "a.lock.json"
        out_b = Path(directory) / "b.lock.json"
        lock_a = run([str(executable), "lock", str(lock_source), "--out", str(out_a)])
        require(lock_a.returncode == 0, f"expected lock exit 0, got {lock_a.returncode}: {lock_a.stdout}{lock_a.stderr}")
        lock_b = run([str(executable), "lock", str(lock_source), "--out", str(out_b)])
        require(lock_b.returncode == 0, lock_b.stdout + lock_b.stderr)
        require(out_a.read_bytes() == out_b.read_bytes(), "lockfile output is not deterministic")
        require(out_a.read_bytes() == lock_json.read_bytes(), "committed facet.lock.json does not match moon-facet lock output")
        bytes_lock = out_a.read_bytes()
        require(not bytes_lock.startswith(b"\xef\xbb\xbf") and b"\r" not in bytes_lock, "lockfile is not UTF-8 no-BOM LF-only")
        parsed_lock = json.loads(bytes_lock.decode("utf-8"))
        require(parsed_lock["lockfileVersion"] == 1, parsed_lock)
        require(parsed_lock["hashAlgorithmVersion"] == "fnv1a-64-v1", parsed_lock)
        ids = [entry["id"] for entry in parsed_lock["topics"]]
        require(ids == sorted(ids), f"lockfile topics are not sorted: {ids}")
        require(all(entry["source"] == "required.topics.tsv" for entry in parsed_lock["topics"]), parsed_lock)
        require(all(entry.get("required") is True for entry in parsed_lock["topics"]), parsed_lock)
        bad_lock = Path(directory) / "bad.lock.json"
        bad_lock.write_text("{", encoding="utf-8")
        bad_run = run([str(executable), "inventory", str(lock_source), str(lock_handbook), "--baseline", str(bad_lock)])
        require(bad_run.returncode == 2, f"expected bad-lockfile exit 2, got {bad_run.returncode}: {bad_run.stdout}{bad_run.stderr}")
        rejected = run([str(executable), "lock", str(lock_source), "--json"])
        require(rejected.returncode == 2, f"expected lock --json rejection exit 2, got {rejected.returncode}")
    lock_clean = run([str(executable), "inventory", str(lock_source), str(lock_handbook), "--baseline", str(lock_json), "--json"])
    require(lock_clean.returncode == 0, f"expected lock clean exit 0, got {lock_clean.returncode}: {lock_clean.stdout}{lock_clean.stderr}")
    lock_clean_json = json.loads(lock_clean.stdout)
    require(lock_clean_json["kind"] == "facet-lock-comparison", lock_clean_json)
    require(lock_clean_json["missing"] == [] and lock_clean_json["added"] == [] and lock_clean_json["baselineDrift"] == [], lock_clean_json)
    lock_added = run([str(executable), "inventory", str(lock_source), str(lock_corpus / "handbook-v0.8.7-added.md"), "--baseline", str(lock_json)])
    require(lock_added.returncode == 0, f"expected added exit 0, got {lock_added.returncode}: {lock_added.stdout}{lock_added.stderr}")
    require("added (1):" in lock_added.stdout and "quota-guardrails" in lock_added.stdout, lock_added.stdout)
    lock_missing = run([str(executable), "inventory", str(lock_source), str(lock_corpus / "handbook-v0.8.7-missing.md"), "--baseline", str(lock_json)])
    require(lock_missing.returncode == 1, f"expected lock missing exit 1, got {lock_missing.returncode}: {lock_missing.stdout}{lock_missing.stderr}")
    require("missing (1):" in lock_missing.stdout and "audit-trail" in lock_missing.stdout, lock_missing.stdout)
    lock_drift = run([str(executable), "inventory", str(lock_corpus / "renamed.topics.tsv"), str(lock_handbook), "--baseline", str(lock_json)])
    require(lock_drift.returncode == 3, f"expected baseline-drift exit 3, got {lock_drift.returncode}: {lock_drift.stdout}{lock_drift.stderr}")
    require("baseline-drift (4):" in lock_drift.stdout, lock_drift.stdout)
    lock_sarif = run([str(executable), "inventory", str(lock_corpus / "renamed.topics.tsv"), str(lock_corpus / "handbook-v0.8.7-missing.md"), "--baseline", str(lock_json), "--sarif"])
    require(lock_sarif.returncode == 3, f"expected lock SARIF drift exit 3, got {lock_sarif.returncode}: {lock_sarif.stdout}{lock_sarif.stderr}")
    require(json.loads(lock_sarif.stdout)["version"] == "2.1.0", lock_sarif.stdout)
    lock_collection = run([str(executable), "collection", str(lock_source), str(lock_handbook), "--baseline", str(lock_json)])
    require(lock_collection.returncode == 2, f"expected lockfile baseline on collection exit 2, got {lock_collection.returncode}")
    help_lock = run([str(executable), "--help"])
    require("moon-facet lock" in help_lock.stdout and "baseline-drift" in help_lock.stdout, help_lock.stdout)

    clean = run([str(executable), str(source), str(source)])
    require(clean.returncode == 0, clean.stdout + clean.stderr)
    require("4/4 topics covered" in clean.stdout, clean.stdout)

    # Strict failure on malformed input must never report a clean run.
    with tempfile.TemporaryDirectory(prefix="moon-facet-") as directory:
        malformed = Path(directory) / "bad.md"
        malformed.write_text("# Bad {#has space}\n", encoding="utf-8")
        invalid = run([str(executable), "markdown", str(source), str(malformed)])
        require(invalid.returncode == 2, f"expected input exit 2, got {invalid.returncode}")
        require("invalid topic annotation" in invalid.stdout, invalid.stdout)

    # Collection: one required inventory against many target manifests.
    with tempfile.TemporaryDirectory(prefix="moon-facet-collection-") as directory:
        root = Path(directory)
        req = root / "required.tsv"
        req.write_text("auth\tAuthentication\nbackup\tBackup\nexport\tExport\n", encoding="utf-8")
        zh = root / "zh.tsv"
        zh.write_text("auth\t认证\n", encoding="utf-8")
        en = root / "en.tsv"
        en.write_text("auth\t登录\nbackup\t备份\n", encoding="utf-8")
        coll = run([str(executable), "collection", str(req), str(zh), str(en), "--json"])
        require(coll.returncode == 1, f"expected collection exit 1, got {coll.returncode}: {coll.stdout}{coll.stderr}")
        coll_json = json.loads(coll.stdout)
        require(coll_json["required"] == 3, coll.stdout)
        require(coll_json["covered_in_all"] == 1, coll.stdout)
        require(coll_json["covered_in_any"] == 2, coll.stdout)
        docs = [target["document"] for target in coll_json["targets"]]
        require(docs == sorted(docs), f"collection targets are not sorted: {docs}")
        coll_sarif = run([str(executable), "collection", str(req), str(zh), str(en), "--sarif"])
        require(coll_sarif.returncode == 1, coll_sarif.stdout + coll_sarif.stderr)
        sarif = json.loads(coll_sarif.stdout)
        require(sarif["version"] == "2.1.0", sarif)
        check_sarif(sarif["runs"][0]["results"])

    # Lifecycle diff: previous release vs current release against one required list.
    with tempfile.TemporaryDirectory(prefix="moon-facet-diff-") as directory:
        root = Path(directory)
        req = root / "required.tsv"
        req.write_text("auth\tAuthentication\nbackup\tBackup\nexport\tExport\n", encoding="utf-8")
        prev = root / "prev.tsv"
        prev.write_text("auth\t认证\n", encoding="utf-8")
        curr = root / "curr.tsv"
        curr.write_text("auth\t登录\nexport\t导出\naudit\t审计\n", encoding="utf-8")
        diff_run = run([str(executable), "diff", str(req), str(prev), str(curr), "--json"])
        require(diff_run.returncode == 1, f"expected diff exit 1, got {diff_run.returncode}: {diff_run.stdout}{diff_run.stderr}")
        diff_json = json.loads(diff_run.stdout)
        states = {entry["topic_id"]: entry["state"] for entry in diff_json["entries"]}
        require(states.get("backup") == "still_open", diff_run.stdout)
        require(states.get("export") == "resolved", diff_run.stdout)
        require(states.get("audit") == "new", diff_run.stdout)
        fixed = root / "fixed.tsv"
        fixed.write_text("auth\t认证\nbackup\t备份\nexport\t导出\n", encoding="utf-8")
        diff_clean = run([str(executable), "diff", str(req), str(prev), str(fixed)])
        require(diff_clean.returncode == 0, diff_clean.stdout + diff_clean.stderr)

    # Multi-release trend: per-topic first/last/present curve across releases.
    with tempfile.TemporaryDirectory(prefix="moon-facet-trend-") as directory:
        root = Path(directory)
        req = root / "required.tsv"
        req.write_text("auth\tAuthentication\nbackup\tBackup\nexport\tExport\n", encoding="utf-8")
        v1 = root / "v1.tsv"
        v1.write_text("auth\t认证\n", encoding="utf-8")
        v2 = root / "v2.tsv"
        v2.write_text("auth\t登录\nexport\t导出\n", encoding="utf-8")
        trend_run = run([str(executable), "trend", str(req), str(v1), str(v2), "--json"])
        require(trend_run.returncode == 1, f"expected trend exit 1, got {trend_run.returncode}: {trend_run.stdout}{trend_run.stderr}")
        trend_json = json.loads(trend_run.stdout)
        require(trend_json["required"] == 3, trend_run.stdout)
        require(len(trend_json["releases"]) == 2, trend_run.stdout)
        by_id = {entry["topic_id"]: entry for entry in trend_json["entries"]}
        require(by_id["backup"]["present"] == [False, False], trend_run.stdout)
        require(by_id["backup"]["first"] == -1, trend_run.stdout)
        require(by_id["export"]["present"] == [False, True], trend_run.stdout)
        docs = [entry["topic_id"] for entry in trend_json["entries"]]
        require(docs == sorted(docs), f"trend entries are not sorted: {docs}")
        fixed = root / "fixed.tsv"
        fixed.write_text("auth\t认证\nbackup\t备份\nexport\t导出\n", encoding="utf-8")
        fixed2 = root / "fixed2.tsv"
        fixed2.write_text("auth\t认证\nbackup\t备份\nexport\t导出\n", encoding="utf-8")
        trend_clean = run([str(executable), "trend", str(req), str(fixed), str(fixed2)])
        require(trend_clean.returncode == 0, trend_clean.stdout + trend_clean.stderr)
        trend_sarif = run([str(executable), "trend", str(req), str(v1), str(v2), "--sarif"])
        require(trend_sarif.returncode == 1, f"expected trend SARIF exit 1, got {trend_sarif.returncode}")
        trend_sarif_json = json.loads(trend_sarif.stdout)
        require(trend_sarif_json["version"] == "2.1.0", trend_sarif.stdout)
        check_sarif(trend_sarif_json["runs"][0]["results"])
        clean_sarif = run([str(executable), "trend", str(req), str(fixed), str(fixed2), "--sarif"])
        require(clean_sarif.returncode == 0, clean_sarif.stdout + clean_sarif.stderr)
        clean_sarif_json = json.loads(clean_sarif.stdout)
        require(clean_sarif_json["runs"][0]["results"] == [], clean_sarif.stdout)

    # Mutually exclusive output formats and unknown options fail closed.
    mixed = run([str(executable), "markdown", str(source), str(target), "--json", "--sarif"])
    require(mixed.returncode == 2, f"expected mixed-format exit 2, got {mixed.returncode}")
    unknown = run([str(executable), "markdown", str(source), str(target), "--bogus"])
    require(unknown.returncode == 2, f"expected unknown-option exit 2, got {unknown.returncode}")

    # Remote inputs are opt-in. None of these cases opens a connection: the
    # default refuses before fetching, and --remote rejects loopback literals
    # at the URL policy, so this section needs no network in CI.
    remote_off = run([
        str(executable), "inventory",
        "https://example.invalid/required.json",
        "https://example.invalid/actual.json",
    ])
    require(remote_off.returncode == 2, f"expected remote-off exit 2, got {remote_off.returncode}")
    require("remote input is disabled by default" in remote_off.stdout, remote_off.stdout)

    no_follow_alone = run([
        str(executable), "markdown", str(source), str(target), "--no-follow",
    ])
    require(no_follow_alone.returncode == 2, f"expected --no-follow-alone exit 2, got {no_follow_alone.returncode}")
    require("--no-follow requires --remote" in no_follow_alone.stdout, no_follow_alone.stdout)

    for url in ("http://127.0.0.1:1/a.json", "http://localhost:1/a.json"):
        blocked = run([
            str(executable), "inventory", url, str(required), "--remote",
        ])
        require(blocked.returncode == 2, f"expected private-address exit 2 for {url}, got {blocked.returncode}")
        require("remote-private-address" in blocked.stdout, blocked.stdout)

    duplicate_remote = run([
        str(executable), "markdown", str(source), str(target), "--remote", "--remote",
    ])
    require(duplicate_remote.returncode == 2, f"expected duplicate --remote exit 2, got {duplicate_remote.returncode}")

    help_text = run([str(executable), "--help"])
    require("--remote" in help_text.stdout and "--no-follow" in help_text.stdout, help_text.stdout)
    require("--ref-dir" in help_text.stdout and "--spec-depth" in help_text.stdout, help_text.stdout)
    require("--format" in help_text.stdout and "reStructuredText" in help_text.stdout, help_text.stdout)

    # Multi-file specification directory + parameter-level capabilities.
    specs = ROOT / "examples" / "specs"
    deep = run([
        str(executable), "inventory",
        str(specs / "fleet-api.json"), str(specs / "fleet-api-v0.5.json"),
        "--ref-dir", str(specs), "--spec-depth", "schema",
    ])
    require(deep.returncode == 1, f"expected parameter-level gap exit 1, got {deep.returncode}: {deep.stdout}{deep.stderr}")
    require("missing topic get-backups.param.state" in deep.stdout, deep.stdout)
    require("missing topic get-backups-param-backup-id.response.200.bytes" in deep.stdout, deep.stdout)

    shallow = run([
        str(executable), "inventory",
        str(specs / "fleet-api.json"), str(specs / "fleet-api-v0.5.json"),
        "--ref-dir", str(specs),
    ])
    require(shallow.returncode == 0, f"operation-level view of the same pair must stay clean: {shallow.stdout}{shallow.stderr}")

    no_refs = run([
        str(executable), "inventory",
        str(specs / "fleet-api.json"), str(specs / "fleet-api-v0.5.json"),
        "--spec-depth", "schema",
    ])
    require(no_refs.returncode == 2 and "ref-missing" in no_refs.stdout, f"expected ref-missing exit 2, got {no_refs.returncode}: {no_refs.stdout}{no_refs.stderr}")

    print("moon-facet CLI acceptance passed: clean=0, gap=1, input/stale-baseline=2, lock-baseline-drift=3; JSON and SARIF verified; lockfile baseline verified; remote opt-in gate verified; specification directory and parameter-level view verified")


if __name__ == "__main__":
    main()
