"""One-command local reproduction of the code-scanning upload.

Runs the CLI exactly as `.github/workflows/code-scanning.yml` does, then checks the
report against what GitHub code scanning requires:

* SARIF 2.1.0 with `$schema`, `version`, and one run carrying `tool.driver.name`;
* every rule referenced by a result is declared in `tool.driver.rules`;
* every result has `ruleId`, `level`, `message.text` and at least one
  `locations[].physicalLocation.artifactLocation.uri`.

The CLI exits with code 1 when it finds gaps, which is the expected outcome for the
fixture: the report is the product here, not a passing gate. The script writes the
canonical fixture `capability-gaps.sarif` at the repository root with POSIX path
separators and LF line endings, so the same committed bytes are reproduced on
Windows and Linux (CI asserts `git diff --exit-code -- capability-gaps.sarif`).

Run: ``python scripts/check_sarif_report.py``
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CORPUS = (Path("examples") / "corpus").as_posix()


def main() -> None:
    command = [
        "moon",
        "run",
        "cmd/moon-facet",
        "--target",
        "native",
        "--",
        "collection",
        f"{CORPUS}/required.topics.tsv",
        f"{CORPUS}/handbook-zh-v0.5.md",
        "--sarif",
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
    print(f"  exit={result.returncode} (1 means gaps were found, which is expected)")
    if result.returncode not in (0, 1):
        raise SystemExit(result.stdout + result.stderr)
    if not result.stdout.strip():
        raise SystemExit("the CLI produced no SARIF on stdout")

    report = json.loads(result.stdout)
    if report.get("version") != "2.1.0":
        raise SystemExit(f"unexpected SARIF version: {report.get('version')}")
    if not report.get("$schema", "").endswith("sarif-2.1.0.json"):
        raise SystemExit(f"unexpected $schema: {report.get('$schema')}")
    runs = report.get("runs") or []
    if len(runs) != 1:
        raise SystemExit(f"expected exactly one run, got {len(runs)}")
    run = runs[0]
    driver = run.get("tool", {}).get("driver", {})
    if not driver.get("name"):
        raise SystemExit("tool.driver.name is missing")
    rules = {rule.get("id") for rule in driver.get("rules", []) if rule.get("id")}
    results = run.get("results") or []
    for entry in results:
        rule_id = entry.get("ruleId")
        if rule_id not in rules:
            raise SystemExit(f"result references undeclared rule: {rule_id}")
        if not entry.get("level"):
            raise SystemExit(f"result without level: {entry}")
        if not entry.get("message", {}).get("text"):
            raise SystemExit(f"result without message.text: {entry}")
        locations = entry.get("locations") or []
        if not locations:
            raise SystemExit(f"result without a location: {entry}")
        uri = locations[0].get("physicalLocation", {}).get("artifactLocation", {}).get("uri")
        if not uri:
            raise SystemExit(f"result location without a uri: {entry}")

    print(f"  tool.driver.name={driver['name']}  rules={sorted(rules)}")
    print(f"  results={len(results)}  first={results[0]['ruleId']}:{results[0]['properties']['topic_id'] if results else '-'}")
    target = ROOT / "capability-gaps.sarif"
    target.write_text(result.stdout, encoding="utf-8", newline="\n")
    print(f"  wrote {target.relative_to(ROOT)} ({len(result.stdout)} chars)")
    print("SARIF report validated for code scanning")


if __name__ == "__main__":
    sys.exit(main())
