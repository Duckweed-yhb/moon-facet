# 公开语料评估：GitHub REST Description 跨版本归档规范

## 结论

用内置 OpenAPI 3.x 适配器跑了同一 API 的两份按日期归档规范（2022 与 2026），并接入既有 `trend` 流程形成两版本并排趋势。在适配器可见的操作面上（`paths` + 动词操作），两份归档的操作集合、路径与 summary 完全一致，覆盖率 1288/1288，双向比较与趋势均为干净、退出码 0；唯一可测到的内部差异是 `components.schemas` 数量 1017 → 1016，该差异位于未解析的 `$ref` 之后，不在当前适配器建模范围内。语料只下载到临时目录，不复制进仓库。

## 固定来源

- 上游仓库：<https://github.com/github/rest-api-description>
- 固定 commit：`b92256ce46b5b43d8b43e016c9a8158167a23b0a`（committer date 2026-12-05 00:45:29 UTC，完整 SHA）
- 扫描文件：
  - `descriptions/api.github.com/api.github.com.2022-11-28.json`（14,475,939 字节）
  - `descriptions/api.github.com/api.github.com.2026-03-10.json`（14,435,915 字节）
- 仓库许可证：MIT（GitHub 许可证 API 与仓库 LICENSE 核实，未照抄猜测）
- 抓取日期：2026-12-08（Asia/Shanghai）
- 规范版本：两份均为 OpenAPI 3.0.3，`info.version` 均为 1.1.4

## 扫描范围与方法

- 只遍历规范根对象的 `paths`；`tags`、`servers`、`externalDocs`、`x-webhooks` 与 `components` 不进入主题清单。
- 动词白名单：`get`/`post`/`put`/`delete`/`patch`/`head`/`options`/`trace`；其余键失败关闭。本批路径项无 `parameters` 等非动词兄弟键。
- 主题 ID 规则：`<verb>-<归一化路径>`；路径分段小写，参数段 `{user_id}` 记为 `param-user-id`；根路径 `/` 归一化为 `<verb>-root`。
- 标题取 `summary`，其次 `operationId`，其次 `verb path`。
- 不解析外部或内部 `$ref`；不引入第三方规范解析器；不处理 YAML 规范。
- 运行方式：原生 CLI `inventory` 做双向清单比较，`trend` 以 2022 规范为必需清单、两份归档为发布点。

## 2026-12-08 实测统计

两份归档的结构统计（Python 侧辅助清点，非适配器输出）：

| 指标 | 2022-11-28 | 2026-03-10 |
| --- | --- | --- |
| 路径数 | 845 | 845 |
| 操作数 | 1288 | 1288 |
| get / post / patch / delete / put | 669 / 201 / 80 / 196 / 142 | 669 / 201 / 80 / 196 / 142 |
| 独有 operationId | 0 | 0 |
| 路径发生变化的操作 | 0 | 0 |
| summary 发生变化的操作 | 0 | 0 |
| 操作内 `$ref` 出现次数 | 7728 | 7734 |
| `components.schemas` 数量 | 1017 | 1016 |

适配器实测（native 目标，单次解析约 4.8 秒）：

- 自比较（2022 对自身）：required 1288，covered 1288，clean `true`，issues 空，退出码 0。
- 跨版本比较 2022 → 2026：required 1288，covered 1288，clean `true`，issues 空，退出码 0。
- 反向比较 2026 → 2022：required 1288，covered 1288，clean `true`，退出码 0。
- 并排趋势：required 1288；两个发布点均为 1288/1288 covered、clean；全部条目 `present=[true,true]`，退出码 0；文本首行 `trend: 1288 required across 2 releases`。
- 趋势 SARIF 2.1.0：`results` 为空数组，退出码 0。
- 根操作 `GET /`（summary「GitHub API Root」）映射为 `get-root`。

## 复现命令

语料下载到临时目录，不入库；把 `<SHA>` 替换为上述固定 commit：

```sh
# 下载两份归档（临时目录）
curl -L -o v2022.json \
  https://raw.githubusercontent.com/github/rest-api-description/<SHA>/descriptions/api.github.com/api.github.com.2022-11-28.json
curl -L -o v2026.json \
  https://raw.githubusercontent.com/github/rest-api-description/<SHA>/descriptions/api.github.com/api.github.com.2026-03-10.json

# 双向清单比较
moon run cmd/moon-facet --target native -- inventory v2022.json v2026.json --json
moon run cmd/moon-facet --target native -- inventory v2026.json v2022.json --json

# 两版本并排趋势（JSON / SARIF）
moon run cmd/moon-facet --target native -- trend v2022.json v2022.json v2026.json --json
moon run cmd/moon-facet --target native -- trend v2022.json v2022.json v2026.json --sarif
```

## 已知限制

- 适配器只取 `paths`/操作；安全方案、参数约束、响应 schema、请求体结构不参与覆盖判断。
- `$ref` 不解析：操作内 7728/7734 处引用指向 `components/parameters`、`components/responses` 等，适配器直接跳过，不判断引用目标是否完整；`components.schemas` 1017 → 1016 的内部变化因此不可见。
- `x-webhooks` 等扩展字段不纳入主题清单。
- 14MB 级规范只在 native 目标实测解析；js / wasm / wasm-gc 后端在此体积下的内存与解析耗时未实测。
- 本批两份归档在操作面上零漂移，趋势报告只能证明解析、映射与跨版本比较流程稳定，不能据此推断厂商 API 在 schema 层面无演进。
- 统计绑定上述固定 commit；上游后续提交可能改动归档内容，复现必须重新记录 commit、文件路径、命令与时间。

## 未执行项

- 同文件 `#/components/...` 的最小 `$ref` 解析（含循环引用与缺失目标失败路径）本轮未实现；当前 operationId 与 summary 均为内联，解析 `$ref` 不会改变本批操作主题集合。
- 跨版本 schema/参数级差异对比，待 `$ref` 解析能力落地后再评估。
