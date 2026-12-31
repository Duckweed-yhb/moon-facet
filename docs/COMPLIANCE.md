# 合规与范围声明

> **本文件是全仓唯一的范围定义处。** `README.md` §支持的规范与其边界 是对外摘要，`docs/规范覆盖缺口.md` 是逐条缺口清单，`docs/ROADMAP.md` 是轮次记录；三者与本文件冲突时以本文件为准。
> 核实时点：2026-12-31，`moon.mod` 的 `version = "0.9.0"`（Mooncakes 注册表 Latest；发布提交由 `git rev-parse v0.9.0^{}` 确认；`0.9.0` 仅文档/证据：新增外部公开文档案例（`rust-lang/mdBook` `v0.5.4` 31/31 + 3 orphan、`rust-lang/book` `trpl-v0.3.0` 111/111 干净；固定 commit 归档只下载到临时目录，不入库）与只读文档版本一致性检查脚本 `scripts/check_doc_consistency.py` 并接入 CI，无功能变更；`0.8.13` 仅文档：新增 `参赛资料/README.md` 区分早期材料快照与公开语料评估记录；`0.8.12` 仅文档：`docs/ACCEPTANCE.md` 清理旧 CI 引用并同步现时口径；`0.8.11` 仅文档/案例：三仓最新 tag 快照刷新与旧快照保留；`0.8.10` 仅文档：案例补 topic ID 来源与 `CONFORMANCE.md` 行对照、新增 `CONTRIBUTING.md` SARIF 漂移维护约定；`0.8.9` 新增三仓真实仓库案例、案例复跑步骤与 SARIF 自用断言；`0.8.8` 为 `0.8.7` 的重新发布）。

本声明回答三个问题，每个问题只在这一处回答一次：

1. 本库读的是哪几个**修订号**的规范（1.1）；
2. 读出来的东西能覆盖哪些**能力**，边界在哪（1.2）；
3. `docs/规范覆盖缺口.md` 列的 25 项缺口，哪些是**永久排除**、哪些是**待补**（1.3、1.5）。

---

## 1.1 规范基线（固定到修订号）

本库只读两种规范家族（OpenAPI / AsyncAPI）的结构骨架，且只读下表列出的修订号。表外的修订号没有实测证据。文档输入另含 Markdown ATX、reStructuredText 与 AsciiDoc 标题/属性行子集，它们不是规范家族、不进入修订号基线；reStructuredText 支持 `=`（1 级）/`-`（2 级）/`~`（3 级）/`^`（4 级）/`"`（5 级）的 underline-only 与 overline+underline 标题子集（顶格、装饰线长度不少于标题、空标题不算；稳定 ID 复用同一 `{#topic-id}` 标注归一化），并按 docutils《reStructuredText Markup Specification》§2.4.3 Transitions 支持过渡块（顶格、4 个及以上同一可打印 ASCII 标点字符、前后各须空行、不得位于节/文档首尾或紧邻另一过渡块；合法过渡块是结构，不计入节字数、不作标题，不满足者退回普通正文）；按 §2.5.5 Field Lists 解析顶层字段列表（`:字段名: 值`；字段名可含空格与 `\` 转义、空字段体允许、字段体可续行缩进并以空行分隔缩进第二段；字段列表须在文档开头或空行后的块边界开始，紧随段落行不开启新列表，未缩进行不归属字段体；见 `parse_rst_field_lists`）；按 reStructuredText 指令语法解析 `versionadded` / `versionchanged` / `deprecated` 版本指令（`.. 指令名:: 版本 [说明]` + 缩进内容块，块内多段保留且不作标题；作用于紧随其后可隔空行的下一个标题，无归属者进入 `parse_rst_version_directives` 的未归属记录），版本信息作为可选 `since` / `changed` / `deprecated` 列/字段进入 TSV manifest、JSON 能力清单与 `inventory` 输出（仅在标注存在时输出），不解析其他指令/角色/选项列表等正文结构，不称完整支持该规范；AsciiDoc 只支持标题与属性行子集（依据 Asciidoctor 文档 `Section Titles and Levels`、`Attribute Entries`、`Valid user-defined names`）：顶格 1–6 个 `=` 后接空格与标题文字，数量映射 1–6 级（`=`→1 级；Asciidoctor 语义中 `=` 为文档标题 level 0、`==`–`======` 为 section level 1–5），`=` 后无空格/空标题/缩进/7 个及以上 `=` 不算标题；顶格 `:name: value` 或 `:name:` 属性行识别后跳过，不计正文、不作标题，name 至少 1 字符、以字母/数字/下划线开头、仅含字母/数字/下划线/连字符，不含空格与点，值须以至少一个空格分隔或留空；列表/块/宏等其他结构按正文处理，不猜语义，不称完整支持 AsciiDoc。0.8.0 对第三方 Sphinx `v7.4.7`（commit `0d912c85fd3ec385432fe707f6a0678425d1e841`，BSD-2-Clause）的 `doc/usage/restructuredtext/basics.rst` 在临时目录 `_build/rst-external/` 回放（上游内容不入库），记录见 `PROVENANCE.md` 与 `docs/evidence/2026-12-16-rst-external/`。

| 规范修订号 | 官方文档地址（2026-12-14 本机抓取，HTTP 200） | 本库实测语料 | 语料内声明的版本字段 |
| --- | --- | --- | --- |
| OpenAPI **3.0.3** | <https://spec.openapis.org/oas/v3.0.3.html>（400,215 字节） | `github/rest-api-description` 两份日期归档（固定 commit `b92256ce46b5b43d8b43e016c9a8158167a23b0a`） | `"openapi": "3.0.3"` |
| OpenAPI **3.0.0** | <https://spec.openapis.org/oas/v3.0.0.html>（387,992 字节） | OAI Petstore `petstore.json` / `petstore-expanded.json`（固定 commit `e2a7747e4483544babff9210c1ac98e8ff667fae`） | `"openapi": "3.0.0"` |
| OpenAPI **3.1.0** | <https://spec.openapis.org/oas/v3.1.0.html>（408,043 字节） | `examples/corpus/api-v0.4.yaml`、`api-v0.5.yaml`（本仓夹具）；第三方：Discord `specs/openapi.json`（`a69cfd5c`，1,208,634 B，250 个操作 / schema 深度 3,060 项）与 OpenAI `openapi.json`（`f74d8bb`，5,467,113 B，425 个操作 / schema 深度 8,059 项）——0.6.0 起可读，证据在 `docs/evidence/2026-12-14-*/` | `openapi: 3.1.0` |
| AsyncAPI **2.6.0** | JSON Schema <https://raw.githubusercontent.com/asyncapi/spec-json-schemas/master/schemas/2.6.0.json>（132,524 字节）；人类可读入口 <https://v2.asyncapi.com/docs/reference/specification/v2.6.0> | `examples/corpus/events-2026-04/05/06.yaml`（本仓原创）；第三方：`asyncapi/spec` v2.6.0（`1824379`）的 `examples/slack-rtm.yml`（21,769 B，2 个操作）与 `examples/streetlights-kafka.yml`（5,655 B，4 个操作）——0.6.0 起都可读，证据同上 | `asyncapi: 2.6.0` |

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
| 完整 AsciiDoc 语言及 TSV 之外的其他新增文档格式（0.8.0–0.8.7 范围） | 0.8.0–0.8.5 只新增/扩展 reStructuredText 子集（0.8.2 增加 `~`/`^`/`"` 层级，0.8.3 增加过渡块，0.8.4 增加字段列表，0.8.5 增加版本指令与可选版本字段）；0.8.6 只新增 AsciiDoc 标题与属性行子集（不解析列表/块/宏，不称完整支持）；0.8.7 只新增基线锁文件（`facet.lock.json`）与 `--baseline facet.lock.json` 比较，不新增文档格式；完整 AsciiDoc 语言与其他新增格式本轮明确不做 |
| 规范化合规校验（validator）、契约兼容性判定 | 本库不做一致性/兼容性校验，见 1.2 与 1.4 |

---

## 1.2 最终能力范围

这一节与 `README.md` §已实现能力 一一对应：README 的每个能力条目都能在这里找到一句话边界。范围之外的能力不因为「以后可能有用」而保留。

| 能力面 | 边界（一句话） | 对应实现 / 文档 |
| --- | --- | --- |
| **解析** | 只把八类输入读成能力清单：Markdown ATX 标题标注、reStructuredText 标题子集（`=`/`-`/`~`/`^`/`"` 1–5 级的 underline-only 与 overline+underline；顶格、装饰线长度不少于标题、空标题不算；稳定 ID 复用同一 `{#topic-id}` 标注归一化，不从标题推断）、过渡块（顶格、4 个及以上同一可打印 ASCII 标点字符、前后各须空行、不得位于节/文档首尾或紧邻另一过渡块；不计入节字数）与顶层字段列表（`:字段名: 值`；字段名可含空格、空字段体允许、字段体可续行缩进含空行后缩进第二段；前后需空行、紧随段落不开启新列表）、版本指令（`versionadded`/`versionchanged`/`deprecated`，`.. name:: version [brief]` + 缩进内容块，作用于下一个标题，无可归属者记未归属记录）、AsciiDoc 标题与属性行子集（顶格 1–6 个 `=` 后接空格与标题；顶格 `:name: value` / `:name:` 属性行跳过不进正文；列表/块/宏按正文处理，不猜语义）、TSV manifest（可选 `since`/`changed`/`deprecated` 列）、JSON 能力清单（可选同名字段）、YAML（与前两者同一形状分派）、OpenAPI/AsyncAPI 结构、CLI `--help` 快照；**不做**规范化校验、语义推断、schema 全量建模、完整 AsciiDoc 语言或 TSV 之外的其他新增格式。路径段 / 频道名里不在 `[a-z0-9._-]` 的字符按 UTF-8 百分号编码进能力 ID（`@me` → `%40me`、`{streetlightId}` → `%7bstreetlightid%7d`），整段 `{name}` 仍映射为 `param-<name>`；映射可逆，不改变此前已被接受的 ID。规模参照：GitHub REST 2022 归档的 1,288 个操作在 `--spec-depth schema` 下展开成 25,894 项能力（2026-12-14 实测）。0.8.7 不新增输入格式（八类输入不变）；`facet.lock.json` 是独立基线格式，不进入输入适配器。 | `parse/`、`audit/`；README §输入适配器 |
| **改写（翻译 / 改名 / 移章）** | 能力身份来自标题里的显式 ID 或规范结构本身，标题文字、章节顺序、语言变化都不改变身份；**不做**文本相似度或模糊匹配，因此「写得像」不等于「是同一项」。 | `audit/` 身份规则；README §稳定主题身份 |
| **删除检测** | 只报能力 ID 级别的 `missing` / `duplicate` / `orphan`；**不判断**语义等价、契约兼容或变更影响面，也不给「这项删除是否危险」的结论。 | `audit/` 比较内核；README §比较与治理 |
| **备份与恢复（基线）** | 基线（baseline）有两种形态：旧文本基线是一组已接受的能力 ID，用它抑制人工确认的差异，并保留完整原始报告；不再对应任何问题的抑制条目按过期处理、以退出码 `2` 拒绝（语义不变）。基线锁文件 `facet.lock.json`（`moon-facet lock` 生成）把 source 清单记录为稳定排序、UTF-8 无 BOM、无时间戳/机器路径的 JSON（`lockfileVersion`、`hashAlgorithmVersion: fnv1a-64-v1`（64 位 FNV-1a 内容指纹，哈希前忽略 CR 使 LF/CRLF 检出同一指纹，非密码学强度）、`contentHash`、`topics` 的 `id`/逻辑 `source`/可选 `required`）；`--baseline facet.lock.json` 区分 `missing`（基线有目标无，退出码 1）、`added`（目标新增，列出不报错，退出码 0）与 `baseline-drift`（同一 id 来源或必需标记变化，退出码 3），仅用于双输入比较。**不存储**被审计文档的正文，也**不做**跨版本自动回滚或内容恢复。 | `audit/lock.mbt`、`audit/audit.mbt` `apply_baseline`、`audit/lifecycle.mbt`；`cmd/moon-facet/main.mbt`；README §基线锁文件 |
| **CLI** | 八个入口子命令（markdown / inventory / lock / collection / diff / trend / help-snapshot / default），退出码四档：`0` 干净（锁文件基线只允许 `added`）、`1` 有问题（含锁文件基线 `missing`）、`2` 用法/输入错误、文本基线过期或坏锁文件、`3` 锁文件基线 `baseline-drift`（仅 `--baseline facet.lock.json` 路径，旧文本基线不产生）；默认不联网，远程输入须显式 `--remote`。Windows 与 Linux 均入 CI。 | `cmd/moon-facet/main.mbt`、`audit/lock.mbt`；README §CLI 用法 |
| **SARIF 输出** | 输出 SARIF 2.1.0 文档供 code scanning 查看，每条结果带 `ruleId` / `level` / `message.text` / `artifactLocation.uri`；仓库根 `capability-gaps.sarif` 是已入库的确定性自用样例（POSIX 路径、LF），CI `demo` / `windows-cli` / `code-scanning` 重新生成并 `git diff --exit-code` 断言漂移即红；**不是**符合性认定，也不代表对任何标准的一致性。 | 报告渲染；`scripts/check_sarif_report.py`；`capability-gaps.sarif`；README §SARIF 接 GitHub code scanning |
| **跨版本能力演进（baseline → diff → trend）** | 对同一仓库两个真实 git tag 的能力文档快照（`git show <tag>:<path>` 只读，不 checkout、不改外部仓）抽取稳定 ID 能力清单并做 baseline（`inventory` 自比较）、跨版本 `inventory` / `diff` / `trend` 与 SARIF；旧版为必需、新版为目标，新增能力表现为相对旧基线的 `orphan`、移除能力表现为 `missing`；**不判断**能力语义等价或版本号大小，只按稳定 ID 集合报告差异。 | `scripts/check_capability_evolution.py`；`audit/lifecycle.mbt`、`audit/trend.mbt`；`docs/evidence/2026-12-16-capability-evolution/`；README §跨版本能力演进（baseline → diff → trend） |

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
| 待补（实现缺口） | **0** | 25 项无一能靠补实现消除；已知的实现边界（`allOf` 展开）已在 1.1 列为永久非目标。范围级实现缺口 0 项：0.6.0 关掉路径段字符集与 AsyncAPI 段内参数两项，wasm-gc 改列为上游限制，见 1.5 |
| 待补（证据缺口） | **0** | 25 项全部有本机可复现的实测输出，缺的不是证据 |
| 合计 | **25** | 14 缺失 + 11 孤立 |

**为什么后两类为 0，不是漏填**：这 25 项是两份**不同的**示例规范之间的能力差异，不是本库的待办。把它们记成「待补」会变成「把 petstore 的 `DELETE` 补上」这类没有意义的工作。本库真实的待补项在 1.5（0 项待补；剩下的是上游限制与永久边界）。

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
| schema 深度实测覆盖面（14 MB 归档 + 第三方 3.1 + Petstore） | 已实测（原证据缺口关闭） | GitHub REST 14 MB：`25825/25894`、缺 69、孤立 25、退出码 1、单样本 1,458.44 s、峰值 156.8 MiB（69+25 项全部是 2022→2026 的真实 schema 变更）。第三方 OpenAPI 3.1：Discord 自比较 `3060/3060`（13.97 s、21.9 MiB）、OpenAI 自比较 `8059/8059`（110.53 s、63.1 MiB），退出码均 0。Petstore：26 项里覆盖 12 项。日志：[`docs/evidence/2026-12-14-schema-depth-third-party/`](./evidence/2026-12-14-schema-depth-third-party/)、[`docs/evidence/2026-12-14-path-segment-charset/`](./evidence/2026-12-14-path-segment-charset/)；14 MB 的命令与耗时见 `docs/ROADMAP.md` §第十三轮 |
| 第三方 AsyncAPI 2.6 语料 | 已实测（原证据缺口关闭） | `asyncapi/spec` v2.6.0（`1824379`）的 `slack-rtm.yml` 读出 2 个操作、`streetlights-kafka.yml` 读出 4 个操作，退出码均 0；频道名段内 `{streetlightId}` 以 `%7bstreetlightid%7d` 进入 ID。日志：[`docs/evidence/2026-12-14-asyncapi-inline-params/`](./evidence/2026-12-14-asyncapi-inline-params/) |
| wasm-gc 读取真实 14 MB 归档 | 永久不做（上游限制，非本库缺陷） | core 的 `async/fs` / `async/stdio` 在 `moon.pkg` 里限定 native / wasm，wasm-gc 没有宿主文件 IO，文件模式退出码 2（`read-error: file mode needs host file IO …`）。同一条解析路径在 `--synthetic 14400000 schema` 上三后端计数一致（7,665 项 / 2,555 引用全解析 / 0 失败）；wasm 文件模式正常（1,288 操作、2,337 ms）。宿主注入方案已评估：wasm-gc 无 stdin、Windows 命令行总长上限约 32 KB，无可复现注入路径，本轮不做。证据：[`docs/evidence/2026-12-14-wasm-gc-synthetic/`](./evidence/2026-12-14-wasm-gc-synthetic/) |
| `allOf` / `oneOf` 组合 schema 展开 | 永久不做 | 类型合并会把工具推向 OpenAPI diff；已在 1.1 列为非目标 |
| 参数名 / 状态码归一化 | 永久不做 | 会掩盖真实改名与契约变更；身份模型的设计选择，见 1.3 |

**本节的计数**（共 5 行）：已实测并关闭 2 项；待补 **0** 项；永久边界 3 项（其中 wasm-gc 一项属上游 core 限制、非本库缺陷）。上一轮的 5 项待补（实现 3 + 证据 2）在 0.6.0 全部收掉：两项改实现（路径段字符集、AsyncAPI 段内参数，见 `docs/evidence/2026-12-14-path-segment-charset/` 与 `docs/evidence/2026-12-14-asyncapi-inline-params/`）、三项补实测（14 MB 归档、Discord、OpenAI 的 schema 深度与第三方 AsyncAPI 语料）、wasm-gc 改列为本项的上游限制。
