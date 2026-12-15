# 证据：路径段字符集改为可逆百分号编码（0.6.0）

**问题**：`audit/api_spec.mbt` 的 `normalize_segment` 原先只接受 `[A-Za-z0-9._-]`，其余字符一律 `invalid character in path segment` 并退出码 2。两份真实 OpenAPI 3.1 文档因此读不了：

- Discord `specs/openapi.json`（`discord/discord-api-spec` commit `a69cfd5c2ff10f1f686c3cb7d5c5150dbe62b35d`，1,208,634 B）停在 `/applications/@me`
- OpenAI `openapi.json`（`openai/openai-openapi` commit `f74d8bb259ed286efbe570540c2d7afbf6eff4d0`，5,467,113 B）停在 `/responses?beta=true`

**改法**：段内每个不在 `[a-z0-9._-]` 的字符按 UTF-8 字节百分号编码为 `%hh`（小写十六进制；`%` 自身编码为 `%25`）。整段 `{name}` 仍按既有规则映射为 `param-<name>`。`audit/audit.mbt` 的 `is_id_char` 加入 `%` 以接受这些 ID。映射可逆，并且不改变任何此前已被接受的 ID（此前能解析的段只含 `[a-z0-9._-]`）。

**测试**：`audit/audit_test.mbt` 新增「path segments outside the id charset are percent-encoded and stable」（断言编码结果与两次解析的 ID 完全一致）。

## 语料

两个文件不入库，按固定 commit 下载到 `_build/spec-corpus/third-party/`：

```
curl -sSL -o _build/spec-corpus/third-party/discord-openapi.json \
  https://raw.githubusercontent.com/discord/discord-api-spec/a69cfd5c2ff10f1f686c3cb7d5c5150dbe62b35d/specs/openapi.json
curl -sSL -o _build/spec-corpus/third-party/openai-openapi.json \
  https://raw.githubusercontent.com/openai/openai-openapi/f74d8bb259ed286efbe570540c2d7afbf6eff4d0/openapi.json
```

## 结果与日志（2026-12-14 本机，native 后端）

| 命令（`moon run cmd/moon-facet --target native -- …`） | 退出码 | 摘要 | 日志 |
| --- | --- | --- | --- |
| `inventory discord-openapi.json discord-openapi.json` | 0 | 250/250 topics covered | [`discord-ops.log`](./discord-ops.log) |
| `inventory discord-openapi.json discord-openapi.json --spec-depth schema` | 0 | 3060/3060 topics covered | [`discord-schema.log`](./discord-schema.log) |
| `inventory openai-openapi.json openai-openapi.json` | 0 | 425/425 topics covered | [`openai-ops.log`](./openai-ops.log) |
| `inventory discord-openapi.json <empty-capabilities.json>` | 1（全列缺失） | 列出 250 个 ID | [`discord-ids.log`](./discord-ids.log) |
| `inventory openai-openapi.json <empty-capabilities.json>` | 1（全列缺失） | 列出 425 个 ID | [`openai-ids.log`](./openai-ids.log) |
| 同一份 Discord 文档连跑两次，输出逐字比较 | 1 / 1 | **identical=true**，253 行 | [`stability.log`](./stability.log) |

编码后的 ID 例子（见 `discord-ids.log` / `openai-ids.log`）：

- `/applications/@me` → `get-applications-%40me`
- `/users/@me/guilds` → `get-users-%40me-guilds`
- `/responses?beta=true` → `post-responses%3fbeta%3dtrue`
- `/responses/{response_id}?beta=true` → `get-responses-%7bresponse_id%7d%3fbeta%3dtrue`

`<empty-capabilities.json>` 是 `{"capabilities":[]}`，用来把文档里的全部能力项以 `missing topic` 形式打印出来（见 `_build/empty-capabilities.json`，不入库）。
