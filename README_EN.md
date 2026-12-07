# moon-facet

[中文](./README.md)

`moon-facet` is a deterministic cross-document topic coverage auditor written in MoonBit. Markdown headings opt into a stable identity with `{#topic-id}`. A heading may be renamed, translated, or moved without losing its correspondence, while missing, duplicate, and target-only topics are reported.

## Install

```sh
git clone https://github.com/Duckweed-yhb/moon-facet
cd moon-facet
moon test
```

## Example

```markdown
# Account security {#account-security}
## Backup {#backup}
```

```sh
moon run cmd/moon-facet --target native -- source.md target.md
moon run cmd/moon-facet --target native -- source.md target.md --json
moon run cmd/moon-facet --target native -- source.md target.md --baseline accepted.txt
moon run cmd/moon-facet --target native -- expected.tsv actual.tsv --inventory
```

The built CLI returns `0` for a clean audit, `1` for coverage findings, and `2` for invalid arguments, input, annotations, or stale baseline entries.

For large repositories that use paired `README.md` / `README_EN.md` files, audit directory-level bilingual coverage separately:

```sh
python scripts/check_bilingual_corpus.py path/to/corpus --require-pairs 100 --json
python scripts/check_bilingual_corpus_test.py
```

This thin adapter discovers file pairs only; it does not claim that paired files are semantically equivalent. The Chinese report [`参赛资料/公开语料评估-doocs-leetcode.md`](./参赛资料/公开语料评估-doocs-leetcode.md) records a commit-pinned evaluation of `doocs/leetcode` and its licensing boundary.

The pure audit core runs on Native, JavaScript, Wasm, and Wasm-GC. Native additionally provides file I/O. Current scope is Markdown ATX headings, with a separate filesystem adapter for corpus-level file pairing. The tool does not judge prose quality and does not use fuzzy or AI-based semantic matching.
