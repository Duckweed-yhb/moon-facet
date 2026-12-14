# 合规与范围声明

> **本文件是全仓唯一的范围定义处。** `README.md` §支持的规范与其边界 是对外摘要，`docs/规范覆盖缺口.md` 是逐条缺口清单，`docs/ROADMAP.md` 是轮次记录；三者与本文件冲突时以本文件为准。
> 核实时点：2026-12-14（`0.5.2` 发布前）。核查内容对应 `HEAD`（`f1e5ca5` 之后的第 5 个文档提交，即 `0.5.2` 发布提交的前一个）；`moon.mod` 的版本号随发布改为 `0.5.2`，本文件的结论不随版本号变化。

本声明回答三个问题，每个问题只在这一处回答一次：

1. 本库读的是哪几个**修订号**的规范（1.1）；
2. 读出来的东西能覆盖哪些**能力**，边界在哪（1.2）；
3. `docs/规范覆盖缺口.md` 列的 25 项缺口，哪些是**永久排除**、哪些是**待补**（1.3、1.5）。

---

## 1.1 规范基线（固定到修订号）

本库只读两种规范家族的结构骨架，且只读下表列出的修订号。表外的修订号没有实测证据。

| 规范修订号 | 官方文档地址（2026-12-14 本机抓取，HTTP 200） | 本库实测语料 | 语料内声明的版本字段 |
| --- | --- | --- | --- |
| OpenAPI **3.0.3** | <https://spec.openapis.org/oas/v3.0.3.html>（400,215 字节） | `github/rest-api-description` 两份日期归档（固定 commit `b92256ce46b5b43d8b43e016c9a8158167a23b0a`） | `"openapi": "3.0.3"` |
| OpenAPI **3.0.0** | <https://spec.openapis.org/oas/v3.0.0.html>（387,992 字节） | OAI Petstore `petstore.json` / `petstore-expanded.json`（固定 commit `e2a7747e4483544babff9210c1ac98e8ff667fae`） | `"openapi": "3.0.0"` |
| OpenAPI **3.1.0** | <https://spec.openapis.org/oas/v3.1.0.html>（408,043 字节） | `examples/corpus/api-v0.4.yaml`、`api-v0.5.yaml`（本仓夹具）；第三方：Discord `specs/openapi.json`（`a69cfd5c`，1,208,634 B）、OpenAI `openapi.json`（`f74d8bb`，5,467,113 B）——两份均在路径字符集处失败关闭，见 1.5 | `openapi: 3.1.0` |
| AsyncAPI **2.6.0** | JSON Schema <https://raw.githubusercontent.com/asyncapi/spec-json-schemas/master/schemas/2.6.0.json>（132,524 字节）；人类可读入口 <https://v2.asyncapi.com/docs/reference/specification/v2.6.0> | `examples/corpus/events-2026-04/05/06.yaml`（本仓原创）；第三方：`asyncapi/spec` v2.6.0（`1824379`）的 `examples/slack-rtm.yml`（21,769 B）与 `examples/streetlights-kafka.yml`（5,649 B） | `asyncapi: 2.6.0` |

三条限定，缺一条就会把「支持的修订号」读成「支持该规范」：

1. **解析器不按版本号分支。** `audit/json_list.mbt` 只按文档形状分派：有 `paths` 走 OpenAPI 适配器，有 `channels` 走 AsyncAPI 适配器，有 `capabilities` 走能力清单；`audit/api_spec.mbt` 不读 `openapi` / `asyncapi` 字段。上表是「实测过的修订号」，不是版本白名单。
2. **「支持」= 结构子集可读**，不是规范性校验，也不是 schema 全量覆盖。
3. **表外修订号无实测证据。** 行为只由结构决定：可能被读成能力清单，也可能失败关闭（例如 AsyncAPI 3.0 形状的文档会以 `unsupported verb "address"` 退出码 2 结束，2026-12-14 实测）。任何情况下都不作承诺。

### 永久非目标

下列内容不再评估、不排期；写在这里是为了让「没做」与「不做」可区分：

| 非目标 | 原因 |
| --- | --- |
| Swagger 2.0（`swagger: "2.0"`） | 结构不同（`definitions`、`parameters` 顶层复用），未写适配器。注意：因为它同样有 `paths`，形状分派会把它当 OpenAPI 读（2026-12-14 实测：一份最小 Swagger 2.0 文档自比较得 1/1、退出码 0）——**能读出来不等于支持**，本库不为它提供任何语义承诺 |
| OpenAPI 3.0/3.1 的全量结构 | 只读 `paths` 下的操作及其参数/请求体顶层字段/响应/响应顶层字段；`webhooks`、`callbacks`、`links`、`components` 内部结构、`allOf`/`oneOf` 组合展开都不进能力面（不读，也不报错） |
| AsyncAPI 1.x 与 3.x | 1.x 结构已被 2.x 取代；3.0 把 operations 与 channels 拆开，操作模型不同，需另写适配器 |
| RAML、WSDL、GraphQL SDL、protobuf、独立 JSON Schema 文件 | 与本库的问题域（能力清单的跨来源覆盖治理）不同 |
| 规范化合规校验（validator）、契约兼容性判定 | 本库不做一致性/兼容性校验，见 1.2 与 1.4 |

---

## 1.2 最终能力范围

这一节与 `README.md` §已实现能力 一一对应：README 的每个能力条目都能在这里找到一句话边界。范围之外的能力不因为「以后可能有用」而保留。

| 能力面 | 边界（一句话） | 对应实现 / 文档 |
| --- | --- | --- |
| **解析** | 只把六类输入读成能力清单：Markdown ATX 标题标注、TSV manifest、JSON 能力清单、YAML（与前两者同一形状分派）、OpenAPI/AsyncAPI 结构、CLI `--help` 快照；**不做**规范化校验、语义推断、schema 全量建模。规模参照：GitHub REST 2022 归档的 1,288 个操作在 `--spec-depth schema` 下展开成 25,894 项能力（2026-12-14 实测），所以「只读 `paths` 下的操作」不等于「只读 1,288 项」。 | `parse/`、`audit/`；README §输入适配器 |
| **改写（翻译 / 改名 / 移章）** | 能力身份来自标题里的显式 ID 或规范结构本身，标题文字、章节顺序、语言变化都不改变身份；**不做**文本相似度或模糊匹配，因此「写得像」不等于「是同一项」。 | `audit/` 身份规则；README §稳定主题身份 |
| **删除检测** | 只报能力 ID 级别的 `missing` / `duplicate` / `orphan`；**不判断**语义等价、契约兼容或变更影响面，也不给「这项删除是否危险」的结论。 | `audit/` 比较内核；README §比较与治理 |
| **备份与恢复（基线）** | 基线（baseline）是一组已接受的能力 ID，用它抑制人工确认的差异，并保留完整原始报告；不再对应任何问题的抑制条目按过期处理、以退出码 `2` 拒绝。**不存储**被审计文档的正文，也**不做**跨版本自动回滚或内容恢复。 | `audit/audit.mbt` `apply_baseline`、`audit/lifecycle.mbt`；README §比较与治理 |
| **CLI** | 七个入口子命令，退出码固定三档：`0` 干净、`1` 有问题、`2` 用法/输入错误或基线过期；默认不联网，远程输入须显式 `--remote`。 | `cmd/moon-facet/main.mbt`；README §CLI 用法 |
| **SARIF 输出** | 输出 SARIF 2.1.0 文档供 code scanning 查看，每条结果带 `ruleId` / `level` / `message.text` / `artifactLocation.uri`；**不是**符合性认定，也不代表对任何标准的一致性。 | 报告渲染；README §SARIF 接 GitHub code scanning |

---

## 1.3 缺口三分表（`docs/规范覆盖缺口.md` 的 14 + 11 项逐项归类）

三分口径，先定义再列表：

- **永久不做**：在本基准对下不会被计为已覆盖，且没有任何实现工作或补充证据会改变这一点——原因是身份模型的设计选择，或语料本身就没有这项能力。
- **待补（实现缺口）**：解析或建模能力不足造成，补齐实现即可消除。
- **待补（证据缺口）**：能力已在实现里，只缺在相应语料上的度量与复现记录。

基准：`petstore-expanded.json`（必需）→ `petstore.json`（目标），`--spec-depth schema`，结果 `12/26`、退出码 1。两张清单合计 **25 项 = 缺失 14 + 孤立 11**，下表一项不漏。

### 缺失（14 项）

| # | 能力 ID | 归类 | 性质 | 理由 |
| --- | --- | --- | --- | --- |
| 1 | `get-pets-param-id` | 永久不做 | 身份模型 | 目标语料把同一操作的路径参数写成 `{petId}`；能力 ID 含参数名，父项就对不上。参数改名是真差异，不做模糊对齐 |
| 2 | `get-pets-param-id.param.id` | 永久不做 | 身份模型 | 同上；`id`（integer）只挂在 expanded 的父项下 |
| 3 | `get-pets-param-id.response.200` | 永久不做 | 身份模型 | 同上；响应挂在 expanded 的父项下 |
| 4 | `get-pets-param-id.response.default` | 永久不做 | 身份模型 | 同上 |
| 5 | `get-pets-param-id.response.default.code` | 永久不做 | 身份模型 | 同上，取 `Error.code` 字段 |
| 6 | `get-pets-param-id.response.default.message` | 永久不做 | 身份模型 | 同上，取 `Error.message` 字段 |
| 7 | `delete-pets-param-id` | 永久不做 | 语料差异 | `petstore.json` 只有 `GET /pets/{petId}`，没有 `DELETE`；目标语料根本没有这项能力 |
| 8 | `delete-pets-param-id.param.id` | 永久不做 | 语料差异 | 随 `DELETE` 一起不存在 |
| 9 | `delete-pets-param-id.response.204` | 永久不做 | 语料差异 | 同上，`deletePet` 的 204 响应 |
| 10 | `delete-pets-param-id.response.default` | 永久不做 | 语料差异 | 同上 |
| 11 | `delete-pets-param-id.response.default.code` | 永久不做 | 语料差异 | 同上 |
| 12 | `delete-pets-param-id.response.default.message` | 永久不做 | 语料差异 | 同上 |
| 13 | `get-pets.param.tags` | 永久不做 | 语料差异 | `petstore.json` 的 `listPets` 只声明 `limit`；`tags` 只在 expanded |
| 14 | `post-pets.response.200` | 永久不做 | 语料差异 | expanded 的 `addPet` 返回 200，petstore 的 `createPets` 返回 201；状态码进能力 ID |

### 孤立（11 项）

| # | 能力 ID | 归类 | 性质 | 理由 |
| --- | --- | --- | --- | --- |
| 15 | `get-pets-param-petid` | 永久不做 | 身份模型 | 第 1 项的另一侧：目标语料用 `{petId}` 拼出的父项 |
| 16 | `get-pets-param-petid.param.petid` | 永久不做 | 身份模型 | `petId`（string）只存在于目标语料 |
| 17 | `get-pets-param-petid.response.200` | 永久不做 | 身份模型 | 同上 |
| 18 | `get-pets-param-petid.response.200.id` | 永久不做 | 身份模型 + 组合边界 | 目标语料的 `Pet` 是普通对象，故列出字段；必需侧 `Pet` 是 `allOf`，适配器不展开组合 schema，因此没有对应字段项。两处原因叠加 |
| 19 | `get-pets-param-petid.response.200.name` | 永久不做 | 身份模型 + 组合边界 | 同上 |
| 20 | `get-pets-param-petid.response.200.tag` | 永久不做 | 身份模型 + 组合边界 | 同上 |
| 21 | `get-pets-param-petid.response.default` | 永久不做 | 身份模型 | 同上；`Error` 是普通对象 |
| 22 | `get-pets-param-petid.response.default.code` | 永久不做 | 身份模型 | 同上 |
| 23 | `get-pets-param-petid.response.default.message` | 永久不做 | 身份模型 | 同上 |
| 24 | `post-pets.body.id` | 永久不做 | 语料差异 | 目标语料请求体是 `Pet`（含 `id`），必需侧是 `NewPet`（只有 `name` / `tag`） |
| 25 | `post-pets.response.201` | 永久不做 | 语料差异 | 第 14 项的另一侧：201 只存在于目标语料 |

### 计数

| 归类 | 条数 | 明细 |
| --- | --- | --- |
| 永久不做 | **25** | 身份模型 12 项（1–6、15–17、21–23）+ 身份模型叠加组合边界 3 项（18–20）+ 语料差异 10 项（7–14、24–25） |
| 待补（实现缺口） | **0** | 25 项无一能靠补实现消除；已知的实现边界（`allOf` 展开）已在 1.1 列为永久非目标。范围级另有 3 项实现缺口（wasm-gc 读真实归档、路径段字符集、AsyncAPI 频道名段内参数），见 1.5 |
| 待补（证据缺口） | **0** | 25 项全部有本机可复现的实测输出，缺的不是证据 |
| 合计 | **25** | 14 缺失 + 11 孤立 |

**为什么后两类为 0，不是漏填**：这 25 项是两份**不同的**示例规范之间的能力差异，不是本库的待办。把它们记成「待补」会变成「把 petstore 的 `DELETE` 补上」这类没有意义的工作。本库真实的待补项在 1.5（3 项实现缺口 + 2 项证据缺口），不在这张表里。

**复查方式**（一条命令即可重放本表的全部输入）：

```sh
moon run cmd/moon-facet --target native -- inventory \
  _build/spec-corpus/petstore/petstore-expanded.json \
  _build/spec-corpus/petstore/petstore.json --spec-depth schema
```

---

## 1.4 终态定性句

**本声明指规范范围与能力范围封闭，不指每个 schema 结构都被覆盖；范围内仍允许存在待补项，其方向是补实现或补证据，不是扩范围。**

换句话说：

- 「封闭」的是**入口**（1.1 的四个修订号 + 1.2 的六个能力面），不是**覆盖率**；
- 新增一个规范、或新增一个能力面，必须同时改本文件、加语料、加测试，否则不算支持；
- 范围内的未覆盖结构，要么进 1.3 的永久不做，要么进 1.5 的待补或已声明边界，没有第三种状态。

---

## 1.5 范围级待补与边界项（不计入 1.3 的 25 项）

这些是本库真正需要继续做的事，以及范围级已声明的边界；单列在这里，避免与 1.3 的 25 项混为一谈。类别只有四种：已实测（原待补关闭）、待补（实现缺口）、待补（证据缺口）、永久不做。

| 项 | 类别 | 现状与理由 |
| --- | --- | --- |
| GitHub REST 归档（14 MB）的 schema 深度覆盖 | 已实测（原证据缺口关闭） | 2026-12-14 单样本，命令与结果：`moon-facet inventory _build/spec-corpus/api.github.com.2022-11-28.json _build/spec-corpus/api.github.com.2026-03-10.json --spec-depth schema` → `25825/25894 topics covered`、缺 69、孤立 25、退出码 1、**1,458.44 s**（24.3 分钟）、**峰值 156.8 MiB**（Windows `GetProcessMemoryInfo`，独立进程）。69 + 25 项**全部**是 2022→2026 的真实 schema 变更，没有一项是解析失败：缺失侧 62 个响应字段（如 `...response.200.assignee`）、2 个响应（`...response.204`）、5 个请求体字段（如 `...body.assignee`）；孤立侧 18 个 `451` 响应字段、7 个新增的 `202` / `451` 响应。未做：第二样本（单次 24 分钟，未重复） |
| schema 深度覆盖的语料面 | 待补（证据缺口） | 现有两份：Petstore（26 项 / 覆盖 12 项）与 GitHub REST（25,894 项 / 覆盖 25,825 项）。**第三方 OpenAPI 3.1 仍未取得覆盖数**：两份公开文档都在路径字符集处失败关闭（下一行），所以 3.1 的 schema 深度证据只有本仓夹具，加上 3.0.x 归档 |
| 路径段字符集只允许 `[A-Za-z0-9._-]` | 待补（实现缺口） | `audit/api_spec.mbt` 的 `normalize_segment` + `audit/audit.mbt` 的 `is_id_char`。2026-12-14 实测两份真实 3.1 文档退出码 2：Discord `specs/openapi.json`（`a69cfd5c`，1,208,634 B）停在 `/applications/@me`（`invalid character in path segment: @me`）；OpenAI `openapi.json`（`f74d8bb`，5,467,113 B）停在 `/responses?beta=true`（`invalid character in path segment: responses?beta=true`）。修复方向：非 ID 字符按可逆规则编码或百分号编码 |
| AsyncAPI 频道名段内参数（`{param}` 不在段首） | 待补（实现缺口） | `normalize_topic_id` 只按 `/` 切段，`normalize_segment` 对非段首的 `{`/`}` 直接报 `unbalanced brace`。2026-12-14 实测 `asyncapi/spec` v2.6.0（`1824379`）的 `examples/streetlights-kafka.yml`（5,649 B，频道名形如 `smartylighting.streetlights.1.0.event.{streetlightId}.lighting.measured`）退出码 2；同 commit 的 `examples/slack-rtm.yml`（21,769 B，频道名 `/`）读出 2 个操作、退出码 0 |
| 第三方 AsyncAPI 2.6 语料面 | 待补（证据缺口） | 现有：本仓自撰 4 个频道操作 + 第三方 1 份可读（2 个操作）/ 1 份失败。样本仍只有两份第三方文档，且都不大 |
| wasm-gc 读取真实 14 MB 归档 | 待补（实现缺口） | core 的 `async/fs` / `async/stdio` 限定 native 与 wasm，wasm-gc 没有宿主文件 IO。2026-12-14 复测：`examples/spec-probe --target native` 1,673 ms、`--target wasm` 1,300 ms（1288 操作、10943 引用全解析、退出码 0）；`--target wasm-gc` 退出码 2（`read-error: file mode needs host file IO …`）。wasm-gc 的性能数值因此只能来自 `--synthetic` 的等价语料（14,406,342 字符），反映解析路径，不反映真实文件读取能力 |
| `allOf` / `oneOf` 组合 schema 展开 | 永久不做 | 类型合并会把工具推向 OpenAPI diff；已在 1.1 列为非目标 |
| 参数名 / 状态码归一化 | 永久不做 | 会掩盖真实改名与契约变更；身份模型的设计选择，见 1.3 |

**本节的计数**（共 8 行）：已实测并关闭 1 项；待补 5 项 = 实现缺口 3（wasm-gc、路径段字符集、AsyncAPI 段内参数）+ 证据缺口 2（3.1 的 schema 深度覆盖数、第三方 AsyncAPI 语料面）；永久边界 2 项。
