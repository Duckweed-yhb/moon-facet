#!/usr/bin/env python3
"""Audit README.md/README_EN.md coverage in a documentation corpus."""

from __future__ import annotations

import argparse
import json
from pathlib import Path


def discover(root: Path) -> tuple[list[str], list[str], list[str]]:
    chinese = {path.parent.relative_to(root).as_posix() for path in root.rglob("README.md")}
    english = {path.parent.relative_to(root).as_posix() for path in root.rglob("README_EN.md")}
    return sorted(chinese & english), sorted(chinese - english), sorted(english - chinese)


def main() -> int:
    parser = argparse.ArgumentParser(description="audit README.md/README_EN.md pairs")
    parser.add_argument("root", type=Path)
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--require-pairs", type=int, default=1)
    args = parser.parse_args()
    if not args.root.is_dir():
        parser.error(f"not a directory: {args.root}")
    if args.require_pairs < 0:
        parser.error("--require-pairs must be non-negative")
    paired, missing_english, missing_chinese = discover(args.root)
    result = {
        "root": str(args.root.resolve()),
        "paired": len(paired),
        "missing_english": missing_english,
        "missing_chinese": missing_chinese,
        "minimum_pairs": args.require_pairs,
        "clean": len(paired) >= args.require_pairs and not missing_english and not missing_chinese,
    }
    if args.json:
        print(json.dumps(result, ensure_ascii=False, sort_keys=True))
    else:
        print(f"paired directories: {len(paired)}")
        print(f"missing README_EN.md: {len(missing_english)}")
        for path in missing_english:
            print(f"- {path or '.'}")
        print(f"missing README.md: {len(missing_chinese)}")
        for path in missing_chinese:
            print(f"- {path or '.'}")
    return 0 if result["clean"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
