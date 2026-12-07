#!/usr/bin/env python3
"""Process-level acceptance tests for the corpus adapter."""

import json
import subprocess
import sys
import tempfile
from pathlib import Path

SCRIPT = Path(__file__).with_name("check_bilingual_corpus.py")


def run(root: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run([sys.executable, str(SCRIPT), str(root), "--json"], check=False, capture_output=True, text=True)


with tempfile.TemporaryDirectory() as raw:
    root = Path(raw)
    pair = root / "solution" / "0001.Two Sum"
    pair.mkdir(parents=True)
    (pair / "README.md").write_text("# 两数之和\n", encoding="utf-8")
    (pair / "README_EN.md").write_text("# Two Sum\n", encoding="utf-8")
    completed = run(root)
    assert completed.returncode == 0, completed.stderr
    assert json.loads(completed.stdout)["paired"] == 1
    missing = root / "solution" / "0002.Add Two Numbers"
    missing.mkdir()
    (missing / "README.md").write_text("# 两数相加\n", encoding="utf-8")
    completed = run(root)
    assert completed.returncode == 1
    assert json.loads(completed.stdout)["missing_english"] == ["solution/0002.Add Two Numbers"]

print("bilingual corpus adapter: ok")
