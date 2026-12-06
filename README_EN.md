# moon-facet

[中文](./README.md)

`moon-facet` is a deterministic cross-document topic coverage auditor written in MoonBit. Markdown headings opt into a stable identity with `{#topic-id}`. A heading may be renamed, translated, or moved without losing its correspondence, while missing, duplicate, and target-only topics are reported.

## Install

```sh
moon add Duckweed/moon-facet@0.2.0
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
```

The built CLI returns `0` for a clean audit, `1` for coverage findings, and `2` for invalid arguments, input, annotations, or stale baseline entries.

The pure audit core runs on Native, JavaScript, Wasm, and Wasm-GC. Native additionally provides file I/O. Current scope is Markdown ATX headings; the tool does not judge prose quality and does not use fuzzy or AI-based semantic matching.
