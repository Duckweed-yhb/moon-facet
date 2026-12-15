# 证据：AsyncAPI 频道名里的段内参数（0.6.0）

**问题**：`normalize_topic_id` 只按 `/` 切段，`normalize_segment` 对非整段参数的 `{` / `}` 直接报 `unbalanced brace in path segment`。AsyncAPI 的频道名是任意字符串，`asyncapi/spec` v2.6.0 的 `examples/streetlights-kafka.yml` 里形如 `smartylighting.streetlights.1.0.event.{streetlightId}.lighting.measured` 的频道名因此退出码 2。

**改法**：整段 `{name}` 仍按既有规则映射为 `param-<name>`；段内的 `{` / `}` 走与字符集同一套可逆百分号编码（`{` → `%7b`，`}` → `%7d`，整段先小写），所以 `{streetlightId}` 变成 `%7bstreetlightid%7d`。不改变任何此前已被接受的 ID。

**测试**：`audit/audit_test.mbt` 新增「AsyncAPI channel names with in-segment parameters keep stable ids」（同时断言两次解析的 ID 完全一致）。

## 语料

两个文件不入库，按固定 commit 下载到 `_build/spec-corpus/third-party/`：

```
curl -sSL -o _build/spec-corpus/third-party/streetlights-kafka.yml \
  https://raw.githubusercontent.com/asyncapi/spec/1824379ba6252bfb52550337a86ca9b10a33b3aa/examples/streetlights-kafka.yml
curl -sSL -o _build/spec-corpus/third-party/slack-rtm.yml \
  https://raw.githubusercontent.com/asyncapi/spec/1824379ba6252bfb52550337a86ca9b10a33b3aa/examples/slack-rtm.yml
```

- `asyncapi/spec` 标签 `v2.6.0` = commit `1824379ba6252bfb52550337a86ca9b10a33b3aa`；两份文件内都声明 `asyncapi: 2.6.0` 或 `asyncapi: '2.6.0'`。
- `streetlights-kafka.yml` 5,655 B（下载后实测），`slack-rtm.yml` 21,769 B。

## 结果与日志（2026-12-14 本机，native 后端）

| 命令（`moon run cmd/moon-facet --target native -- …`） | 退出码 | 摘要 | 日志 |
| --- | --- | --- | --- |
| `inventory streetlights-kafka.yml streetlights-kafka.yml` | **0** | **4/4 topics covered** | [`streetlights-kafka.log`](./streetlights-kafka.log) |
| `inventory slack-rtm.yml slack-rtm.yml` | 0 | 2/2 topics covered | [`slack-rtm.log`](./slack-rtm.log) |
| `inventory streetlights-kafka.yml <empty-capabilities.json>` | 1（全列缺失） | 列出 4 个 ID | [`streetlights-ids.log`](./streetlights-ids.log) |
| `inventory slack-rtm.yml <empty-capabilities.json>` | 1（全列缺失） | 列出 2 个 ID | [`slack-ids.log`](./slack-ids.log) |

`streetlights-kafka.yml` 读出的 4 个操作（见 `streetlights-ids.log`）：

- `publish-smartylighting.streetlights.1.0.event.%7bstreetlightid%7d.lighting.measured`
- `subscribe-smartylighting.streetlights.1.0.action.%7bstreetlightid%7d.dim`
- `subscribe-smartylighting.streetlights.1.0.action.%7bstreetlightid%7d.turn.off`
- `subscribe-smartylighting.streetlights.1.0.action.%7bstreetlightid%7d.turn.on`

`slack-rtm.yml` 的频道名是 `/`，沿用既有 root 规则：`publish-root` / `subscribe-root`。
