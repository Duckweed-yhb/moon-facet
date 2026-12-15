# 证据：第三方 OpenAPI 3.1 的 schema 深度覆盖（0.6.0）

**为什么补这一组**：此前 schema 深度只在 Petstore（26 项）与 GitHub REST（25,894 项，3.0.3）上测过；两份第三方 OpenAPI 3.1 文档都在路径字符集处失败关闭（`/applications/@me`、`/responses?beta=true`）。0.6.0 把字符集改成百分号编码后，这两份文档可以读完并进入 schema 深度。

## 语料（均不入库，只下到 `_build/spec-corpus/third-party/`）

| 文档 | 仓库 / commit | 原始地址 | 字节 |
| --- | --- | --- | --- |
| Discord OpenAPI 3.1 | `discord/discord-api-spec` `a69cfd5c2ff10f1f686c3cb7d5c5150dbe62b35d` | `https://raw.githubusercontent.com/discord/discord-api-spec/a69cfd5c2ff10f1f686c3cb7d5c5150dbe62b35d/specs/openapi.json` | 1,208,634 |
| OpenAI OpenAPI 3.1 | `openai/openai-openapi` `f74d8bb259ed286efbe570540c2d7afbf6eff4d0` | `https://raw.githubusercontent.com/openai/openai-openapi/f74d8bb259ed286efbe570540c2d7afbf6eff4d0/openapi.json` | 5,467,113 |

两份文件内都声明 `"openapi": "3.1.0"`。

## 测量方式

用已构建的 native CLI 直接跑（不经 `moon run`），每次是一个新进程；墙钟用 `time.perf_counter`，峰值用 Windows `GetProcessMemoryInfo` 的 `PeakWorkingSetSize`。测量包装是临时脚本（未入库）；命令本身与 `moon run` 等价：

```
moon-facet inventory <doc> <doc> --spec-depth schema
```

比较类型是自比较（required = target = 同一份文档），因此缺失/孤立恒为 0，分子/分母就是该文档在 schema 深度下的能力项总数。

## 结果（2026-12-14 本机，Windows 11 10.0.22631）

| 文档 | 退出码 | 覆盖 | 缺失 | 孤立 | 耗时 | 峰值 |
| --- | --- | --- | --- | --- | --- | --- |
| Discord `specs/openapi.json` | 0 | **3,060 / 3,060** | 0 | 0 | 13.97 s | 21.9 MiB |
| OpenAI `openapi.json` | 0 | **8,059 / 8,059** | 0 | 0 | 110.53 s | 63.1 MiB |

对应日志：[`discord-schema.log`](./discord-schema.log)、[`openai-schema.log`](./openai-schema.log)。操作级（不传 `--spec-depth`）分别是 Discord 250/250、OpenAI 425/425，见 [`../2026-12-14-path-segment-charset/`](../2026-12-14-path-segment-charset/)。

## 结论与边界

- 覆盖率是「自比较」，只证明解析器能把这两份文档的全部能力项读出来（3,060 与 8,059 项），**不**代表与某个外部基准的差异比较。
- 未展开 `allOf`/`oneOf`，未读 `webhooks`/`callbacks`/`links`/`components` 内部结构——与 `docs/COMPLIANCE.md` §1.1 的永久非目标一致。
- 两份文档都是第三方仓库当时默认分支的头提交（已固定到上面的 commit），不是带标签的发布版。
