# moon-facet

[中文](./README.md)

A format-independent kernel for comparing capability inventories by stable identity and governing their coverage. Explicit, stable topic IDs let it compare many inventories: a heading or entry may be renamed, translated, or moved without losing correspondence, while missing, duplicate, orphaned, and stale-baseline capabilities are reported deterministically. The core comparison model is not bound to Markdown; Markdown headings are only the first input adapter. The same kernel applies to manuals, API capability lists, release checklists, and CI governance.

## The real problem

One product capability may appear in a Chinese manual, an English manual, CLI `--help`, an OpenAPI/AsyncAPI description, and a release checklist. Titles change under translation, renaming, and section moves, so text diffing creates false positives; single-document quality tools cannot answer whether every required capability is covered by every target. moon-facet maps each source into one stable capability identity space, then reports missing, duplicate, orphaned, and release-trend findings deterministically for CI.

This is a developer tool for multi-source capability governance. It does not replace documentation-quality tools such as MoonDocCheck/moondockit, OpenAPI semantic compatibility tools such as moonapi_check/oas-auth-diff, or generic SARIF builders such as sarifkit. Markdown and OpenAPI are input adapters, SARIF is an output adapter, and the independent core is stable cross-source identity and coverage governance.

## Quick demo (one command)

The repository ships two synthetic manuals: `source.md` declares four topics (`upgrade` / `backup` / `rollback` / `verify`), while `target.md` omits `rollback`. One command shows which capability the target manual fails to declare:

```sh
moon run cmd/moon-facet --target native -- markdown examples/manuals/source.md examples/manuals/target.md
```

Observed local output (exit code `1` means a gap was found):

```text
examples/manuals/source.md -> examples/manuals/target.md: 3/4 topics covered
- missing topic rollback (Roll back a failed migration)
```

The example demonstrates both sides of the contract: translated, renamed, or moved `backup` and `account-security` sections do not become false positives while their stable IDs remain; removing the real `rollback` capability is still detected without fuzzy title matching.

## Implemented capabilities

### Stable topic identity

Markdown headings opt into a stable identity with a `{#topic-id}` annotation:

```markdown
# Account security {#account-security}
## Backup {#backup}
```

Another manual may rename, translate, or move the section; matching the same ID means the topic is covered:

```markdown
## 备份与恢复 {#backup}
# 账户安全设置 {#account-security}
```

Plain headings are never guessed as topic IDs. The tool does not use heading similarity to imitate a deterministic match.

### Input adapters

- **Markdown**: parses `{#topic-id}` annotations in ATX headings; strict mode rejects malformed annotations.
- **TSV manifest**: one `id<TAB>title` per line, easy to generate from any language; blank lines and `#` comments are ignored, empty fields, invalid IDs, and wrong column counts fail closed.
- **JSON capability list**: parses `{"capabilities":[{"id":"...","title":"..."}]}`; invalid JSON, missing fields, wrong types, and invalid IDs fail closed.
- **OpenAPI 3.x / AsyncAPI 2.x**: extracts each operation from `paths` or `channels` and maps it to a stable topic ID (verb plus normalized path; a parameter segment `{user_id}` becomes `param-user-id`, lowercased and hyphen-joined). The title is `summary`, then `operationId`, then `verb path`. Before extraction, path items and operation nodes are dereferenced locally: internal `#/components/...`, `#/paths/...`, `#/definitions/...` pointers and relative cross-file references (`./common.json#/...`, `../common/schemas.json#/...`, read through a caller-supplied loader) are supported; an `http(s)://` absolute reference is not joined as a relative path, and the whole URL is handed to the injected loader (the `remote/` package supplies prefetched documents with failure degradation). Invalid JSON, missing `paths`/`channels`, duplicate `operationId`, invalid path templates, non-object nodes, unknown verbs, and a failed `$ref` resolution all fail closed; no third-party spec parser is pulled in.

### `$ref` resolution error codes

| Code | Meaning | Trigger |
| --- | --- | --- |
| `ref-cycle` | The reference chain revisits an already visited target: a cycle | Following a `$ref` hits the same document fragment already on the resolution stack; the resolver returns an error instead of recursing forever |
| `ref-missing` | The reference target does not exist, or the loader cannot read the referenced file | A JSON Pointer segment misses an object key, an array index is out of bounds (e.g. `#/tags/9`), or the cross-file/remote loader returns a read failure; remote failures carry a `remote-unreachable` / `remote-timeout` / `remote-bad-status` / `remote-oversized` / `remote-bad-json` / `remote-unsupported-scheme` / `remote-too-many-redirects` detail tag in the message, while the stable code stays `ref-missing` |
| `ref-invalid` | Malformed reference or pointer | `$ref` is not a string, the pointer stops at a scalar, or an array segment is not a valid index (non-numeric, negative `-1`, leading zero `01`, append marker `-`) |

Array segments follow RFC 6901: a plain nonnegative integer (including `0`) selects that element, an out-of-bounds index is `ref-missing`, and a non-numeric segment, a negative index, a leading-zero index, or `-` is `ref-invalid`. Empty object keys and trailing empty member segments are preserved; a non-empty fragment that does not begin with `/` is `ref-invalid`.

For input that is not fully trusted, prefer `fetch_json_public`. It rejects localhost, authorities containing user information, IPv4 loopback/private/link-local/CGNAT/unspecified/multicast ranges, and IPv6 `::`/`::1` literals before the initial request and every redirect. This is a fail-fast baseline, not DNS-rebinding protection; hostile inputs still require address resolution and pinning at the host transport boundary.

### Remote `$ref` (`remote/` package)

`remote/` provides optional `http(s)` document prefetching for the resolver: it scans literal `$ref` URLs in the spec, fetches each URL at most once within one audit, and applies a timeout, a response byte cap, non-2xx, invalid JSON, and unreachable degradation. Failures return a `Result` carrying a `remote-*` detail tag instead of being silently treated as an empty document; prefetched documents are handed back to the synchronous resolution core through a combined loader. The body is accumulated chunk by chunk: after each chunk the running byte count is checked, and once the limit is exceeded the connection is closed and the remainder is never read into memory, so the resident payload stays within `max_bytes` plus one in-flight chunk. Redirects are followed minimally for `301/302/303/307/308` responses carrying a `Location`: a relative reference is resolved against the current URL, only `http`/`https` are allowed, at most 3 hops are followed, and revisiting an already visited URL (a cycle) aborts immediately. The whole chain shares one timeout budget; the deadline is not reset between hops, and every hop body still obeys the chunked `max_bytes` cap. Oversized bodies, the hop limit, and cycles map to `remote-oversized` / `remote-too-many-redirects`. Transport reuses only the toolchain-bundled `moonbitlang/core/async/http` (Apache-2.0); no third-party HTTP client is pulled in. The package compiles to native / wasm / js, not wasm-gc.

**Tested scope**: on native / wasm, an in-process minimal HTTP server hosting two small mutually linked JSON schemas is exercised for real fetching and recursive prefetch, along with 404, invalid JSON, oversized response, and unreachable degradation; js runs unit cases only. The probe lives in `examples/remote-probe` (`moon run examples/remote-probe --target native`; it reaches the public internet and loopback endpoints, and CI does not run it). Results below are from a native local run on 2026-12-08. The local controlled TLS material is generated by Python scripts under `examples/remote-probe/local-certs/` (`cryptography` 51.0.1; no openssl CLI on this machine); private keys are not committed.

#### Public-network probe results (native, 2026-12-08)

| Endpoint | Scenario | Public size | Our classification | Verdict |
| --- | --- | --- | --- | --- |
| `https://jsonplaceholder.typicode.com/todos/1` | Valid-cert HTTPS + 200 JSON | 83 bytes (Content-Length), 66 chars after parse | `OK` | **Pass**: TLS handshake succeeded, system root chain accepted |
| `https://jsonplaceholder.typicode.com/todos/999999` | 404 | empty body | `remote-bad-status` HTTP 404 | **Pass**: non-2xx classified correctly |
| `http://api.github.com` | 301 to `https://api.github.com/`; final 200 after 1 hop | 2262-char JSON after follow | `OK` | **Pass**: `Location` is read and a second request follows 1 hop to the final 200 JSON |
| `http://jsonplaceholder.typicode.com/todos/1` | Plain HTTP + 200 JSON | 83 bytes | `OK` | **Pass**: direct http scheme |
| `https://raw.githubusercontent.com/github/rest-api-description/main/descriptions/ghes-3.16/ghes-3.16.json` | ~10.32 MiB large response | 10,824,159 bytes (full GET finished in 779 ms on this machine) | After the streaming-bounded rework, 5 reruns: 1 `remote-oversized` (4185 ms, aborted at the 1 MiB cap); 2 `remote-unreachable` (`TransportError`, socket semaphore timeout); 2 `remote-timeout` (30s budget) | **The oversized branch was reached on the public large response**: the `remote-oversized` classification fired once; the other runs hit local-to-raw.githubusercontent transport volatility before the cap, rather than reading the whole body into memory |

#### Local controlled-certificate probe (native / Windows Schannel, 2026-12-08)

Local `127.0.0.1` controlled endpoints are split into two groups. Group A goes through `remote.fetch_json` (the package default `SystemRoot`); group B connects directly to the core client with `CustomPemFile` trusting the test CA, to isolate hostname and validity checks that still apply once the chain is trusted. Neither group uses `NoVerification` or skips the hostname check.

**Group A: `fetch_json`, default system-root validation**

| Local endpoint | Certificate scenario | Our classification | Verdict |
| --- | --- | --- | --- |
| `https://127.0.0.1:18441/ok` | Issued by test CA, SAN `127.0.0.1`/`localhost`, valid period | `remote-unreachable`: chain issued by an untrusted authority | **Rejected**: private root is not in the system roots; chain verification works |
| `https://127.0.0.1:18442/ok` | Self-signed, SAN `127.0.0.1`, valid period | `remote-unreachable`: chain issued by an untrusted authority | **Rejected**: self-signed root is untrusted |
| `https://127.0.0.1:18443/ok` | Issued by test CA, SAN `localhost` only (no IP) | `remote-unreachable`: chain issued by an untrusted authority | **Rejected**; the chain stage reports before the hostname check, which is isolated in group B |
| `https://127.0.0.1:18444/ok` | Issued by test CA, SAN `127.0.0.1`, past validity | `remote-unreachable`: chain issued by an untrusted authority | **Rejected**; the chain stage reports before the validity check, which is isolated in group B |
| `http://127.0.0.1:18080/ok` | Plain HTTP 200 | `OK` (37 chars after parse) | **Pass** |
| `http://127.0.0.1:18080/500` | Synthetic local 500 | `remote-bad-status` HTTP 500 | **Pass**: 500 shares the non-2xx branch with 404 and is classified correctly |

**Group B: direct core connection, `CustomPemFile` trusting the test CA**

| Local endpoint | Certificate scenario | Result | Verdict |
| --- | --- | --- | --- |
| `https://127.0.0.1:18441/ok` | Test CA issued, SAN `127.0.0.1`, valid period | `OK`, HTTP 200, 42 bytes | **Pass**: chain trusted and SAN matches; handshake succeeds |
| `https://127.0.0.1:18442/ok` | Self-signed, not the test CA | `TlsError`: chain terminates in an untrusted root | **Rejected**: the self-signed root is not the trusted test CA |
| `https://127.0.0.1:18443/ok` | SAN `localhost` only, connected via `127.0.0.1` | `TlsError`: certificate CN name does not match the passed value | **Rejected**: hostname verification works once the chain is trusted |
| `https://127.0.0.1:18444/ok` | Past validity | `TlsError`: certificate not within its validity period | **Rejected**: validity check works once the chain is trusted |

> Group B errors are the raw `TlsError` raised by core; the package `fetch_json` wraps connection/TLS failures as `remote-unreachable` (see group A). `fetch_json` exposes no trusted-root or custom-CA entry; group B is probe-side evidence against core directly and does not mean the package API supports a custom root.

#### Capability boundary checklist

| Capability | Status | Basis |
| --- | --- | --- |
| Valid-cert TLS handshake | Pass (native) | Row 1 above; wasm shares `core/async/tls`; js delegates to host fetch |
| Invalid-cert rejection (self-signed/expired/hostname mismatch) | Rejection verified on native (Schannel); wasm/js have not run the local controlled endpoints | Groups A/B above: untrusted chain, hostname mismatch, and expiry all fail the handshake; native/wasm default to `SystemRoot`, `NoVerification` is never passed, hostname check is on; on js the `trust` argument is ignored and cert policy is decided by the host runtime, not configurable from this package; `fetch_json` exposes no custom-root entry |
| Redirect following | Pass (minimal implementation, 3-hop cap + cycle detection) | Follows `Location` on `301/302/303/307/308`; relative references resolve against the current URL; only http/https allowed. Over 3 hops or a revisited URL maps to `remote-too-many-redirects`; a non-http scheme maps to `remote-unsupported-scheme`. The whole chain shares one deadline, and every hop stays under the chunked `max_bytes` cap. Local cases cover a single 302, a two-hop 302→301, the hop limit, a cycle, and an `ftp://` target; the public `http://api.github.com` endpoint was followed 1 hop to 200 |
| 404 classification | Pass | Row 2 above |
| 500 classification | Pass (synthetic local endpoint) | Last row of group A: `http://127.0.0.1:18080/500` reports `remote-bad-status` HTTP 500; same non-2xx branch as 404 |
| Oversized-response classification | Passes (local case plus one hit on the public large response) | Local small-cap case covers a small body, a body exactly at the limit, and an aborted over-limit body; the public 10.32 MiB resource hit `remote-oversized` once, while other runs were cut short by transport volatility |
| Memory bound for large responses | **Bounded (streaming, check-as-you-read)** | `get_stream` returns a live connection; the body is read incrementally per chunk, the running count is checked after each chunk, and on exceeding the limit the connection is `close()`d without reading the remainder. The accepted part stays within `max_bytes` plus one in-flight chunk. A coarse WorkingSet sample peaks around 11.2–11.8 MiB (15 ms polling, includes the process baseline; the body-resident share was not isolated) |
| Auth headers (Bearer/Cookie) | Not implemented, untested | `fetch_json` exposes no request-header entry |
| Proxy | Not wired | The core client accepts a `proxy` argument, but `fetch_json` does not forward it; proxy is unsupported on the js backend anyway |
| Timeout | Passes (including public network) | Row 5 above first run triggered `remote-timeout` |

The CLI does not expose a remote-prefetch switch in this round and keeps the existing local behavior by default. YAML specs are still not processed.
- **CLI help snapshot**: parses captured `--help` text. A command topic ID is `cmd-<command>`; a flag topic ID is `<command>-<flag>`. Command and flag names are lowercased, `_` becomes `-`; `<placeholder>` words, all-caps placeholders, and `...` are ignored; `--flag|--alt` expands to one flag per alternative. An empty command name, duplicate command, duplicate flag on the same command, invalid flag name, unrecognized bare token, and a snapshot with no command all fail closed.
- The library API accepts a `TopicSpec` array directly, so other structured inventories can plug in without becoming Markdown.

### Comparison and governance

- Pairwise comparison: missing, duplicate, and orphaned topic diagnostics.
- Multi-document collections: one required inventory against many targets (implementations, languages, releases, manuals), with aggregate `covered_in_all` and `covered_in_any` coverage and per-document issue groups.
- Baseline suppression: manually accepted differences can be suppressed while the full unsuppressed report stays auditable; entries that no longer match any issue are stale suppressions and rejected with exit code 2.
- Version lifecycle: classify issues between two audit runs as new, resolved, or still open, with a coverage trend; resolved-only improvements do not fail the gate.
- Multi-baseline side-by-side trend: across several historical audit runs, record each topic's first appearance, last appearance, covered release count, and per-release presence curve; entries are deterministically sorted by topic ID, with text, JSON, and SARIF 2.1.0 output. Trend SARIF carries missing, duplicate, and orphan findings, sorted by topic ID ascending then release index ascending.
- Report formats: text, JSON, and SARIF 2.1.0. Every collection output is deterministically sorted by category, topic ID, and owning group.

## Install

Build from source:

```sh
git clone https://github.com/Duckweed-yhb/moon-facet
cd moon-facet
moon test
```

Add it as a MoonBit dependency:

```sh
moon add Duckweed/moon-facet@0.3.2
```

**Version note (verified with `moon view` at release time, 2026-12-09)**: the registry holds `0.3.0` (2026-12-07), `0.3.1` and `0.3.2` (both 2026-12-09, Latest `0.3.2`). `0.3.2` adds the `fetch_json_public` public-literal-address policy and the RFC 6901 empty-member-segment fix on top of `0.3.1`, which already shipped the OpenAPI 3.x / AsyncAPI 2.x adapters, local `$ref` resolution with array indices, the CLI help snapshot, the multi-baseline side-by-side trend, and the `remote/` prefetch layer. The `main` HEAD at the release point matches that version. "Implemented" in this README still means landed in source with test coverage; new work lands under `Unreleased` first and reaches the registry with the next release.

## CLI

```sh
# Two Markdown manuals
moon run cmd/moon-facet --target native -- markdown source.md target.md
moon run cmd/moon-facet --target native -- markdown source.md target.md --json
moon run cmd/moon-facet --target native -- markdown source.md target.md --sarif
moon run cmd/moon-facet --target native -- markdown source.md target.md --baseline accepted.txt

# Two inventories (.tsv uses the TSV parser; .json detects capability lists or OpenAPI/AsyncAPI specs by shape)
moon run cmd/moon-facet --target native -- inventory required.tsv actual.tsv
moon run cmd/moon-facet --target native -- inventory required.json delivered.json --json
moon run cmd/moon-facet --target native -- inventory required.openapi.json delivered.openapi.json --json

# One required inventory against many targets
moon run cmd/moon-facet --target native -- collection required.tsv zh.tsv en.tsv --sarif

# Lifecycle diff between two releases
moon run cmd/moon-facet --target native -- diff required.tsv prev.tsv curr.tsv --json

# Side-by-side coverage trend across several releases
moon run cmd/moon-facet --target native -- trend required.tsv v1.tsv v2.tsv v3.tsv --json
moon run cmd/moon-facet --target native -- trend required.tsv v1.tsv v2.tsv --sarif

# Two CLI help snapshots (command and flag capability inventories)
moon run cmd/moon-facet --target native -- help-snapshot required.txt actual.txt --json
```

The legacy two-file form infers Markdown/inventory from the file extension; `--inventory` forces inventory parsing.

The built CLI uses stable exit codes:

- `0`: clean coverage, or a lifecycle diff with resolved improvements only;
- `1`: audit findings, or new/still-open lifecycle issues;
- `2`: argument, file-read, inventory format, annotation errors, or a stale baseline.

`scripts/check_cli.py` verifies the three exit codes, JSON fields, SARIF rules, and deterministic order in a real subprocess.

## CI integration

- SARIF 2.1.0 feeds code-scanning dashboards; each result carries ruleId, topicId, artifact location, and issue category.
- JSON reports include source/target documents, required and covered counts, and every issue with its owning document.
- Collection and lifecycle outputs track cross-version coverage trends in release pipelines.
- Invalid input fails closed: a malformed inventory never reports a clean run.

## Real corpus validation

For large public repositories that pair `README.md` with `README_EN.md`, audit directory-level bilingual coverage:

```sh
python scripts/check_bilingual_corpus.py path/to/corpus --require-pairs 100 --json
python scripts/check_bilingual_corpus_test.py
```

This adapter discovers file pairs only; it does not claim paired files are semantically equivalent. The fixed commit, licensing boundary, reproducible statistics, and known limitations for `doocs/leetcode` are recorded in [`参赛资料/公开语料评估-doocs-leetcode.md`](./参赛资料/公开语料评估-doocs-leetcode.md).

The OpenAPI adapter has been run against the public OAI `petstore.json` example (fixed commit, CC BY 4.0 / MIT declared in the document): self-comparison and a trimmed-missing replay, with mapped topic IDs and limits, are recorded in [`参赛资料/公开语料评估-openapi-petstore.md`](./参赛资料/公开语料评估-openapi-petstore.md). Corpus content is not copied into this repository.

Cross-version trend has been run through the `trend` flow against two date-archived specs from `github/rest-api-description` (2022-11-28 and 2026-03-10, fixed commit, MIT): the 1288 operations compare cleanly in both directions and the two-release trend is clean with zero operation-surface drift. Local `$ref` resolution was walked over the whole tree of both specs successfully (10943 / 10939 references, no cycle, no missing target). The fixed commit, reproduction commands, statistics, resolution timing, and backend limits are recorded in [`参赛资料/公开语料评估-github-rest-versions.md`](./参赛资料/公开语料评估-github-rest-versions.md).

```sh
# Required inventory: the 2022 archive; releases: both archives (corpus stays in a temp dir)
moon run cmd/moon-facet --target native -- trend v2022.json v2022.json v2026.json --json
```

## Release status

- **Source available**: the GitHub repository `https://github.com/Duckweed-yhb/moon-facet` contains the full implementation and tests.
- **Mooncakes published**: `0.3.2` was published on 2026-12-09; the registry holds three versions, `0.3.0` (2026-12-07), `0.3.1` and `0.3.2` (both 2026-12-09, Latest `0.3.2`). `0.3.2` maps to CHANGELOG `[0.3.2]` and adds the `fetch_json_public` public-literal-address policy and the RFC 6901 empty-member-segment fix on top of `0.3.1`'s OpenAPI/AsyncAPI adapters, local `$ref`, CLI help snapshot, multi-baseline trend and `remote/` prefetch layer; install with `moon add Duckweed/moon-facet@0.3.2`.

## Verification

```sh
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all
```

Native runs 96 tests; js 78, wasm 87, wasm-gc 72 (rechecked locally across all four targets on 2026-12-09, all passing). The four backends share the same pure computation audit core; Native additionally verifies the file CLI and subprocess acceptance. The `remote/` package compiles only to native / wasm / js, and its local HTTP server fetch cases run on native / wasm.

CI (`.github/workflows/ci.yml`) actually covers: the `target-matrix` job runs `moon fmt --check`, `moon check --target <target> --deny-warn`, `moon build --target <target>`, and `moon test --target <target>` on each of native / js / wasm / wasm-gc; the `demo` job runs `moon run examples/demo --target native` and then the three Python acceptance scripts `check_cli.py`, `check_bilingual_corpus_test.py`, and `check_release.py`. CI does not reach the public internet: `remote/` fetch cases hit an in-process local server only, and the `examples/remote-probe` probe (public and local controlled-certificate endpoints) is not run by CI; 14 MB file reads on js / wasm-gc remain uncovered (see "Current boundaries").

## Package layout

| Package | Responsibility |
|---|---|
| `audit/` | Stable topic identity, pairwise/collection comparison, baseline, lifecycle diff, report rendering, and the synchronous `$ref` resolution core |
| `remote/` | Optional `http(s)` `$ref` prefetch: timeout, byte cap, failure degradation, per-audit URL cache, and a combined loader for the resolver (native / wasm / js) |
| `cases/` | Reproducible bilingual manual migration omission replay |
| `parse/` | Markdown ATX heading and section body-length parsing |
| `model/` | Shared node pool, hierarchy graph, and cross-view alignment model |
| `metric/` | Body length, share, child count, and depth |
| `render/` | ASCII hierarchy tree |
| `examples/demo` | Single-document structure analysis and two-manual coverage demo |

## Use cases

1. User and administrator manuals must jointly cover security, backup, and migration topics;
2. Multilingual manuals stay topic-aligned after translation, renames, or moves;
3. API/product capability lists stay covered across implementations, languages, or releases;
4. New documentation covers previous release migration notes, tracking new and resolved gaps across versions.

## Current boundaries

- Built-in parsers cover Markdown ATX annotations, the TSV manifest, the JSON capability list, OpenAPI 3.x / AsyncAPI 2.x, and the CLI help snapshot; local in-document and relative-path `$ref` references are resolved, and cycles or missing targets fail closed with stable error codes. The `remote/` package supports `http(s)` prefetching validated against an in-process local HTTP server; the public probe measured a valid-cert handshake and 404/500 classification on native, and untrusted-chain, hostname-mismatch, and expired certificates are all rejected on native (wasm/js have not run the same local controlled endpoints); redirects are followed minimally (3-hop cap, cycle detection, one shared deadline and chunked cap across the chain), auth headers and proxy are not wired, the body is streamed and checked chunk-by-chunk against `max_bytes` with the connection aborted on overflow, `fetch_json` exposes no custom-root entry, and the CLI has no remote-prefetch switch yet. A cross-version trend has been measured on the GitHub REST archived specs (zero operation-surface drift); schema/parameter-level differences still cover only the operation surface the adapter reads, response and parameter internals do not enter coverage decisions, and YAML specs are not processed (see the corpus evaluation document);
- **js backend file IO**: the read FFI in `moonbitlang/core/async/fs` is conditionally compiled to native and wasm only; on the js target the compiler reports `Value read_text not found in package fs`, so 14 MB specs cannot be read from the host. js runs the same pure computation core only in the in-memory test suite: small samples are comparable, large files are not (this is not a memory limit or unacceptable runtime);
- The tool does not judge prose correctness or sufficiency, and does not verify translation quality;
- No large-model or fuzzy semantic matching is used;
- Corpus-level directory pairing is handled by a separate thin Python adapter;
- Public corpora are not vendored into the repository; reproductions must pin the upstream commit and record the license;
- The tool does not claim to verify semantic correctness of prose.

Unlike an outline generator, `moon-facet` produces stable cross-inventory coverage relations, gaps, and version-trend reports that can enter CI.

## License

MIT.
