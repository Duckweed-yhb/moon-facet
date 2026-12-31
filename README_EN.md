# moon-facet

[中文](./README.md)

A format-independent kernel for comparing capability inventories by stable identity and governing their coverage. Explicit, stable topic IDs let it compare many inventories: a heading or entry may be renamed, translated, or moved without losing correspondence, while missing, duplicate, orphaned, and stale-baseline capabilities are reported deterministically. The core comparison model is not bound to Markdown; Markdown headings are only the first input adapter. The same kernel applies to manuals, API capability lists, release checklists, and CI governance.

## The real problem

One product capability may appear in a Chinese manual, an English manual, CLI `--help`, an OpenAPI/AsyncAPI description, and a release checklist. Titles change under translation, renaming, and section moves, so text diffing creates false positives; single-document quality tools cannot answer whether every required capability is covered by every target. moon-facet maps each source into one stable capability identity space, then reports missing, duplicate, orphaned, and release-trend findings deterministically for CI.

This is a developer tool for multi-source capability governance. It does not replace documentation-quality tools such as MoonDocCheck/moondockit, OpenAPI semantic compatibility tools such as moonapi_check/oas-auth-diff, or generic SARIF builders such as sarifkit. Markdown and OpenAPI are input adapters, SARIF is an output adapter, and the independent core is stable cross-source identity and coverage governance.

**Real-repository case study**: the tool has been run against three independent, real MoonBit repositories — `moon-opcua-client` 0.11.0 (39 declared / 35 covered), `moon-mqtt` 0.7.15 (19 / 18), `moon-power-flow` 0.6.11 (23 / 15) — and every gap traces back to that repository's own `Partial` / pending / future-milestone markers. Steps, commands and raw output: [`docs/CASE_STUDY_THREE_REPOS.md`](./docs/CASE_STUDY_THREE_REPOS.md) (snapshot dated 2026-12-30, a historical snapshot as of 0.8.11; 0.8.12 did not refresh the three-repo numbers).

## End-to-end corpus: rewriting is not a gap, removing is

`examples/corpus/` is a self-authored corpus (original synthetic content, no third-party document copied): one 14-capability inventory written as a Chinese handbook and an English handbook, plus a 6-operation backup API written as an OpenAPI document. Between the two handbooks **every heading is translated** and **chapter order and heading levels differ**; revision 0.5 also rewords two headings and deletes one real capability.

One command reproduces it (the script prints exactly the lines below; `$` lines show the command as `moon-facet`):

```sh
python scripts/check_e2e_corpus.py
```

Observed local output, quoted verbatim (with exit codes):

```text
$ moon-facet collection examples/corpus/required.topics.tsv examples/corpus/handbook-zh.md examples/corpus/handbook-en.md
collection: examples/corpus/required.topics.tsv against 2 targets: 14/14 covered in all, 14/14 in any
- examples/corpus/handbook-en.md: 14/14 covered
- examples/corpus/handbook-zh.md: 14/14 covered
  exit=0

$ moon-facet collection examples/corpus/required.topics.tsv examples/corpus/handbook-zh-v0.5.md
collection: examples/corpus/required.topics.tsv against 1 targets: 13/14 covered in all, 13/14 in any
- examples/corpus/handbook-zh-v0.5.md: 13/14 covered
    - missing topic restore-point (Restore points)
  exit=1

$ moon-facet inventory examples/corpus/required-api.topics.tsv examples/corpus/api-v0.4.yaml
examples/corpus/required-api.topics.tsv -> examples/corpus/api-v0.4.yaml: 6/6 topics covered
  exit=0

$ moon-facet inventory examples/corpus/required-api.topics.tsv examples/corpus/api-v0.5.yaml
examples/corpus/required-api.topics.tsv -> examples/corpus/api-v0.5.yaml: 5/6 topics covered
- missing topic post-backups-param-backup-id-restore (Restore from a backup)
  exit=1

$ moon-facet inventory examples/corpus/required.topics.tsv examples/corpus/handbook-zh.capabilities.json
examples/corpus/required.topics.tsv -> examples/corpus/handbook-zh.capabilities.json: 14/14 topics covered
  exit=0

$ moon-facet inventory examples/corpus/events-2026-04.yaml examples/corpus/events-2026-05.yaml
examples/corpus/events-2026-04.yaml -> examples/corpus/events-2026-05.yaml: 4/4 topics covered
  exit=0

$ moon-facet inventory examples/corpus/events-2026-04.yaml examples/corpus/events-2026-06.yaml
examples/corpus/events-2026-04.yaml -> examples/corpus/events-2026-06.yaml: 3/4 topics covered
- missing topic subscribe-orders-settled (An order was settled)
  exit=1
```

Each of the seven runs shows one thing:

1. After translation, retitling, reordering and re-nesting the result is still `14/14` with exit code `0` — **no false positives**, because identity comes from the stable marker at the end of a heading, not from text similarity.
2. Revision 0.5 deletes `restore-point`, so the run reports `13/14` and exit code `1`, naming the capability id and the document it is missing from; the section it *reworded* (`manual-restore`) does not appear in the report.
3. The canonical TSV against the YAML specification is `6/6` with exit code `0`: cross-format comparison lands on the same capability ids (YAML goes through the same normalization pipeline as JSON).
4. Revision 0.5 of the spec drops `POST /backups/{backup_id}/restore`, so the run reports `5/6`, exit code `1`, naming `post-backups-param-backup-id-restore`.
5. The same inventory written as a JSON capability list (all titles in Chinese) compares `14/14`, exit code `0`, against the TSV — changing the format is not changing the capability.
6. A third corpus switches to a **different specification family** (AsyncAPI 2.6 `channels` with `subscribe` / `publish`): the 2026-05 revision translates every summary into Chinese and reorders the channels, and the run is `4/4`, exit code `0` — the family, the order and the wording all changed, the capability surface did not.
7. The 2026-06 revision folds the settlement notice into the order channel, so the run reports `3/4`, exit code `1`, naming `subscribe-orders-settled`; the inventory summary it reworded is not reported.

**Why the existing tools cannot replace this**: `MoonDocCheck` / `moondockit` judge how well one document is written, `moonapi_check` / `oas-auth-diff` compare contract semantics inside one specification, and `sarifkit` builds SARIF output. None of them answers the question in run 1 — *is the same capability still there after a language, format or version change*. Those two handbooks share almost no text yet map one-to-one; that is exactly the region where text comparison reports everything and a single-document check sees nothing.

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

## Which specifications are supported, and how far

> The full scope statement and the three-way classification of gaps live in [`docs/COMPLIANCE.md`](./docs/COMPLIANCE.md); this section is the externally visible summary only.

"Supports a specification" has exactly one meaning here: **the tool can read a document of that specification into a capability inventory and govern coverage with it**. It does not mean validating the document against the specification, and it does not mean reading every structure the specification allows. The boundary has two layers, both fixed in this section; every other document points here instead of restating them:

1. **Readability** — which entries the parser accepts, which structures stay outside the capability surface, and which are rejected. Anything outside the surface is neither read nor reported (named below); anything rejected fails closed, never silently skipped.
2. **Coverage** — a numerator and a denominator on a pinned baseline corpus, with the kind of comparison named. Coverage figures from different corpora neither convert into each other nor stand for a "support percentage".

| Source | Baseline (pinned commit / license) | Corpus size | Numerator/denominator (comparison kind) | Where uncovered items go |
| --- | --- | --- | --- | --- |
| OpenAPI 3.0.3 (GitHub REST archives) | `github/rest-api-description` `b92256ce46b5b43d8b43e016c9a8158167a23b0a`, MIT | 1288 operations per archive; `$ref` 10943 / 10939, all resolved; 14,475,939 / 14,435,915 bytes; 25,894 required-side items once expanded at schema depth | 1288/1288 at operation level (2022-11-28 as required, 2026-03-10 as target, exit 0); **25,825/25,894 at schema depth** (69 missing, 25 orphan, exit 1) | no gaps at operation level; the 69 + 25 remaining schema-depth items are all real 2022→2026 schema changes (response/request-body fields and status codes added or removed), item classes and timing in [`docs/COMPLIANCE.md`](./docs/COMPLIANCE.md) §1.5; structures outside `paths` and its operations never enter the capability surface (see §Current boundaries) |
| OpenAPI 3.0.0 example (OAI Petstore) | `e2a7747e4483544babff9210c1ac98e8ff667fae`; declared inside the files: `petstore.json` MIT, `petstore-expanded.json` Apache 2.0 | `petstore-expanded` 26 items, `petstore` 23 items (`--spec-depth schema`); 4,140 / 7,359 bytes | self-compare 26/26 and 23/23; expanded as required against petstore as target: 12 of the 26 items covered; 2/4 at operation level | 14 missing and 11 orphan items, listed one by one in [`docs/规范覆盖缺口.md`](./docs/规范覆盖缺口.md) with the cause of each (a difference between the two examples, or the adapter not expanding `allOf`) |
| AsyncAPI 2.6.0 (own event corpus) | `examples/corpus/events-2026-04/05/06.yaml` (written for this project) | 4 channel operations | 4/4 (2026-05, every title translated and channels reordered, exit 0); 3/4 (2026-06, one subscription removed, exit 1) | one item, `subscribe-orders-settled`, named by step 7 of `scripts/check_e2e_corpus.py` |
| AsciiDoc title/attribute-entry subset (own corpus) | `examples/corpus/adoc/handbook-v0.8.6.adoc` (written for this project) | 7 heading capabilities (`=` levels 1–6) + attribute entries | 7/7 (`inventory`, exit 0) | only titles and attribute entries are parsed: lists/blocks/macros stay body text, no semantics guessed; **not full AsciiDoc support** |

So the accurate statement is "**supports the readable subset of OpenAPI 3.0 / 3.1**" (measured baselines: 3.0.0, 3.0.3, 3.1.0; revisions and official addresses in [`docs/COMPLIANCE.md`](./docs/COMPLIANCE.md)): every operation under `paths` becomes a capability id, `--spec-depth schema` also reaches parameters, top-level request-body fields, responses and top-level response fields, and local same-document and relative-path `$ref` are dereferenced. Against the OAI Petstore baseline (commit `e2a7747`), the 26 capabilities of `petstore-expanded` are covered by 12 in `petstore`, that is 12/26 — the percentage is stated once, in the Chinese section of the same name, and this English section mirrors the wording without restating it. The figure measures the difference between two example specifications: it is neither a parse failure rate nor a ceiling on what the adapter can read.

Entries outside the capability surface that are neither read nor rejected: `webhooks`, `callbacks`, `links`, internals of `components` (`--spec-depth schema` only takes parameters, top-level request-body fields, responses and top-level response fields), and `allOf`/`oneOf` composition expansion — the adapter reads `paths`/`channels` only, so any other top-level key is ignored without an error. Measured 2026-12-13: a 3.1 document carrying `webhooks` and `components.schemas` self-compares to 1/1 (2/2 at schema depth) with exit code 0.

Entries that fail closed with a stable error code, never skipped silently: YAML anchors and aliases, tags, complex keys, a second document and duplicate keys; unknown keys on a path item / channel item or an operation node; invalid JSON; missing `paths`/`channels`; duplicate `operationId`; invalid path templates; a failed `$ref` resolution.

AsyncAPI follows the same template: `subscribe`/`publish` under `channels` become operation-level capabilities; 2026-04 → 2026-05 keeps 4/4 after translating every title and reordering channels, and 2026-06 merges one settlement subscription away, giving 3/4 with the missing item named.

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
- **reStructuredText (`.rst`, `--format rst`)**: supports a heading subset, transition blocks, field lists and version directives (versionadded / versionchanged / deprecated). Heading subset — underline-only (`Title` followed by a line of `=` / `-` / `~` / `^` / `"`) and overline+underline (same-character decoration lines above and below the title, preferred over underline-only); `=` maps to level 1, `-` to 2, `~` to 3, `^` to 4, `"` to 5 (the same 1/2 numbering as Markdown); title and decoration lines must start at the left margin, decoration length must be at least the title character count, an empty title is not a heading, other heading adornment characters such as `*` are outside the subset, and indented literal-block heading examples are ignored. Transition blocks follow docutils: a left-margin line of 4 or more repeated printable ASCII punctuation characters, with blank lines before and after, not at the beginning or end of a section/document and not adjacent to another transition; a valid transition is structure rather than body text (not counted in section body length and not a heading), and a punctuation line that fails these conditions falls back to ordinary body text. Field lists follow docutils §2.5.5: top-level `:field name: value` markers with spaces allowed in names (with `\` escaping), empty bodies allowed, continuation lines indented relative to the marker, and another indented paragraph after a blank line stays in the same field body; a field list starts at the document start or after a blank line (a marker immediately after a paragraph line does not open a new list, and an unindented line is not attributed to the field body), provided by `parse_rst_field_lists` without changing heading/stable-ID extraction. Version directives follow reStructuredText directive syntax: `.. name:: version [brief]` plus an optional indented content block (paragraphs preserved, never parsed as body headings), attached to the next heading (blank lines allowed in between); directives with no owning heading are returned in `parse_rst_version_directives`'s unassigned records instead of being dropped. Version metadata travels as optional `since` / `changed` / `deprecated` fields on capability rows: TSV manifests accept optional columns 3–5 and JSON capability lists accept the same optional string fields; `inventory` text/JSON output appends `+ version ... since=...` lines or a `"topics":[{... "since":...}]` array only when annotations exist, so old annotation-free output shapes stay unchanged. Other directives, roles, option lists and body structures are not interpreted. Stable IDs reuse exactly the same `{#topic-id}` annotation normalization as Markdown (`split_topic_annotation` and the ID charset in `audit/`); identities are never inferred from title text. `.rst` is inferred from the extension and `--format markdown|rst|adoc` overrides it explicitly (existing Markdown behaviour is unchanged). `inventory` / `collection` / `diff` / `trend` accept `.rst` targets through the same annotated-heading extraction.
- **AsciiDoc (`.adoc`, `--format adoc`)**: supports only a title and attribute-entry subset (per Asciidoctor's `Section Titles and Levels`, `Attribute Entries` and `Valid user-defined names`) — left-margin N `=` (1–6; the equals count is this project's level, `=` maps to level 1; Asciidoctor itself treats `=` as the level-0 document title and `==`–`======` as section levels 1–5, while this repository maps equals count directly onto the shared 1–6 level scale used with Markdown/RST) followed by a space and title text; no space after `=`, an empty title, indentation, or 7+ equals are not headings. Left-margin attribute entries `:name: value` or `:name:` are recognized and skipped (never headings, never body text); names are at least one character, start with a letter/digit/underscore and contain only letters/digits/underscores/hyphens, with no spaces or dots; a value is offset from the closing colon by at least one space or left empty; other AsciiDoc structures (lists, blocks, macros) stay ordinary body text with no semantics guessed. Stable IDs reuse the same `{#topic-id}` annotation normalization as Markdown; `.adoc` is inferred from the extension and `--format markdown|rst|adoc` overrides it. **Not full AsciiDoc support.**
- **TSV manifest**: one `id<TAB>title` per line, easy to generate from any language; optional columns 3–5 are `since` / `changed` / `deprecated` (empty cells mean absent); blank lines and `#` comments are ignored, and empty fields, invalid IDs, fewer than 2 columns or more than 5 columns fail closed.
- **JSON capability list**: parses `{"capabilities":[{"id":"...","title":"..."}]}` with optional string fields `since` / `changed` / `deprecated` (filled only when annotations exist); invalid JSON, missing fields, wrong types, and invalid IDs fail closed.
- **The readable subset of OpenAPI 3.0/3.1 and AsyncAPI 2.x** (what it reads and how much it covers: see §Which specifications are supported, and how far): extracts each operation from `paths` or `channels` and maps it to a stable topic ID (verb plus normalized path; a parameter segment `{user_id}` becomes `param-user-id`, lowercased and hyphen-joined). The title is `summary`, then `operationId`, then `verb path`. Before extraction, path items and operation nodes are dereferenced locally: internal `#/components/...`, `#/paths/...`, `#/definitions/...` pointers and relative cross-file references (`./common.json#/...`, `../common/schemas.json#/...`, read through a caller-supplied loader) are supported; an `http(s)://` absolute reference is not joined as a relative path, and the whole URL is handed to the injected loader (the `remote/` package supplies prefetched documents with failure degradation). **Structural keys** a path item / channel item may carry (`description`, `summary`, path-level `parameters`, `servers`, `bindings`, `deprecated`) are skipped instead of being read as an unknown verb, so an AsyncAPI channel with a description is readable; any other unknown key, invalid JSON, missing `paths`/`channels`, duplicate `operationId`, invalid path templates, non-object nodes and a failed `$ref` resolution all fail closed; no third-party spec parser is pulled in.

- **Parameter- and field-level view (`--spec-depth schema`)**: on top of the operations it emits one capability per parameter (`<op>.param.<name>`), per top-level request-body field (`<op>.body.<field>`), per response (`<op>.response.<status>`) and per top-level response field, **still as capability ids**. The id carries no type; the type appears in the title only, because a type change is not a capability disappearing, and type equivalence is deliberately out of scope (that would drift into an OpenAPI diff).
- **Multi-file specification directory (`--ref-dir DIR`)**: every JSON/YAML document under the directory is read once at start-up (cap 4096) and relative `$ref`s resolve by lookup; a reference pointing outside the directory still fails closed with `ref-missing`. `examples/specs/` is the checked-in fixture.

### `$ref` resolution error codes

| Code | Meaning | Trigger |
| --- | --- | --- |
| `ref-cycle` | The reference chain revisits an already visited target: a cycle | Following a `$ref` hits the same document fragment already on the resolution stack; the resolver returns an error instead of recursing forever |
| `ref-missing` | The reference target does not exist, or the loader cannot read the referenced file | A JSON Pointer segment misses an object key, an array index is out of bounds (e.g. `#/tags/9`), or the cross-file/remote loader returns a read failure; remote failures carry a `remote-unreachable` / `remote-timeout` / `remote-bad-status` / `remote-oversized` / `remote-bad-json` / `remote-unsupported-scheme` / `remote-too-many-redirects` detail tag in the message, while the stable code stays `ref-missing` |
| `ref-invalid` | Malformed reference or pointer | `$ref` is not a string, the pointer stops at a scalar, or an array segment is not a valid index (non-numeric, negative `-1`, leading zero `01`, append marker `-`) |

Array segments follow RFC 6901: a plain nonnegative integer (including `0`) selects that element, an out-of-bounds index is `ref-missing`, and a non-numeric segment, a negative index, a leading-zero index, or `-` is `ref-invalid`. Empty object keys and trailing empty member segments are preserved; a non-empty fragment that does not begin with `/` is `ref-invalid`.

For input that is not fully trusted, prefer `fetch_json_pinned` (native / wasm). On top of the literal policy it adds **resolve-once address pinning**: `@socket.Addr::resolve` runs once, the answer itself is checked against the public-address policy, and the connection is opened to that validated IP literal with no second lookup — the address that was validated is the address that is connected to, which closes the DNS-rebinding window. A rejected answer raises `PrivateAddressError` and surfaces as `remote-private-address`. For HTTPS, SNI and certificate hostname validation still use the original hostname from the URL; the pinned literal is only the transport destination.

`fetch_json_public` inspects URL **text** only. It rejects localhost, authorities containing user information, IPv4 loopback/private/link-local/CGNAT/documentation/benchmark/unspecified/multicast ranges, and IPv6 `::`/`::1` literals before the initial request and every redirect. This is a fail-fast baseline: a hostname that resolves to a private address still passes it.

The redirect policy is an explicit argument, `redirects~ : RedirectPolicy`: `Follow` (default, up to 3 hops) or `NoFollow` (any 3xx becomes `remote-bad-status` without even reading `Location`). To inject your own transport policy use `fetch_text_with_dialer(url, dialer~)`; `pinned_tunnel` is the dialer shipped with the package. `fetch_text_pinned` is the raw-body form of `fetch_json_pinned`, for Markdown / TSV documents.

**The js backend has no pinning entry point.** Core's js backend hands the whole exchange to the host runtime, which owns DNS and the socket, and `@socket` has no types on js at all. `pinned_tunnel` / `fetch_json_pinned` / `fetch_text_pinned` are therefore **not exported** on js (absent at compile time) rather than silently degraded into a literal-only check.

**Cost of pinning one address**: `Tcp::connect_to_host` normally performs Happy-Eyeballs fallback; pinning removes it. Retrying is deliberately not done here. Measured on this host, 2 of the 4 AAAA addresses of `raw.githubusercontent.com` (`2606:50c0:8001::154`, `2606:50c0:8003::154`) timed out at 6 s while all 4 A addresses connected (84–1108 ms), so resolution asks for `FavorV4` (still falling back to IPv6 when a name has no A record). If the preferred answer is itself unreachable the result is a timeout, not a connection to an unvalidated address.

### Remote `$ref` (`remote/` package)

`remote/` provides optional `http(s)` document prefetching for the resolver: it scans literal `$ref` URLs in the spec, fetches each URL at most once within one audit, and applies a timeout, a response byte cap, non-2xx, invalid JSON, and unreachable degradation. Failures return a `Result` carrying a `remote-*` detail tag instead of being silently treated as an empty document; prefetched documents are handed back to the synchronous resolution core through a combined loader. The body is accumulated chunk by chunk: after each chunk the running byte count is checked, and once the limit is exceeded the connection is closed and the remainder is never read into memory, so the resident payload stays within `max_bytes` plus one in-flight chunk. Redirects are followed minimally for `301/302/303/307/308` responses carrying a `Location`: a relative reference is resolved against the current URL, only `http`/`https` are allowed, at most 3 hops are followed, and revisiting an already visited URL (a cycle) aborts immediately. The whole chain shares one timeout budget; the deadline is not reset between hops, and every hop body still obeys the chunked `max_bytes` cap. Oversized bodies, the hop limit, and cycles map to `remote-oversized` / `remote-too-many-redirects`. Transport reuses only the toolchain-bundled `moonbitlang/core/async/http` (Apache-2.0); no third-party HTTP client is pulled in. The package compiles to native / wasm / js, not wasm-gc.

**Tested scope**: on native / wasm, an in-process minimal HTTP server hosting two small mutually linked JSON schemas is exercised for real fetching and recursive prefetch, along with 404, invalid JSON, oversized response, and unreachable degradation; js runs unit cases only. The probe lives in `examples/remote-probe` (`moon run examples/remote-probe --target native|wasm|js`; it reaches the public internet and loopback endpoints, and CI does not run it). The public-network results below are from a native local run on 2026-12-08; the controlled-certificate and address-pinning results are in the 2026-12-09 three-backend recheck further down. The local controlled TLS material is generated by Python scripts under `examples/remote-probe/local-certs/` (`cryptography` 51.0.1; no openssl CLI on this machine); private keys are not committed.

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

> Group B errors are the raw `TlsError` raised by core; the package `fetch_json` wraps connection/TLS failures as `remote-unreachable` (see group A). Group B is probe-side evidence against core directly. The package itself now exposes a custom root through `fetch_json_trusted` / `fetch_text_with_transport(trust=…)` on native / wasm; on js core marks `trust` unsupported, so that entry is absent there.

#### Three-backend recheck (2026-12-09, this Windows host)

The same local controlled endpoints were run once on each of native / wasm / js, closing the earlier "wasm/js have not run the controlled certificate endpoints" gap.

| Group | native | wasm | js |
| --- | --- | --- | --- |
| Group A, 4 controlled HTTPS endpoints (18441–18444) | 4/4 `remote-unreachable` (Schannel chain untrusted) | 4/4 `remote-unreachable` (error text `SChannel status 0x80090325`) | 4/4 `remote-unreachable` (`JsError: "TypeError: fetch failed"`) |
| Group A, plain 18080 `/ok` `/500` | 200 / `remote-bad-status` | 200 / `remote-bad-status` | 200 / `remote-bad-status` |
| Group B `CustomPemFile` positive control (18441) | `OK` 200, 42 bytes | `OK` 200, 42 bytes | **Not executable**: core marks the `trust` argument unsupported on the JS backend |
| Group B self-signed root / hostname mismatch / expired | 3/3 rejected separately with `TlsError` | 3/3 rejected separately with `TlsError` | Same as above, not executable |
| Group C, public 10.32 MiB response | This run `remote-unreachable` (socket semaphore timeout, 19455 ms) | **`remote-oversized`, 2275 ms** (hit on both reruns) | This run `remote-timeout` (30 s budget) |

The wasm error text shows this host's wasm backend also goes through Schannel rather than the OpenSSL backend earlier documents assumed; only the observed error source is recorded here, no stronger claim about the backend implementation. The js negative path was reached (all four endpoints fail closed); what is missing is the **positive control** — a test CA cannot be injected from inside the package, which is a host-runtime boundary, not a gap this package can fix.

#### Address pinning and redirect switch measurements (2026-12-09, identical on native and wasm)

| Scenario | Call | Result | Verdict |
| --- | --- | --- | --- |
| Public HTTPS positive | `fetch_json_pinned("https://jsonplaceholder.typicode.com/todos/1")` | `OK`, 66 chars after parse | **Pass**: resolve → validate → pin → TLS under the original hostname holds end to end on the real public network |
| Public redirect positive | `fetch_json_pinned("http://api.github.com")` | `OK`, 2262 chars | **Pass**: 1 hop to `https://api.github.com/`, each hop resolved and pinned separately |
| No-follow switch | Same, `redirects=NoFollow` | `remote-bad-status: … HTTP 301 (redirects disabled)` | **Pass**: explicitly refuses being pulled to a second origin |
| Name gate | `fetch_json_pinned("https://localhost:18441/ok")` | `remote-private-address: localhost` | **Rejected**: the literal/name policy fires before connecting |
| **Rebinding-shaped control** | `fetch_text_with_dialer("http://localhost:18080/ok", dialer=pinned_tunnel)` with the literal gate disabled | `remote-private-address: localhost resolved to 127.0.0.1` | **Rejected**: the same genuinely reachable local service returns 200 (37 chars) under group A's `fetch_json`; here only the post-resolution policy remains and it still refuses. This is the rebinding defence itself |
| CLI public positive | `moon-facet inventory <two raw.githubusercontent TSV URLs> --remote --json` | Stable 3/3: `required=3, covered=2`, missing `export`, exit 1 | **Pass**: identical to the local-file audit result |
| CLI default no fetching | Same without `--remote` | `remote input is disabled by default; pass --remote to fetch …`, exit 2 | **Pass**: zero network access by default |

Unit tests additionally cover: the post-resolution IPv4/IPv6 policy (including mapped addresses such as `::ffff:127.0.0.1` judged by the embedded IPv4), `pinned_tunnel` raising `PrivateAddressError` for `localhost`, the control where an ordinary dialer succeeds and the pinned dialer is refused on the same URL, re-evaluation of redirect targets, and the `NoFollow` / `Follow` branches.

#### Capability boundary checklist

| Capability | Status | Basis |
| --- | --- | --- |
| Valid-cert TLS handshake | Pass (native / wasm) | Row 1 above and group B of the three-backend recheck; js delegates to host fetch |
| Invalid-cert rejection (self-signed/expired/hostname mismatch) | Rejection verified on native and wasm; js negative path measured, positive control not executable | Three-backend recheck (2026-12-09): native and wasm groups A/B reject untrusted chain, hostname mismatch and expiry; all four js endpoints fail closed with `remote-unreachable` (`JsError: "TypeError: fetch failed"`), but core marks `trust` unsupported on the JS backend so a test CA cannot be injected for the positive control. `NoVerification` is never passed; `fetch_json` exposes no custom-root entry |
| DNS rebinding / resolve-once pinning | **Pass (native / wasm)** | `pinned_tunnel` resolves once and connects to the validated IP; in the rebinding-shaped control the same reachable local service is refused; absent on js at compile time |
| Explicit redirect policy | **Pass** | `RedirectPolicy::{Follow, NoFollow}`; under `NoFollow` a 3xx maps to `remote-bad-status` without reading `Location`; covered by one public and one local case |
| Redirect following | Pass (minimal implementation, 3-hop cap + cycle detection) | Follows `Location` on `301/302/303/307/308`; relative references resolve against the current URL; only http/https allowed. Over 3 hops or a revisited URL maps to `remote-too-many-redirects`; a non-http scheme maps to `remote-unsupported-scheme`. The whole chain shares one deadline, and every hop stays under the chunked `max_bytes` cap. Local cases cover a single 302, a two-hop 302→301, the hop limit, a cycle, and an `ftp://` target; the public `http://api.github.com` endpoint was followed 1 hop to 200 |
| 404 classification | Pass | Row 2 above |
| 500 classification | Pass (synthetic local endpoint) | Last row of group A: `http://127.0.0.1:18080/500` reports `remote-bad-status` HTTP 500; same non-2xx branch as 404 |
| Oversized-response classification | Passes (local case plus repeated hits on the public large response) | Local small-cap case covers a small body, a body exactly at the limit, and an aborted over-limit body; the public 10.32 MiB resource hit `remote-oversized` once on native (2026-12-08) and twice on wasm (2026-12-09, 2275 / 2789 ms); native and js runs this round were cut short by transport volatility |
| Memory bound for large responses | **Bounded (streaming, check-as-you-read), isolated measurement done** | The body is read incrementally per chunk and the running count is checked after each chunk; on exceeding the limit the connection is `close()`d without reading the remainder. Isolated local measurement (`python scripts/measure_memory.py`: one fresh process per case, OS `PeakWorkingSetSize`; the baseline itself moves between 8.0 and 8.6 MiB, so the absolute peaks are the stable figure): accepting 256 KiB → 8.36 MiB, 1 MiB → 11.38, 4 MiB → 23.39, 16 MiB → 71.39 MiB; with a peer still offering 16 MiB or 64 MiB under a 1 MiB cap → 8.86 MiB, the same order as the baseline. Residency is therefore set by the cap and the accepted bytes, **not** by what the peer still wants to send; the accepted body costs about 4N (growing read buffer plus decoded text), which is reported rather than hidden |
| Auth headers (Bearer/Cookie) | **Done (library on native/wasm/js; CLI on native)** | Every `fetch_*` entry takes `headers~ : Array[(String, String)]`, built with `bearer_headers` / `cookie_headers`; names must be HTTP tokens and values may not contain CR/LF, and the five headers the transport sets itself (Host / User-Agent / Accept-Encoding / Content-Length / Transfer-Encoding) are refused, all tagged `remote-bad-header`. The credential is sent **only to the origin of the first URL**; a cross-origin redirect drops it. Verified against in-process servers: a Bearer request is accepted by the server, and after a cross-origin 302 the second server sees an empty value |
| HTTP proxy entry | **Done (native / wasm)** | `fetch_json_via_proxy(url, proxy~)` and `fetch_text_with_transport(proxy=…)` use core's `Proxy::Proxy` for a `CONNECT` tunnel; the js backend has no `Proxy::Proxy`, so the entry point is missing at compile time. Measured: the same reachable document fails when the proxy port is dead (`remote-timeout`) and succeeds directly, so the proxy is used rather than ignored. **Proxy and address pinning cannot be combined**: the proxy opens the socket, so a resolve-once policy has nowhere to apply |
| Custom trusted root | **Done (native / wasm entry; TLS effect recorded as a boundary)** | `fetch_json_trusted(url, trust~)` and `fetch_text_with_transport(trust=…)` take a `@tls.TrustedRoot` (including `CustomPemFile`) and replace the root only: hostname and validity are still checked, and every hop opens through `ClientConnection`. core marks `trust` unsupported on the js backend, so the entry point is not exported there. This host exercised the path over plain http (origin/target split, request construction, redirect following); the root substitution over HTTPS is evidenced by `examples/remote-probe` with a local controlled CA, which needs the certificate material generated first |
| Timeout | Passes (including public network) | Row 5 above first run triggered `remote-timeout` |

The CLI now has a remote-input switch, **off by default with zero network access**: an `http(s)` input path is refused with exit code 2 unless `--remote` is given, and only then is it fetched through `fetch_text_pinned` (literal policy plus resolve-once pinning), carrying the headers given by `--bearer` / `--cookie`. `--no-follow` is valid only together with `--remote` and refuses redirects; `--bearer` / `--cookie` also require `--remote` and are validated while parsing arguments (an invalid header exits with code 2 right there). Format inference for remote inputs uses the URL path suffix (`.json` / `.yaml` / `.yml` / `.md` / `.tsv`); the query string and fragment do not take part. The proxy and custom-root entries are library-only and deliberately not exposed on the CLI: they need extra trust material and proxy configuration, and the repository has no acceptance test for them that CI could run.

```bash
# Default: remote input refused, no network access
moon-facet inventory https://example.com/required.json ./actual.json
# remote input is disabled by default; pass --remote to fetch …   (exit 2)

# Explicit opt-in: both public documents fetched with resolve-once pinning
moon-facet inventory \
  https://raw.githubusercontent.com/Duckweed-yhb/moon-facet/main/examples/manuals/required.topics.tsv \
  https://raw.githubusercontent.com/Duckweed-yhb/moon-facet/main/examples/manuals/delivered.topics.tsv \
  --remote --json

# Remote enabled but redirects refused
moon-facet inventory <url> <url> --remote --no-follow
```
- **CLI help snapshot**: parses captured `--help` text. A command topic ID is `cmd-<command>`; a flag topic ID is `<command>-<flag>`. Command and flag names are lowercased, `_` becomes `-`; `<placeholder>` words, all-caps placeholders, and `...` are ignored; `--flag|--alt` expands to one flag per alternative. An empty command name, duplicate command, duplicate flag on the same command, invalid flag name, unrecognized bare token, and a snapshot with no command all fail closed.
- The library API accepts a `TopicSpec` array directly, so other structured inventories can plug in without becoming Markdown.

### Comparison and governance

- Pairwise comparison: missing, duplicate, and orphaned topic diagnostics.
- Multi-document collections: one required inventory against many targets (implementations, languages, releases, manuals), with aggregate `covered_in_all` and `covered_in_any` coverage and per-document issue groups.
- Baseline suppression: manually accepted differences can be suppressed while the full unsuppressed report stays auditable; entries that no longer match any issue are stale suppressions and rejected with exit code 2.
- Version lifecycle: classify issues between two audit runs as new, resolved, or still open, with a coverage trend; resolved-only improvements do not fail the gate.
- Multi-baseline side-by-side trend: across several historical audit runs, record each topic's first appearance, last appearance, covered release count, and per-release presence curve; entries are deterministically sorted by topic ID, with text, JSON, and SARIF 2.1.0 output. Trend SARIF carries missing, duplicate, and orphan findings, sorted by topic ID ascending then release index ascending.
- Report formats: text, JSON, and SARIF 2.1.0 (`2.1.0` is the format version, not a compliance claim; see §SARIF into GitHub code scanning). Every collection output is deterministically sorted by category, topic ID, and owning group.

### Baseline lockfile

- `moon-facet lock <source> [--out FILE]` normalizes the current source inventory into a sorted, UTF-8 no-BOM `facet.lock.json` (written to the current directory by default, `--out` overrides): top-level `lockfileVersion` (1), `hashAlgorithmVersion` (`fnv1a-64-v1`, a 64-bit FNV-1a fingerprint of the source content over UTF-8 bytes, CR dropped before hashing so LF/CRLF checkouts share one fingerprint, with the algorithm version recorded explicitly), `contentHash`, and `topics`; each topic records its stable `id`, a normalized logical `source` (input file base name only, no machine path/directory/drive letter) and an optional `required` marker. The lockfile carries no timestamp, machine path or random order; the same input produces byte-identical output on every run (asserted white-box).
- `--baseline facet.lock.json` (recognized by the `.lock.json` suffix or a JSON object baseline) switches comparison to lockfile baseline mode and separates three outcomes: `missing` (in the baseline, absent from the target; exit `1`), `added` (new in the target; listed, not a failure; exit `0`) and `baseline-drift` (the same id changed its source label or required marker relative to the current source manifest; dedicated exit `3`; when both `missing` and drift occur the exit code is `3` and both are listed); output is text, JSON (`kind=facet-lock-comparison`) and SARIF 2.1.0. The legacy text baseline (accepted topic-id list) keeps its exact semantics and exit codes; lockfile baselines are supported for two-input comparisons only (`collection`/`diff` reject them with exit `2`).
- Lockfile corpus: `examples/corpus/lock/` (`required.topics.tsv`, `facet.lock.json`, clean/added/missing target handbooks, and a renamed `renamed.topics.tsv` drift scenario) plus `scripts/check_e2e_corpus.py` section 17.

### Cross-version capability evolution (baseline → diff → trend)

- Reads capability documents from two real git tags (`git show <tag>:<path>` only; no checkout, external worktree untouched) and extracts stable-ID capability inventories: the old tag is the required inventory and the new tag is the target.
- Runs the native CLI in order: per-version baseline (`inventory` self-compare, exit 0), cross-version `inventory`, lifecycle `diff`, multi-release `trend` and `--sarif` (SARIF 2.1.0). An added capability appears as an `orphan` relative to the old baseline, a removed capability as `missing`; semantic equivalence is outside this capability surface.
- Reuses the comparison, lifecycle and trend kernel in `audit/` (no second comparison implementation). The offline script `scripts/check_capability_evolution.py` parameterizes repository paths, tag pairs and document paths, with a top-level default table over three real repositories; a missing external repository path prints `SKIP` and exits 0, and generated JSON/SARIF is validated as parseable with SARIF version `2.1.0`.
- Real version-pair evidence from 2026-12-16 lives in [`docs/evidence/2026-12-16-capability-evolution/`](./docs/evidence/2026-12-16-capability-evolution/README.md): `moon-opcua-client` `v0.8.0`→`v0.9.0` (34→35, 1 added, exit 1), `moon-mqtt` `v0.7.3`→`v0.7.4` (5→6, 1 added, exit 1), `moon-power-flow` `v0.5.0`→`v0.6.0` (13→13, no capability difference for this version pair, exit 0; the evidence README shows both versions side by side).

## Install

Build from source:

```sh
git clone https://github.com/Duckweed-yhb/moon-facet
cd moon-facet
moon test
```

Add it as a MoonBit dependency:

```sh
moon add Duckweed/moon-facet@0.9.0
```

**Version note (verified 2026-12-31)**: this checkout's `moon.mod` is `0.9.0` (Mooncakes registry Latest; tag `v0.9.0` and `main` point at the same commit); historical versions can be inspected with `moon view Duckweed/moon-facet@<version>` (e.g. `moon view Duckweed/moon-facet@0.8.11`); the registry holds twenty-eight versions: `0.3.0` (2026-12-07), `0.3.1`, `0.3.2`, `0.4.0` (all 2026-12-09), `0.5.0` (2026-12-12), `0.5.1`, `0.5.2` (2026-12-14), `0.6.0`, `0.6.1`, `0.6.2`, `0.6.3` (2026-12-15), `0.6.4`, `0.7.0`, `0.8.0`, `0.8.1` (2026-12-16), `0.8.2` (2026-12-17), `0.8.3` (2026-12-17), `0.8.4` (2026-12-18), `0.8.5` (2026-12-18), `0.8.6` (2026-12-18), `0.8.7` (2026-12-18), `0.8.8` (2026-12-18, re-release carrying the 0.8.7 CR-normalization fixes) , `0.8.9` (2026-12-19) , `0.8.10` (2026-12-19), `0.8.11` (2026-12-30), `0.8.12` (2026-12-31), `0.8.13` (2026-12-31) and `0.9.0` (Latest, 2026-12-31). `0.9.0` is documentation/evidence-only: it adds external public-documentation cases (`rust-lang/mdBook` v0.5.4 31/31 + 3 orphan, `rust-lang/book` trpl-v0.3.0 111/111 clean), `scripts/check_doc_consistency.py` wired into CI `demo`, and version anchors; no functional change; `0.8.13` is documentation-only: it adds `参赛资料/README.md` to distinguish early material snapshots from public-corpus assessment notes; `0.8.12` is documentation-only: `docs/ACCEPTANCE.md` replaces the stale CI #46 references with the 0.8.11 CI #62 (run 52771313352 @ 3f2ffb7) and Code Scanning #32 (run 52771313298) and syncs to 0.8.12, with no functional change; `0.8.11` is documentation/case-only: it refreshes the three-repository latest-tag snapshot (opcua 0.11.0 39/35, mqtt 0.7.15 19/18, power-flow 0.6.11 23/15), keeps the old snapshot as history, records each change among opcua's original five Partial rows, and cross-links CONTRIBUTION / README / README_EN; no functional change; `0.8.10` is documentation-only: it adds topic-ID provenance and `CONFORMANCE.md` line mapping to the case study plus a `CONTRIBUTING.md` SARIF drift convention, with no functional change; `0.8.9` adds the real-repository case study `docs/CASE_STUDY_THREE_REPOS.md` (three-repo declaration coverage with reproduction steps) and the repository's own SARIF fixture (`capability-gaps.sarif` tracked, regenerated in CI with `git diff --exit-code`), with no functional change; `0.8.7` adds the baseline lockfile `facet.lock.json` (`lock` subcommand writes a sorted, UTF-8 no-BOM lockfile without timestamps or machine paths; `--baseline facet.lock.json` separates missing/added/baseline-drift and adds exit code 3), plus `examples/corpus/lock/` and e2e section 17; `0.8.6` adds AsciiDoc input format title/attribute-entry subset (`.adoc` / `--format adoc`: `=` levels 1–6, attribute entries skipped, other structures as body text), plus an AsciiDoc corpus and e2e section 16; `0.8.5` adds reStructuredText version directives (`versionadded` / `versionchanged` / `deprecated`: directive name + version [brief] + indented content block, attached to the next heading), optional `since` / `changed` / `deprecated` TSV/JSON inventory fields and `inventory` output fields, plus a version-directive corpus and e2e section 15; `0.8.4` adds reStructuredText field lists per docutils §2.5.5 (top-level `:field name: value`, spaces in names, empty bodies allowed, indented continuation lines and an indented second paragraph after a blank line) with a field-list corpus and e2e section 14; `0.8.3` adds reStructuredText transition blocks per docutils (left-margin, 4+ repeated printable ASCII punctuation, blank lines around, not first/last of a section or document, not adjacent; not counted as body text) with a transition corpus and e2e section 13; `0.8.2` extends the reStructuredText heading subset to `~`, `^` and `"` (levels 1–5), adds the quarterly four-dimension evidence index and corrects dates; `0.8.0` adds the reStructuredText heading subset and `--format rst` (`parse/rst.mbt`, with `audit/` reusing the same `{#topic-id}` annotation normalization; `.rst` is inferred from the extension and can be overridden explicitly), the `examples/corpus/rst/` corpus, and the external Sphinx real-corpus replay record (`docs/evidence/2026-12-16-rst-external/`, `PROVENANCE.md`). `0.7.0` adds the cross-version capability evolution (baseline → diff → trend) offline script and real tag evidence over three repositories, with no `.mbt` changes. `0.6.4` is documentation and acceptance evidence only; `0.6.3` fixes the GitHub repository-name mix-up in `scripts/check_release.py`, turns the CI release check into a lightweight tag + registry step, and adds `docs/ACCEPTANCE.md` plus release self-check evidence; `0.6.2` adds the release three-point self-check script, a Windows CI job and documentation only; `0.6.1` is a documentation-only correction. `0.6.0` changes parsing behaviour (minor version): path-segment characters outside `[a-z0-9._-]` are reversibly percent-encoded and AsyncAPI channel names accept in-segment `{param}`, so the Discord and OpenAI OpenAPI 3.1 documents and the `asyncapi/spec` streetlights example are now readable (3,060 / 8,059 / 4 operations), with evidence in `docs/evidence/2026-12-14-*/`; per-version details are in `CHANGELOG.md`. "Implemented" in this README means landed in source with test coverage; "released" means the latest version on the registry (currently `0.9.0`).

## CLI

```sh
# Two Markdown manuals
moon run cmd/moon-facet --target native -- markdown source.md target.md
moon run cmd/moon-facet --target native -- markdown source.md target.md --json
moon run cmd/moon-facet --target native -- markdown source.md target.md --sarif
moon run cmd/moon-facet --target native -- markdown source.md target.md --baseline accepted.txt

# Two reStructuredText manuals (.rst is inferred; --format markdown|rst|adoc overrides it)
moon run cmd/moon-facet --target native -- markdown handbook.rst target.rst --format rst
moon run cmd/moon-facet --target native -- inventory required.topics.tsv handbook.rst

# Two AsciiDoc manuals (.adoc is inferred; --format adoc overrides it)
moon run cmd/moon-facet --target native -- markdown handbook.adoc target.adoc --format adoc
moon run cmd/moon-facet --target native -- inventory required.topics.tsv handbook.adoc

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

# Baseline lockfile: deterministic facet.lock.json and missing / added / baseline-drift comparison
moon run cmd/moon-facet --target native -- lock examples/corpus/lock/required.topics.tsv --out examples/corpus/lock/facet.lock.json
moon run cmd/moon-facet --target native -- inventory examples/corpus/lock/required.topics.tsv examples/corpus/lock/handbook-v0.8.7.md --baseline examples/corpus/lock/facet.lock.json

# cross-file specification: relative $ref files from one directory, plus field-level capabilities
moon run cmd/moon-facet --target native -- inventory \
  examples/specs/fleet-api.json examples/specs/fleet-api-v0.5.json \
  --ref-dir examples/specs --spec-depth schema

# cross-version capability evolution: baseline / diff / trend / SARIF from two real tag snapshots
python scripts/check_capability_evolution.py --out docs/evidence/2026-12-16-capability-evolution
```

The legacy two-file form infers Markdown/inventory from the file extension; `--inventory` forces inventory parsing.

The built CLI uses stable exit codes:

- `0`: clean coverage, a lifecycle diff with resolved improvements only, or a lockfile baseline with `added` entries only (listed, not a failure);
- `1`: audit findings, new/still-open lifecycle issues, or `missing` entries under a lockfile baseline;
- `2`: argument, file-read, inventory format, annotation errors, a stale text baseline, a malformed lockfile, or a lockfile baseline used with an unsupported mode;
- `3`: `baseline-drift` under a lockfile baseline (only on the `--baseline facet.lock.json` path; takes precedence over `missing`; the legacy text baseline never returns it).

`scripts/check_cli.py` verifies all four exit codes, JSON fields, SARIF rules, and deterministic order in a real subprocess.

## CI integration

- SARIF 2.1.0 feeds code-scanning dashboards; each result carries ruleId, topicId, artifact location, and issue category.
- JSON reports include source/target documents, required and covered counts, and every issue with its owning document.
- Collection and lifecycle outputs track cross-version coverage trends in release pipelines.
- Invalid input fails closed: a malformed inventory never reports a clean run.

### SARIF into GitHub code scanning

`.github/workflows/code-scanning.yml` is a job you can copy as-is: build the native CLI → produce a report with `collection ... --sarif` → upload it with `github/codeql-action/upload-sarif@v3` → keep it as a build artifact. The CLI exits `1` when it finds gaps, which is **expected** (the report is the product); the workflow uses `set +e` and `test -s` to check the report is non-empty before uploading.

SARIF has exactly one role here: **it is the output format for this library's findings, uploadable to GitHub Code Scanning as a problem-locating tool; it does not assert conformance to any specification or standard** — this library performs no conformance checks, and every result is a capability-id-level missing / duplicate / orphan finding.

Reproduce it locally with the same command and validate the contract code scanning needs (`$schema`, `version`, `tool.driver.name`, every referenced rule declared, every result carrying `ruleId` / `level` / `message.text` / `artifactLocation.uri`):

```sh
moon run cmd/moon-facet --target native -- collection \
  examples/corpus/required.topics.tsv examples/corpus/handbook-zh-v0.5.md --sarif

python scripts/check_sarif_report.py     # measured here: exit 0, 1 result missing:restore-point, 779 chars; also writes and verifies the committed capability-gaps.sarif, with CI asserting git diff --exit-code (drift fails)
```

After the upload the gaps appear as code-scanning alerts whose `properties.topic_id` is the capability id — the alert list and the README use the same identity.

On the 2026-12-13 push this repository ran both jobs: `capability-sarif` (run `49110813037`) succeeded in 27 s and `upload-sarif` accepted the report; the CI run for the same commit (run `49110813018`) finished green across all five jobs, `demo` in 27 s — that is the job that failed on `dc9019a`.

## Real corpus validation

**Evidence level (the six corpora do not reach the same depth, and cannot stand in for each other)**: GitHub REST (14 MB) is 1288/1288 in both directions at operation level; at schema depth it is `25825/25894` (69 missing, 25 orphan, exit 1, a single 1,458.44 s run at a 156.8 MiB peak), and those 69 + 25 items are all real 2022→2026 schema changes. Schema depth was also measured on three more corpora: Petstore covers 12 of 26 items; Discord `specs/openapi.json` self-compares to 3,060/3,060 (13.97 s, 21.9 MiB); OpenAI `openapi.json` self-compares to 8,059/8,059 (110.53 s, 63.1 MiB). Two third-party AsyncAPI 2.6 documents (`asyncapi/spec` v2.6.0) yield 4 and 2 operations. Commands, exit codes and logs are under `docs/evidence/2026-12-14-*/`.

For large public repositories that pair `README.md` with `README_EN.md`, audit directory-level bilingual coverage:

```sh
python scripts/check_bilingual_corpus.py path/to/corpus --require-pairs 100 --json
python scripts/check_bilingual_corpus_test.py
```

This adapter discovers file pairs only; it does not claim paired files are semantically equivalent. The fixed commit, licensing boundary, reproducible statistics, and known limitations for `doocs/leetcode` are recorded in [`参赛资料/公开语料评估-doocs-leetcode.md`](./参赛资料/公开语料评估-doocs-leetcode.md).

The OpenAPI adapter has been run against the public OAI `petstore.json` example (fixed commit, CC BY 4.0 / MIT declared in the document): self-comparison and a trimmed-missing replay, with mapped topic IDs and limits, are recorded in [`参赛资料/公开语料评估-openapi-petstore.md`](./参赛资料/公开语料评估-openapi-petstore.md). Corpus content is not copied into this repository.

**External cases**: on the fixed commits of two unrelated public open-source documentation repositories — `rust-lang/mdBook` (v0.5.4, MPL-2.0) and `rust-lang/book` (trpl-v0.3.0, MIT OR Apache-2.0) — the `SUMMARY.md` declared page list was compared with the actual documents: 31/31 covered + 3 orphan (exit 1) and 111/111 clean (exit 0). Fixed commits, licenses, reproduction command and limits are in [`docs/EXTERNAL_CASES.md`](./docs/EXTERNAL_CASES.md).

> Note: in `参赛资料/`, `moon-facet-项目申报书.md` and `项目定位与实施边界.md` are early-stage snapshots (the proposal is not updated per user policy; current facts follow README, `docs/ACCEPTANCE.md` and `CHANGELOG.md`), while the three `公开语料评估-*.md` notes are maintained assessment records. See [`参赛资料/README.md`](./参赛资料/README.md).

### Parameter-level coverage on a real specification (OAI Petstore, `--spec-depth schema`)

Same fixed commit `e2a7747e4483544babff9210c1ac98e8ff667fae`, files `examples/v3.0/petstore.json` (4,140 bytes) and `examples/v3.0/petstore-expanded.json` (7,359 bytes), downloaded to `_build/spec-corpus/petstore/` only:

| comparison | result |
| --- | --- |
| `petstore-expanded` self-compare (schema depth) | 26/26 capabilities, exit code 0 |
| `petstore` self-compare (schema depth) | 23/23 capabilities, exit code 0 |
| required `petstore-expanded` vs `petstore` (schema depth) | 12/26, exit code 1; 14 missing, 11 orphan (ratio and definition in §Which specifications are supported, and how far; item-by-item gaps in [`docs/规范覆盖缺口.md`](./docs/规范覆盖缺口.md)) |
| the same pair at operation depth | 2/4 = 50%, exit code 1; 2 missing operations, 1 orphan |

What is missing is concrete rather than "schema differs": `get-pets-param-id.param.id` (path parameter), `get-pets.param.tags` (query parameter), `get-pets-param-id.response.default.code` (response field). A path parameter renamed from `{petId}` to `{id}` shows up as two missing/orphan operations at operation depth, and as parameters plus response fields at schema depth.

```sh
# after downloading both files to _build/spec-corpus/petstore/ (fixed commit above):
moon run cmd/moon-facet --target native -- inventory \
  _build/spec-corpus/petstore/petstore-expanded.json \
  _build/spec-corpus/petstore/petstore.json --spec-depth schema
moon run cmd/moon-facet --target native -- inventory \
  _build/spec-corpus/petstore/petstore-expanded.json \
  _build/spec-corpus/petstore/petstore.json
```

Cross-version trend has been run through the `trend` flow against two date-archived specs from `github/rest-api-description` (2022-11-28 and 2026-03-10, fixed commit `b92256ce46b5b43d8b43e016c9a8158167a23b0a`, MIT): the 1288 operations compare cleanly in both directions and the two-release trend is clean with zero operation-surface drift.

On 2026-12-13 `python scripts/measure_spec_perf.py` re-measured both archives (this host: Windows 11 `10.0.22631`, Intel64 Family 6 Model 186 Stepping 2, 16 logical cores, RAM 31.7 GiB; 5 samples per case, running the built artifacts directly rather than through `moon run`):

| backend | input | bytes | topics | refs | 5 samples (ms) | median ms | peak MiB |
| --- | --- | --- | --- | --- | --- | --- | --- |
| native | 2022-11-28 archive | 14,475,858 | 1288 | 10943 | 1334 / 1319 / 1341 / 1361 / 1313 | 1334 | 107.1 |
| wasm | 2022-11-28 archive | 14,475,858 | 1288 | 10943 | 976 / 995 / 970 / 970 / 972 | 972 | 15.7* |
| native | 2026-03-10 archive | 14,435,834 | 1288 | 10939 | 1375 / 1433 / 1336 / 1333 / 1331 | 1336 | 106.9 |
| wasm | 2026-03-10 archive | 14,435,834 | 1288 | 10939 | 981 / 982 / 994 / 991 / 1006 | 991 | 15.7* |
| native | synthetic 14,400,000 chars | 14,406,342 | 2555 | 2555 | 2263 / 2499 / 2304 / 2235 / 2257 | 2263 | 68.6 |
| wasm | synthetic 14,400,000 chars | 14,406,342 | 2555 | 2555 | 1409 / 1517 / 1474 / 1391 / 1494 | 1474 | 15.8* |
| wasm-gc | synthetic 14,400,000 chars | 14,406,342 | 2555 | 2555 | 486 / 479 / 481 / 491 / 496 | 486 | 16.3* |

> **The "synthetic" rows above are not a real archive**: those inputs are generated in memory by `examples/spec-probe --synthetic` (14,406,342 characters) and never touch host IO. The real 14 MB archive is still unreadable on the wasm-gc target because core has no host file IO there; that limit belongs to the upstream runtime, not to this library. Synthetic and real corpora differ only in the IO read path — parsing and generation are the same code — so these numbers measure parsing performance, not file-reading capability.

\* wasm / wasm-gc peaks are the `moonrun` process (program plus runtime), not the wasm program alone; native peaks are the program itself. `bytes` is the length of the string after reading (the files on disk are 14,475,939 / 14,435,915 because of the BOM and line endings).

```sh
# corpus downloaded to _build/spec-corpus/ (not committed); adjust the path
moon run examples/spec-probe --target native -- _build/spec-corpus/api.github.com.2022-11-28.json
moon run examples/spec-probe --target wasm   -- _build/spec-corpus/api.github.com.2022-11-28.json

# timing and peak memory in one go (Windows; 5 samples per case, prints the machine)
python scripts/measure_spec_perf.py
```

**wasm-gc is now measurable, but only with a synthetic document**: `moonbitlang/core/async/fs` and `async/stdio` gate their whole implementation and imports to native / wasm (`fs/moon.pkg` lists `file.mbt`, `dir.mbt`, `utils.mbt`, ... as `[ "native", "wasm" ]`), so `read_text` does not exist on wasm-gc and the real archive cannot enter its linear memory. The probe therefore offers an in-memory mode, `--synthetic <chars>`, which runs the same parse → `$ref` walk → adapter pipeline on a document of the same size without touching host IO. The last row above is that mode: it is what is measurable, not the real file presented as if it had been re-measured.

```sh
# Required inventory: the 2022 archive; releases: both archives (corpus stays in a temp dir)
moon run cmd/moon-facet --target native -- trend v2022.json v2022.json v2026.json --json
```

## Release status

- **Source available**: the GitHub repository `https://github.com/Duckweed-yhb/moon-facet` contains the full implementation and tests.
- **Mooncakes published**: the registry holds twenty-eight versions: `0.3.0` (2026-12-07), `0.3.1`, `0.3.2`, `0.4.0` (all 2026-12-09), `0.5.0` (2026-12-12), `0.5.1`, `0.5.2` (2026-12-14), `0.6.0`, `0.6.1`, `0.6.2`, `0.6.3` (2026-12-15), `0.6.4`, `0.7.0`, `0.8.0`, `0.8.1` (2026-12-16), `0.8.2` (2026-12-17), `0.8.3` (2026-12-17), `0.8.4` (2026-12-18), `0.8.5` (2026-12-18) , `0.8.6` (2026-12-18), `0.8.7` (2026-12-18), `0.8.8` (2026-12-18), `0.8.9` (2026-12-19), `0.8.10` (2026-12-19), `0.8.11` (2026-12-30), `0.8.12` (2026-12-31), `0.8.13` (2026-12-31) and `0.9.0` (Latest, 2026-12-31). GitHub Releases are built for `v0.6.0` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.0), `v0.6.1` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.1), `v0.6.2` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.2), `v0.6.3` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.3), `v0.6.4` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.4) and `v0.7.0` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.7.0); `v0.8.1` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.1), `v0.8.2` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.2), `v0.8.3` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.3), `v0.8.4` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.4), `v0.8.5` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.5) , `v0.8.6` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.6), `v0.8.7` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.7), `v0.8.8` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.8), `v0.8.9` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.9) , `v0.8.10` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.10), `v0.8.11` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.11), `v0.8.12` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.12), `v0.8.13` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.13), and `v0.9.0` (https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.9.0). The GitHub Release for `v0.8.0` is **not created** (0.8.0's `windows-cli` was red on a Windows legacy code page, fixed by 0.8.1, so that release is deliberately not back-filled). Install with `moon add Duckweed/moon-facet@0.9.0`.

- **Released vs `main`**: the registry Latest is `0.9.0` (tag `v0.9.0` on the same commit as `main`; GitHub Release `v0.9.0` created). `0.9.0` is documentation/evidence-only: it adds `scripts/check_external_case.py` and `docs/EXTERNAL_CASES.md` (`rust-lang/mdBook` v0.5.4 31/31 + 3 orphan; `rust-lang/book` trpl-v0.3.0 111/111 clean; fixed-commit archives downloaded to a temp dir only), `scripts/check_doc_consistency.py` wired into CI `demo`, and version anchors; no comparison-core, rule-semantics or CLI change. The previous `0.8.13` was documentation-only: it adds `参赛资料/README.md` to distinguish early material snapshots from public-corpus assessment notes; contents of `0.8.12` and earlier are in `CHANGELOG.md`.

## Verification

Contribution and maintenance: [CONTRIBUTION.md](./CONTRIBUTION.md) (contribution and verification summary) and [CONTRIBUTING.md](./CONTRIBUTING.md) (maintenance conventions after changing rules or output).

```sh
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all
```

Test counts differ per backend only because some test items do not exist on that backend at all; no test behaves differently on one backend than another. Reproduce with `moon test --target <target> --outline`, which lists the cases each backend actually runs; the four lists differ by exactly this table (re-measured locally on 2026-12-31: native / wasm / wasm-gc / js all executed green, js 129/129; 0.8.0 adds 11 core and 2 cmd tests, 0.8.2 adds 5 RST level tests, 0.8.3 adds 2 RST transition tests, 0.8.4 adds 5 RST field-list tests, 0.8.5 adds 5 RST version-directive tests, 2 optional-version-field tests and 1 CLI test, 0.8.6 adds 5 AsciiDoc tests, 1 AsciiDoc normalization test and 1 CLI test, 0.8.7 adds 4 baseline-lockfile white-box tests and 2 lockfile CLI tests).

| Backend | Pure computation core (audit/model/parse/metric/render/cases) | `remote/` | `cmd/moon-facet` | Total |
| --- | --- | --- | --- | --- |
| native | 121 | 28 | 21 | 170 |
| wasm | 121 | 28 | 0 | 149 |
| js | 121 | 8 | 0 | 129 |
| wasm-gc | 121 | 0 | 0 | 121 |

- **`cmd/moon-facet` (21 items, native only)**: the package sets `supported_targets = "native"` and is the only executable CLI; these 21 need a real process and real files (exit codes, subprocess acceptance, the end-to-end corpus, `--ref-dir`, `--format rst|adoc` and parameter-level cases; 0.8.0 adds 2 reStructuredText CLI tests, 0.8.5 adds 1 inventory version-field output test, 0.8.6 adds 1 AsciiDoc format-selection and override test, 0.8.7 adds 2 lockfile subcommand/baseline tests).
- **`remote/` (28 on native / wasm, 8 on js, 0 on wasm-gc)**: the package sets `supported_targets = "native+wasm+js"` because the toolchain has no async HTTP transport on wasm-gc. The 20 items js lacks need a real socket or a local HTTP server (fetching, redirects, the chunked cap, proxy, custom trust root, address pinning); the 8 it keeps open no connection (scheme detection, public-address policy, header validation, origin/target splitting).
- **The 121 core items are the same names in the same order on all four backends and all pass** (0.6.0 adds 2 to the audit package, so 79 → 81; 0.8.0 adds 10 reStructuredText heading-subset tests to parse and 1 shared-annotation-normalization test to audit, so 81 → 92; 0.8.2 adds 5 RST level tests to parse, so 92 → 97; 0.8.3 adds 2 RST transition tests to parse, so 97 → 99; 0.8.4 adds 5 RST field-list tests to parse, so 99 → 104; 0.8.5 adds 5 RST version-directive tests to parse and 2 optional-version-field/output tests to audit, so 104 → 111; 0.8.6 adds 5 AsciiDoc tests to parse and 1 AsciiDoc normalization test to audit, so 111 → 117; 0.8.7 adds 4 baseline-lockfile tests to audit, so 117 → 121): so "the four backends behave alike" holds for the pure computation core only, not for `remote/` or `cmd/moon-facet` — the differences are skipped test items, not different results.

Artifact sizes (measured locally on 2026-12-11 after building the four targets, file sizes in bytes):

| target | artifact (relative to `_build/`) | bytes | approx |
| --- | --- | --- | --- |
| wasm | `wasm/debug/test/remote/remote.blackbox_test.wasm` | 2,271,448 | 2.17 MiB |
| wasm | `wasm/debug/test/audit/audit.blackbox_test.wasm` | 753,017 | 735 KiB |
| wasm | `wasm/debug/build/examples/remote-probe/remote-probe.wasm` | 1,704,047 | 1.63 MiB |
| wasm (release) | `wasm/release/build/examples/remote-probe/remote-probe.wasm` | 621,985 | 607 KiB |
| wasm | `wasm/debug/build/examples/demo/demo.wasm` | 109,577 | 107 KiB |
| wasm-gc | `wasm-gc/debug/test/audit/audit.blackbox_test.wasm` | 507,351 | 495 KiB |
| wasm-gc | `wasm-gc/debug/build/examples/demo/demo.wasm` | 68,171 | 67 KiB |
| native | `native/debug/build/cmd/moon-facet/moon-facet.exe` | 2,035,200 | 1.94 MiB |
| js | `js/debug/build/examples/demo/demo.js` | 76,754 | 75 KiB |

Regenerate with `python scripts/measure_sizes.py`, which rebuilds the four targets and prints this table. **No ~14 MB artifact exists in this repository**: every `14 MB` in the docs refers to the GitHub REST specification corpus, not to a build output; the earlier “wasm / wasm-gc artifacts are about 14 MB” claim does not reproduce here and is corrected by the measurements above.

CI (`.github/workflows/ci.yml`) actually covers: the `target-matrix` job runs `moon fmt --check`, `moon check --target <target> --deny-warn`, `moon build --target <target>`, and `moon test --target <target>` on each of native / js / wasm / wasm-gc; the `demo` job runs `moon run examples/demo --target native` and then `check_cli.py`, `check_bilingual_corpus_test.py`, `check_doc_consistency.py`, the lightweight `Verify tag and registry Latest` step (the `^{}` dereference of `v<version>` points at `HEAD`, and `moon view` `Latest` equals the `moon.mod` version), and `check_e2e_corpus.py`; the `windows-cli` job (`runs-on: windows-2022`) runs `moon fmt --check`, four-target `moon check --target <target> --deny-warn`, `moon test --target native`, and the same-source `check_cli.py` and `check_e2e_corpus.py` on Windows, covering the two inventory exit-code assertions after building the CLI (one 0, one 1). The full three-point `scripts/check_release.py` check includes a GitHub Release item and needs `GITHUB_TOKEN` / `GH_TOKEN`, so it runs locally only and CI does not run the Release check; the CI lightweight step does not skip anything with `|| true`. `scripts/check_sarif_report.py` is not part of CI: the SARIF contract is exercised by `.github/workflows/code-scanning.yml`, which produces the report and uploads it through `upload-sarif@v3` (two successful runs in this repository), while the contract script runs locally. `remote/` fetch cases hit an in-process local server only, and the `examples/remote-probe` probe (public and local controlled-certificate endpoints) is not run by CI; 14 MB corpus reads on js / wasm-gc remain uncovered (see "Current boundaries"). `scripts/check_capability_evolution.py` (cross-version capability evolution evidence) reads git tag snapshots of external repositories and is likewise not part of CI (external repositories are not in this repository's CI); `scripts/check_external_case.py` downloads fixed-commit archives to a temporary directory and is deliberately not part of CI (case study and log: `docs/EXTERNAL_CASES.md`, `docs/evidence/2026-12-31-external-case/`).

## Package layout

| Package | Responsibility |
|---|---|
| `audit/` | Stable topic identity, pairwise/collection comparison, baseline, baseline lockfile (`facet.lock.json`), lifecycle diff, report rendering, and the synchronous `$ref` resolution core |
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

- Built-in parsers cover Markdown ATX annotations, the AsciiDoc title/attribute-entry subset, the TSV manifest, the JSON capability list, YAML (specs and capability lists, through the same shape dispatch as JSON), the readable subset of OpenAPI 3.0/3.1 and AsyncAPI 2.x (coverage and gaps: see §Which specifications are supported, and how far), and the CLI help snapshot; local in-document and relative-path `$ref` references are resolved, and cycles or missing targets fail closed with stable error codes. The `remote/` package supports `http(s)` prefetching validated against an in-process local HTTP server; the public probe measured a valid-cert handshake and 404/500 classification, and untrusted-chain, hostname-mismatch and expired certificates are all rejected on native and wasm, while all four js controlled endpoints fail closed but the positive control is not executable (core marks `trust` unsupported on the JS backend). Redirects are followed minimally (3-hop cap, cycle detection, one shared deadline and chunked cap across the chain) and can be turned off explicitly; native / wasm provide resolve-once address pinning to close the DNS-rebinding window, js has no such entry. Auth headers (Bearer / Cookie) are wired and only travel to the same origin; the proxy and custom-root entries exist on native / wasm only, and **behind a proxy the DNS-rebinding window is not closed, nor is the proxy's own address constrained by this package's policy**. The body is streamed and checked chunk-by-chunk against `max_bytes` with the connection aborted on overflow, and its residency now has isolated measurements (see the table above). The CLI has `--remote` / `--no-follow` / `--bearer` / `--cookie` with fetching off by default. A cross-version trend has been measured on the GitHub REST archived specs (zero operation-surface drift); schema/parameter-level differences still cover only the operation surface the adapter reads, response and parameter internals do not enter coverage decisions, and YAML support is limited to the subset listed above with anchors, aliases, tags, multi-document streams and duplicate keys explicitly rejected (see the corpus evaluation document). reStructuredText supports the `=`/`-`/`~`/`^`/`"` heading subset (levels 1–5; underline-only and overline+underline preferred; left-margin, decoration length at least the title, empty titles rejected) plus docutils transition blocks (left-margin, 4+ repeated printable ASCII punctuation, blank lines around, not first/last of a section or document, not adjacent; valid transitions are not counted as body text), top-level field lists (`:field name: value`, spaces in names, empty bodies allowed, indented continuation lines including an indented second paragraph after a blank line, blank-line boundaries) and version directives (`versionadded` / `versionchanged` / `deprecated`: `.. name:: version [brief]` plus an indented content block, attached to the next heading; version metadata enters inventory output as optional `since` / `changed` / `deprecated`; directives without an owning heading go to unassigned records); other directives, roles, option lists and body structures are still not interpreted; `--format markdown|rst|adoc` overrides extension inference. AsciiDoc supports only the title/attribute-entry subset (left-margin 1–6 `=` plus a space and title text; left-margin `:name: value` attribute entries skipped as body text; lists/blocks/macros stay body text with no semantics guessed) and is **not full AsciiDoc support**. Baseline lockfiles (`facet.lock.json`) use an explicitly versioned 64-bit FNV-1a content fingerprint (`fnv1a-64-v1`, not cryptographic strength), and `source` records only the input's logical base name; `--baseline facet.lock.json` is for two-input comparisons only while the legacy text baseline is unchanged. **Out of scope for 0.8.x**: the full AsciiDoc language, and any other new document format beyond TSV.
- **js backend file IO**: the read FFI in `moonbitlang/core/async/fs` is conditionally compiled to native and wasm only; on the js target the compiler reports `Value read_text not found in package fs`, so 14 MB specs cannot be read from the host. js runs the same pure computation core only in the in-memory test suite: small samples are comparable, large files are not (this is not a memory limit or unacceptable runtime);
- The tool does not judge prose correctness or sufficiency, and does not verify translation quality;
- No large-model or fuzzy semantic matching is used;
- Corpus-level directory pairing is handled by a separate thin Python adapter;
- Public corpora are not vendored into the repository; reproductions must pin the upstream commit and record the license;
- The tool does not claim to verify semantic correctness of prose.

Unlike an outline generator, `moon-facet` produces stable cross-inventory coverage relations, gaps, and version-trend reports that can enter CI.

## License

MIT.
