"""One-command end-to-end corpus check. Its output is meant to be pasted as-is.

The corpus is a single capability inventory (14 capabilities of the Fleet
Console, a synthetic product written for this repository) expressed as:

* ``required.topics.tsv``      - the canonical inventory, stable id + title;
* ``handbook-zh.md``           - a Chinese handbook, translated titles, its own
                                 chapter order and heading levels;
* ``handbook-en.md``           - an English handbook with different wording yet
                                 again, and a different order;
* ``handbook-zh-v0.5.md``      - the next handbook revision: one title reworded
                                 and one capability genuinely deleted;
* ``required-api.topics.tsv`` + ``api-v0.4.yaml`` / ``api-v0.5.yaml``
                               - the backup API as an OpenAPI document in YAML,
                                 where 0.5 drops one operation;
* ``rst/required.topics.tsv`` + ``rst/handbook-v0.7.rst`` /
  ``rst/handbook-v0.8.rst`` / ``rst/handbook-v0.8-deleted.rst`` /
  ``rst/handbook-v0.8-levels.rst`` /
  ``rst/handbook-v0.8.3-transitions.rst`` /
  ``rst/handbook-v0.8.4-fields.rst`` /
  ``rst/handbook-v0.8.5-versions.rst``
                               - a reStructuredText corpus using underline-only,
                                 overline+underline, ~ / ^ heading levels and
                                 transition blocks between paragraphs, field lists and version directives,
                                 where 0.8 adds a capability, moves sections
                                 (not a gap), and a replay revision deletes one
                                 capability;
* ``adoc/handbook-v0.8.6.adoc``
                              - an AsciiDoc corpus using the title and
                                attribute-entry subset (``=`` heading levels,
                                attribute lines skipped, other structures as
                                body text), mapped onto the same capability ids;
* ``lock/required.topics.tsv`` + ``lock/facet.lock.json`` +
  ``lock/handbook-v0.8.7.md`` / ``lock/handbook-v0.8.7-added.md`` /
  ``lock/handbook-v0.8.7-missing.md`` / ``lock/renamed.topics.tsv``
                              - a lockfile baseline corpus: the committed
                                deterministic ``facet.lock.json``, a clean
                                target, an added capability (listed, exit 0),
                                a missing capability (exit 1) and a renamed
                                source manifest for baseline-drift (exit 3).

Two things are being demonstrated, and neither is a document-quality check or a
spec linter:

1. A capability that is only *rewritten* (translated, retitled, moved, re-nested
   or reformatted from Markdown into YAML) is not a gap: matching happens on the
   explicit id, not on text similarity.
2. A capability that is *removed* is reported with its id and the document it
   was missing from, with a stable exit code 1 that a CI gate can act on.

Run: ``python scripts/check_e2e_corpus.py``
"""

from __future__ import annotations

from pathlib import Path
import sys
import tempfile

from check_cli import ROOT, build_cli, require, run


# The RST corpus carries Chinese titles, and Windows runners default stdout to a
# legacy code page that cannot encode them (UnicodeEncodeError on print). Pin the
# report stream to UTF-8 so the same script is honest on every platform.
for _stream in (sys.stdout, sys.stderr):
    if hasattr(_stream, "reconfigure"):
        _stream.reconfigure(encoding="utf-8", errors="replace")


CORPUS = Path("examples") / "corpus"

# Set once from main(); show() prepends it to every command line.
EXECUTABLE: Path | None = None


def show(title: str, args: list[str], expected_code: int, expected: list[str]) -> str:
    """Run one scenario, print it, and check it against explicit expectations."""
    result = run([str(EXECUTABLE), *args])
    command = " ".join(["moon-facet", *args])
    print(f"$ {command}")
    print(result.stdout.rstrip("\n"))
    print(f"  exit={result.returncode}")
    print()
    require(
        result.returncode == expected_code,
        f"{title}: expected exit {expected_code}, got {result.returncode}\n{result.stdout}{result.stderr}",
    )
    for needle in expected:
        require(needle in result.stdout, f"{title}: output is missing {needle!r}\n{result.stdout}")
    return result.stdout


def main() -> None:
    global EXECUTABLE
    EXECUTABLE = build_cli()
    executable = EXECUTABLE
    corpus = str(CORPUS)

    print("== 1. one inventory, two languages: translated titles and moved chapters")
    print("   zh and en handbooks declare the same 14 capability ids, so this is clean.")
    clean = show(
        "clean bilingual pair",
        [
            "collection",
            f"{corpus}/required.topics.tsv",
            f"{corpus}/handbook-zh.md",
            f"{corpus}/handbook-en.md",
        ],
        0,
        ["14/14 covered in all", "14/14 covered"],
    )

    print("== 2. same inventory, next handbook revision, one real capability deleted")
    print("   the retitled section keeps its id and is not reported; the deleted")
    print("   capability is reported with its id and its owning document.")
    gap = show(
        "deleted capability",
        [
            "collection",
            f"{corpus}/required.topics.tsv",
            f"{corpus}/handbook-zh-v0.5.md",
        ],
        1,
        ["13/14 covered", "missing topic restore-point", "handbook-zh-v0.5.md"],
    )
    require("manual-restore" not in gap, f"a retitled section must not be reported:\n{gap}")

    print("== 3. the same comparison across formats: canonical TSV against an OpenAPI YAML")
    show(
        "yaml spec covers every operation",
        [
            "inventory",
            f"{corpus}/required-api.topics.tsv",
            f"{corpus}/api-v0.4.yaml",
        ],
        0,
        ["6/6 topics covered"],
    )

    print("== 4. the next spec revision drops one operation")
    spec_gap = show(
        "removed spec operation",
        [
            "inventory",
            f"{corpus}/required-api.topics.tsv",
            f"{corpus}/api-v0.5.yaml",
        ],
        1,
        ["5/6 topics covered", "missing topic post-backups-param-backup-id-restore"],
    )
    require(
        "kick off a backup job" not in spec_gap,
        f"a reworded summary must not be reported:\n{spec_gap}",
    )

    print("== 5. the same inventory as a JSON capability list")
    print("   the JSON list and the Chinese handbook declare the same ids with")
    print("   different titles, so a change of format is not a change of capability.")
    show(
        "json capability list",
        [
            "inventory",
            f"{corpus}/required.topics.tsv",
            f"{corpus}/handbook-zh.capabilities.json",
        ],
        0,
        ["14/14 topics covered"],
    )

    print("== 6. a third specification family: AsyncAPI channels, translated and reordered")
    print("   the 2026-05 event bus renames every summary to Chinese and reorders the")
    print("   channels; the subscribe/publish operations are unchanged, so it is clean.")
    show(
        "asyncapi reworded and reordered",
        [
            "inventory",
            f"{corpus}/events-2026-04.yaml",
            f"{corpus}/events-2026-05.yaml",
        ],
        0,
        ["4/4 topics covered"],
    )

    print("== 7. the next event bus revision drops one real operation")
    print("   the 2026-06 bus merges the settlement notice away, so the subscribe")
    print("   capability is missing and named by id.")
    events_gap = show(
        "asyncapi removed operation",
        [
            "inventory",
            f"{corpus}/events-2026-04.yaml",
            f"{corpus}/events-2026-06.yaml",
        ],
        1,
        ["3/4 topics covered", "missing topic subscribe-orders-settled"],
    )
    require(
        "调整可用库存" not in events_gap,
        f"a reworded summary must not be reported:\n{events_gap}",
    )

    print("== 8. reStructuredText: headings use the same {#id} annotations")
    print("   v0.7 uses underline-only and overline+underline forms; it lacks the")
    print("   new audit-export capability declared by required.topics.tsv.")
    rst_old = show(
        "rst previous release missing new capability",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/rst/handbook-v0.7.rst",
        ],
        1,
        ["6/7 topics covered", "missing topic audit-export"],
    )
    require(
        "manual-restore" not in rst_old,
        f"a present translated section must not be reported:\n{rst_old}",
    )

    print("== 9. reStructuredText: sections moved and retitled, no gap; a new capability is an orphan")
    print("   v0.8 reorders every section, renames titles and changes underline styles.")
    rst_moved = show(
        "rst moved sections are not gaps",
        [
            "inventory",
            f"{corpus}/rst/handbook-v0.7.rst",
            f"{corpus}/rst/handbook-v0.8.rst",
        ],
        1,
        ["6/6 topics covered", "orphan topic audit-export"],
    )
    require(
        "missing topic" not in rst_moved,
        f"moved sections must not be missing:\n{rst_moved}",
    )

    print("== 10. reStructuredText: the next revision deletes a real capability")
    rst_deleted = show(
        "rst deleted capability",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/rst/handbook-v0.8-deleted.rst",
        ],
        1,
        ["6/7 topics covered", "missing topic manual-restore"],
    )
    require(
        "audit-export" not in rst_deleted,
        f"the newly added capability must stay covered:\n{rst_deleted}",
    )
    require(
        "account-security" not in rst_deleted,
        f"a moved section must not be reported:\n{rst_deleted}",
    )

    print("== 11. reStructuredText: v0.8 covers the complete inventory")
    show(
        "rst complete inventory",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/rst/handbook-v0.8.rst",
        ],
        0,
        ["7/7 topics covered"],
    )

    print("== 12. reStructuredText: tilde and caret heading levels keep the same ids")
    show(
        "rst tilde and caret levels",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/rst/handbook-v0.8-levels.rst",
        ],
        0,
        ["7/7 topics covered"],
    )

    print("== 13. reStructuredText: transition blocks between paragraphs keep headings and ids")
    show(
        "rst transition blocks",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/rst/handbook-v0.8.3-transitions.rst",
        ],
        0,
        ["7/7 topics covered"],
    )

    print("== 14. reStructuredText: field lists with continuations and empty bodies keep headings")
    show(
        "rst field lists",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/rst/handbook-v0.8.4-fields.rst",
        ],
        0,
        ["7/7 topics covered"],
    )

    print("== 15. reStructuredText: version directives attach since/changed/deprecated to headings")
    show(
        "rst version directives",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/rst/handbook-v0.8.5-versions.rst",
        ],
        0,
        ["7/7 topics covered", "since=1.0", "changed=1.4", "deprecated=3.0"],
    )

    print("== 16. AsciiDoc: heading levels and skipped attribute entries keep the same ids")
    show(
        "adoc handbook",
        [
            "inventory",
            f"{corpus}/rst/required.topics.tsv",
            f"{corpus}/adoc/handbook-v0.8.6.adoc",
        ],
        0,
        ["7/7 topics covered"],
    )

    print("== 17. lockfile baseline: deterministic facet.lock.json separates missing, added and baseline-drift")
    committed_lock = CORPUS / "lock" / "facet.lock.json"
    committed_bytes = committed_lock.read_bytes()
    require(
        not committed_bytes.startswith(b"\xef\xbb\xbf") and b"\r" not in committed_bytes,
        "committed facet.lock.json must be UTF-8 without BOM and LF-only",
    )
    with tempfile.TemporaryDirectory() as tmp:
        first_out = Path(tmp) / "first.lock.json"
        second_out = Path(tmp) / "second.lock.json"
        for out_path in (first_out, second_out):
            generated = run([
                str(executable),
                "lock",
                f"{corpus}/lock/required.topics.tsv",
                "--out",
                str(out_path),
            ])
            require(
                generated.returncode == 0,
                f"lock command failed: {generated.stdout}{generated.stderr}",
            )
            print(f"$ moon-facet lock {corpus}/lock/required.topics.tsv --out {out_path.name}")
            print(generated.stdout.rstrip("\n"))
            print("  exit=0")
            print()
        require(
            first_out.read_bytes() == second_out.read_bytes(),
            "two lock runs on the same input produced different bytes",
        )
        require(
            first_out.read_bytes() == committed_bytes,
            "committed examples/corpus/lock/facet.lock.json is stale; regenerate it with moon-facet lock",
        )
        require(
            str(ROOT).encode("utf-8") not in first_out.read_bytes(),
            "lockfile must not embed a machine checkout path",
        )
    show(
        "lock baseline clean",
        [
            "inventory",
            f"{corpus}/lock/required.topics.tsv",
            f"{corpus}/lock/handbook-v0.8.7.md",
            "--baseline",
            f"{corpus}/lock/facet.lock.json",
        ],
        0,
        ["missing (0):", "added (0):", "baseline-drift (0):"],
    )
    show(
        "lock baseline added capability is listed, not a failure",
        [
            "inventory",
            f"{corpus}/lock/required.topics.tsv",
            f"{corpus}/lock/handbook-v0.8.7-added.md",
            "--baseline",
            f"{corpus}/lock/facet.lock.json",
        ],
        0,
        ["missing (0):", "added (1):", "- quota-guardrails"],
    )
    show(
        "lock baseline missing capability exits 1",
        [
            "inventory",
            f"{corpus}/lock/required.topics.tsv",
            f"{corpus}/lock/handbook-v0.8.7-missing.md",
            "--baseline",
            f"{corpus}/lock/facet.lock.json",
        ],
        1,
        ["missing (1):", "- audit-trail", "added (0):"],
    )
    show(
        "lock baseline drift exits 3",
        [
            "inventory",
            f"{corpus}/lock/renamed.topics.tsv",
            f"{corpus}/lock/handbook-v0.8.7.md",
            "--baseline",
            f"{corpus}/lock/facet.lock.json",
        ],
        3,
        ["baseline-drift (4):", 'source "required.topics.tsv" -> "renamed.topics.tsv"'],
    )

    # Determinism: the same input twice gives byte-identical output.
    again = run([
        str(executable),
        "collection",
        f"{corpus}/required.topics.tsv",
        f"{corpus}/handbook-zh-v0.5.md",
    ])
    require(again.returncode == 1, f"determinism run: unexpected exit {again.returncode}")
    require(
        again.stdout == gap,
        "the same input produced different output on a second run:\n"
        f"{gap}\n---\n{again.stdout}",
    )

    print("corpus check passed: rewritten capabilities are clean, a deleted capability is a code-1 finding")


if __name__ == "__main__":
    main()
