# moon-facet

[English](./README_EN.md)

格式无关的稳定身份能力清单比较与覆盖治理内核。它通过显式、稳定的 topic ID 比较多份清单：标题改名、翻译或移动不会误报，而必需能力缺失、重复定义、目标侧孤立能力与基线过期会被确定性发现。核心模型不绑定 Markdown，Markdown 标题只是第一个输入适配器；同一套比较内核可用于文档手册、API 能力清单、版本交付清单与 CI 治理。

## 解决什么真实问题

同一项产品能力可能同时出现在中文手册、英文手册、CLI `--help`、OpenAPI/AsyncAPI 规范和版本交付清单中。标题文本会因翻译、改名或章节移动而变化，普通文本比较会误报；只检查单份文档质量又无法回答“要求的能力是否在所有目标中被完整覆盖”。moon-facet 先把不同来源映射成统一、稳定的能力 ID，再确定性报告缺失、重复、孤立和版本趋势，适合作为发布 CI 的能力覆盖门禁。

本项目属于**开发者工具——CI 中的多来源能力清单治理**。它不替代 `MoonDocCheck`/`moondockit` 的文档质量检查，不替代 `moonapi_check`/`oas-auth-diff` 的 OpenAPI 契约语义比较，也不替代 `sarifkit` 的通用 SARIF 构建能力；OpenAPI、Markdown 和 SARIF 在本项目中分别只是输入或输出适配器，独立核心是跨来源稳定身份与覆盖治理。

**真实仓库案例**：本工具已在三个独立的真实 MoonBit 仓库上跑过——`moon-opcua-client` 0.11.0（39 项声明 / 35 项覆盖）、`moon-mqtt` 0.7.15（19 / 18）、`moon-power-flow` 0.6.11（23 / 15），缺口逐条可回溯到各仓文档自己的 `Partial` / `待补` / 后续里程碑标注。步骤、命令与原始输出见 [`docs/CASE_STUDY_THREE_REPOS.md`](./docs/CASE_STUDY_THREE_REPOS.md)（快照日期 2026-12-30，为 0.8.11 时点的历史快照；0.8.12 未刷新三仓数字）。

## 快速演示（一条命令）

仓库自带两份合成手册：`source.md` 声明了 `upgrade` / `backup` / `rollback` / `verify` 四个主题，`target.md` 少了 `rollback`。一条命令即可看出目标手册少声明了哪一项能力：

```sh
moon run cmd/moon-facet --target native -- markdown examples/manuals/source.md examples/manuals/target.md
```

本机实测输出（退出码 `1` 表示发现缺口）：

```text
examples/manuals/source.md -> examples/manuals/target.md: 3/4 topics covered
- missing topic rollback (Roll back a failed migration)
```

这个示例同时覆盖两种关键行为：`backup` 和 `account-security` 即使翻译、改名或移动章节，只要稳定 ID 不变就不会误报；真正删除 `rollback` 后仍会确定性报告缺失，而不是依赖模糊文本相似度猜测。

## 端到端案例：改写不是缺口，删除才是

`examples/corpus/` 是一份自撰语料（原创合成内容，不复制任何第三方文档）：同一份 14 项能力清单写成中文手册、英文手册与一份 JSON 清单，另一份 6 项 API 能力清单写成 OpenAPI 规范，另有一份**不同规范家族**的 AsyncAPI 事件清单（三版）。中英文手册之间**每个标题都翻译过**、**章节顺序与标题层级都不同**；0.5 版手册还改写了两个标题，并删掉了一项真实能力。

一条命令复现（脚本打印的就是下面这些行；`$` 行按 `moon-facet` 形式呈现命令）：

```sh
python scripts/check_e2e_corpus.py
```

本机实测输出，原样摘录（含退出码）：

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

七段结果各说明一件事：

1. 翻译、改名、移章、改层级之后仍然 `14/14`、退出码 `0`——**没有误报**，因为对应关系来自标题末尾的稳定 ID，不是文本相似度。
2. 0.5 版删掉 `restore-point` 后 `13/14`、退出码 `1`，报告点名能力 ID 与所属文档；同一版里改写过标题的 `manual-restore` 不出现在报告里。
3. 中文 TSV 必需清单对 YAML 规范是 `6/6`、退出码 `0`——跨格式落在同一套能力 ID 上（YAML 走与 JSON 相同的归一化管线）。
4. 0.5 规范删掉 `POST /backups/{backup_id}/restore` 后 `5/6`、退出码 `1`，点名 `post-backups-param-backup-id-restore`。
5. 同一份清单的 JSON 形式（标题全为中文）对 TSV 是 `14/14`、退出码 `0`——换格式不是换能力。
6. 第三份语料换成**另一个规范家族**（AsyncAPI 2.6 的 `channels` + `subscribe`/`publish`）：2026-05 版把每条 summary 翻成中文并重排频道，`4/4`、退出码 `0`——规范家族、频道顺序与措辞都变了，能力面没变。
7. 2026-06 版把结算订阅并入订单频道说明（不再单独声明），`3/4`、退出码 `1`，点名 `subscribe-orders-settled`；同一版改写过的库存 summary 不出现在报告里。

**为什么已有工具替代不了它**：`MoonDocCheck` / `moondockit` 判断单份文档写得好不好，`moonapi_check` / `oas-auth-diff` 比较同一份规范的契约语义差异，`sarifkit` 负责把结果构造成 SARIF。它们都不回答上面第一段那个问题——「同一项能力，在换语言、换格式、换版本之后是否还在」。那两份手册的文字几乎完全不同，能力却一一对应；这正是文本比较会全量误报、单文档检查完全看不见的区间。

## 支持的规范与其边界

> 完整范围定义与缺口三分见 [`docs/COMPLIANCE.md`](./docs/COMPLIANCE.md)；本节只列对外可见的边界摘要。

「支持某个规范」在本仓只有一个定义：**能把该规范的文档读成能力清单，并据此做覆盖治理**。它不代表对规范化规则做一致性或符合性校验，也不代表读取该规范的全部结构。判定分两层，两层都写在这里，其他章节只引用、不另起口径：

1. **可读性**——解析器接受哪些入口、哪些结构不进能力面、哪些结构被拒绝。不进能力面的不读也不报错（下文逐个点名）；被拒绝的一律失败关闭，不静默跳过。
2. **覆盖度**——在固定基准语料上给出分子/分母，并注明比较类型。不同语料的覆盖率不可互相换算，也不能当成「支持度」。

| 来源 | 基准来源（固定 commit / 许可证） | 语料规模 | 覆盖分子/分母（比较类型） | 未覆盖项去向 |
| --- | --- | --- | --- | --- |
| OpenAPI 3.0.3（GitHub REST 归档） | `github/rest-api-description` `b92256ce46b5b43d8b43e016c9a8158167a23b0a`，MIT | 每份 1288 个操作；`$ref` 10943 / 10939，全部解析成功；14,475,939 / 14,435,915 字节；schema 深度展开后必需侧 25,894 项 | 操作级 1288/1288（2022-11-28 为必需、2026-03-10 为目标，退出码 0）；**schema 深度 25,825/25,894**（缺 69、孤立 25，退出码 1） | 操作级无缺项；schema 深度剩余 69 + 25 项全部是 2022→2026 的真实 schema 变更（响应/请求体字段与状态码增删），逐类与耗时见 [`docs/COMPLIANCE.md`](./docs/COMPLIANCE.md) §1.5；`paths` 与操作之外的结构不进能力面（见 §当前边界） |
| OpenAPI 3.0.0 示例（OAI Petstore） | `e2a7747e4483544babff9210c1ac98e8ff667fae`；文件内声明：`petstore.json` MIT、`petstore-expanded.json` Apache 2.0 | `petstore-expanded` 26 项、`petstore` 23 项（`--spec-depth schema`）；4,140 / 7,359 字节 | 自比较 26/26 与 23/23；expanded 为必需、petstore 为目标：26 项中覆盖 12 项；操作级 2/4 | 缺 14 项、孤立 11 项，逐条列在 [`docs/规范覆盖缺口.md`](./docs/规范覆盖缺口.md)，每项标注成因（两份示例的差异，或适配器不展开 `allOf`） |
| AsyncAPI 2.6.0（自撰事件语料） | `examples/corpus/events-2026-04/05/06.yaml`（本项目原创） | 4 个频道操作 | 4/4（2026-05，翻译 + 重排频道，退出码 0）；3/4（2026-06，删掉一个订阅，退出码 1） | 1 项 `subscribe-orders-settled`，由 `scripts/check_e2e_corpus.py` 第 7 段点名 |
| AsciiDoc 标题与属性行子集（自撰语料） | `examples/corpus/adoc/handbook-v0.8.6.adoc`（本项目原创） | 7 个标题能力（`=` 层级 1–6）+ 属性行 | 7/7（`inventory`，退出码 0） | 只解析标题与属性行：列表/块/宏等按正文处理，不猜语义；**不称完整支持 AsciiDoc** |

因此本仓的准确说法是「**支持 OpenAPI 3.0 / 3.1 的可读子集**」（实测基线 3.0.0、3.0.3、3.1.0，修订号与官方地址见 [`docs/COMPLIANCE.md`](./docs/COMPLIANCE.md)）：把 `paths` 下的每个操作映射为能力 ID，`--spec-depth schema` 再往下取参数、请求体顶层字段、响应与响应顶层字段，并解引用本地同文档与相对路径 `$ref`。以 OAI Petstore（commit `e2a7747`）为基准时，`petstore-expanded` 的 26 项能力在 `petstore` 中覆盖 12 项，即 12/26 = 46.2%——这个数字只在本节定义一次，其他文档引用本节而不另起口径；它衡量的是两份示例规范之间的能力差异，不是解析失败率，也不是适配器的能力上限。

不进能力面、也不报错的入口：`webhooks`、`callbacks`、`links`、`components` 内部结构（`--spec-depth schema` 只取参数、请求体顶层字段、响应与响应顶层字段）、`allOf`/`oneOf` 组合展开——适配器只读 `paths`/`channels`，其余顶层键既不读也不报错。2026-12-13 实测：一份带 `webhooks` 与 `components.schemas` 的 3.1 文档自比较得 1/1（schema 深度 2/2）、退出码 0。

失败关闭的入口（有稳定错误码，不静默跳过）：YAML 锚点/别名、标签、复杂键、多文档与重复键；路径项/频道项与操作节点上的未知键；非法 JSON；缺 `paths`/`channels`；重复 `operationId`；非法路径模板；失败的 `$ref` 解析。

AsyncAPI 用同一个模板：`channels` 下的 `subscribe`/`publish` 映射为操作级能力；2026-04 → 2026-05 标题全译、频道重排后仍是 4/4，2026-06 合并掉一个结算订阅后是 3/4 并点名缺的那一项。

## 已实现能力

### 稳定主题身份

在 Markdown 标题末尾标注主题 ID：

```markdown
# Account security {#account-security}
## Backup {#backup}
```

另一份手册可以改名、翻译或移动位置，只要保留相同 ID 就视为已覆盖：

```markdown
## 备份与恢复 {#backup}
# 账户安全设置 {#account-security}
```

普通标题不会被猜测为主题 ID，工具不用标题相似度冒充确定性对应关系。

### 输入适配器

- **Markdown**：解析 ATX 标题中的 `{#topic-id}` 标注，严格模式拒绝格式错误的标注。
- **reStructuredText（`.rst`，`--format rst`）**：支持标题子集、过渡块（transition）、字段列表（field list）与版本指令（versionadded / versionchanged / deprecated）。标题子集——underline-only（`Title` 下接全 `=` / `-` / `~` / `^` / `"` 装饰线）与 overline+underline（上下同字符装饰线夹住标题，优先于单下划线）；`=` 1 级、`-` 2 级、`~` 3 级、`^` 4 级、`"` 5 级（`=`/`-` 与 Markdown 的 1/2 级编号一致）；标题与装饰线必须顶格，装饰线长度不得少于标题字符数，空标题不算标题，其他标题装饰字符（如 `*`）不在子集内、缩进的 literal block 标题示例忽略。过渡块按 docutils 规范识别：顶格、4 个及以上同一可打印 ASCII 标点字符组成的行，前后必须有空行，且不得位于节/文档开头或结尾、不得与另一过渡块相邻；合法过渡块是结构而非正文（不计入节字数、也不作为标题），不满足条件的标点行退回普通正文。字段列表（field list）按 docutils §2.5.5 解析：顶层 `:字段名: 值`，字段名可含空格（`\` 转义）、空字段体允许、字段体可续行缩进且空行后的缩进段落仍属于同一字段体；字段列表在文档开头或空行后的块边界开始（紧随段落行不开启新列表，未缩进行不归属字段体），由 `parse_rst_field_lists` 提供，不影响标题与稳定 ID 抽取。版本指令按 reStructuredText 指令语法解析：`.. 指令名:: 版本 [说明]` 加可选缩进内容块（多段保留，不作正文标题），作用于紧随其后（可隔空行）的下一个标题；找不到归属标题的指令进入 `parse_rst_version_directives` 的未归属记录，不静默丢弃。版本信息以可选 `since` / `changed` / `deprecated` 字段挂到能力行：TSV manifest 可选第 3–5 列与 JSON 能力清单可选同名字段均可填写；`inventory` 的文本/JSON 输出仅在标注存在时追加 `+ version ... since=...` 文本行或 `"topics":[{... "since":...}]` 字段，旧的无标注输出形状保持不变。其他指令/角色/选项列表等正文结构不解析。稳定 ID 复用与 Markdown 完全相同的 `{#topic-id}` 标注归一化（`audit/` 的 `split_topic_annotation` 与 ID 字符集），不从标题文本推断身份；`.rst` 扩展名自动识别，`--format markdown|rst|adoc` 可显式覆盖（现有 Markdown 行为不变）。
- **AsciiDoc（`.adoc`，`--format adoc`）**：只支持标题与属性行子集（依据 Asciidoctor 文档 `Section Titles and Levels`、`Attribute Entries`、`Valid user-defined names`）——顶格 N 个 `=`（1–6 个，数量即本仓 level，`=`→1 级；Asciidoctor 本身把 `=` 视为文档标题 level 0、`==`–`======` 为 1–5 级章节，本仓为与 Markdown/RST 共用 1–6 级口径按 `=` 数量映射）后接空格与标题文字；`=` 后无空格、空标题、缩进或 7 个及以上 `=` 不算标题。顶格属性行 `:name: value` 或 `:name:` 识别后跳过，不计正文、不当标题；name 至少 1 字符、以字母/数字/下划线开头，只含字母/数字/下划线/连字符，不含空格与点；值须以至少一个空格与结束冒号分隔或留空；其他 AsciiDoc 结构（列表、块、宏等）一律按正文处理，不猜语义。稳定 ID 复用与 Markdown 相同的 `{#topic-id}` 标注归一化；`.adoc` 扩展名自动识别，`--format markdown|rst|adoc` 可显式覆盖。**不称完整支持 AsciiDoc**。
- **TSV manifest**：每行 `id<TAB>title`，可选第 3–5 列 `since` / `changed` / `deprecated`（空单元视为未标注）；忽略空行与 `#` 注释，拒绝空字段、非法 ID、少于 2 列或超过 5 列的错误。
- **JSON 能力清单**：解析 `{"capabilities":[{"id":"...","title":"..."}]}`，可选字符串字段 `since` / `changed` / `deprecated`（仅在标注存在时填写）；非法 JSON、缺字段、类型错误与非法 ID 失败关闭。
- **YAML 规范 / YAML 能力清单**：先把 YAML 读成 `@json.Json`，再交给与 JSON **同一个**形状分派（有 `paths`/`channels` 走规范适配器，否则按能力清单读），所以身份规则、`$ref` 解析与错误码只有一份，没有第二条旁路。支持块映射与块序列、普通/单引号/双引号标量、流式集合（`[]`、`{}`，可嵌套）、`|`/`>` 块标量与 chomp 指示符、注释，以及 `---`/`...` 文档标记；制表符缩进、锚点与别名（`&a`/`*a`）、标签（`!!str`）、复杂键（`? `）、第二个文档与重复键一律失败关闭，不做猜测。
- **Markdown / reStructuredText / AsciiDoc 手册作为目标**：`inventory` / `collection` / `diff` / `trend` 的 `.md` / `.rst` / `.adoc` 目标按标题标注抽成能力列表（严格校验：标注写坏就失败；`--format` 可覆盖扩展名推断），于是「必需清单 vs 多语言手册」能在一张表里比较，不必先转成 TSV。
- **OpenAPI 3.0/3.1 与 AsyncAPI 2.x 的可读子集**（能读什么、覆盖率多少见 §支持的规范与其边界）：从 `paths` 或 `channels` 提取每个操作，映射为稳定 topic ID（动词 + 归一化路径，参数段 `{user_id}` 记为 `param-user-id`，全小写、连字符连接）；标题取 `summary`，其次 `operationId`，其次 `verb path`。提取前先对路径项与操作节点做本地 `$ref` 解引用：支持同文档 `#/components/...`、`#/paths/...`、`#/definitions/...` 与相对路径跨文件引用（`./common.json#/...`、`../common/schemas.json#/...`，文件由调用方提供的加载器读取）；`http(s)://` 绝对引用不做相对路径拼接，整段 URL 交给注入的加载器（`remote/` 包按预取文档 + 失败降级的方式提供）。路径项/频道项自带的**结构性键**（`description`、`summary`、path 级 `parameters`、`servers`、`bindings`、`deprecated`）会被跳过而不是当作未知动词，所以带频道描述的 AsyncAPI 文档可直接读；其他未知键、非法 JSON、缺 `paths`/`channels`、重复 `operationId`、非法路径模板、非对象节点与失败的 `$ref` 解析全部失败关闭；不引入第三方规范解析器。

- **参数/字段级视图（`--spec-depth schema`）**：在操作之上再产出参数（`<op>.param.<name>`）、请求体顶层字段（`<op>.body.<field>`）、响应（`<op>.response.<status>`）与响应顶层字段的能力项，**仍以能力 ID 为单位输出**。ID 不含类型，类型只进标题：类型变化不是能力消失，也不做类型等价判断（否则就滑向 OpenAPI diff 了）。
- **多文件规范目录（`--ref-dir DIR`）**：启动时把目录内全部 JSON/YAML 文档一次读入（上限 4096），相对 `$ref` 由查表解析；指向目录外的引用仍 `ref-missing` 失败关闭。`examples/specs/` 是常驻夹具。

### `$ref` 解析错误码

| 错误码 | 含义 | 触发条件 |
| --- | --- | --- |
| `ref-cycle` | 引用链回到已访问目标，存在循环引用 | 沿 `$ref` 解析时命中当前解析栈中的同一文档片段，返回错误而不是无限递归 |
| `ref-missing` | 引用目标不存在，或加载器读不到被引用文件 | JSON Pointer 段在对象上缺键、数组下标越界（如 `#/tags/9`），或跨文件/远程加载返回读取失败；远程失败在消息内带 `remote-unreachable` / `remote-timeout` / `remote-bad-status` / `remote-oversized` / `remote-bad-json` / `remote-unsupported-scheme` / `remote-too-many-redirects` / `remote-private-address` 明细标签，稳定错误码仍是 `ref-missing` |
| `ref-invalid` | 引用或指针格式非法 | `$ref` 不是字符串、指针停在标量上，或数组段不是合法下标（非数字、负数 `-1`、前导零 `01`、追加标记 `-`） |

数组下标按 RFC 6901 处理：非负整数（含 `0`）选中该元素，越界记 `ref-missing`，非数字段/负数/前导零/`-`/溢出 Int32 的超长下标记 `ref-invalid`，不静默跳过。对象空键和尾随空成员片段按 RFC 6901 保留；非空 fragment 未以 `/` 起始时记 `ref-invalid`。

### 远程 `$ref`（`remote/` 包）

`remote/` 为解析器提供可选的 `http(s)` 文档预取：扫描规范字面 `$ref` 中的远程 URL，同一 URL 在一次审计内只抓一次；每篇文档带超时、响应字节上限、非 2xx、非法 JSON 与不可达降级，失败返回带 `remote-*` 明细标签的 `Result` 而不是静默跳过；预取结果通过组合加载器交回同步解析内核。响应体按 chunk 分块累积，每读完一块就核对累计字节，超限立即关闭连接、不再读取剩余体，驻留内存不超过 `max_bytes` 加一个在途 chunk。重定向对 `301/302/303/307/308` 且带 `Location` 的响应做最小跟随：相对路径按当前 URL 解析为绝对，只允许 `http`/`https`，最多跟随 3 跳，重复访问同一 URL（环）直接中止；整段链条共用同一个超时预算，不在跳间重置计时，每跳响应体仍受 `max_bytes` 分块上限约束。超限/超跳/环分别记 `remote-oversized` / `remote-too-many-redirects`。传输只复用工具链自带的 `moonbitlang/core/async/http`（Apache-2.0），未引入第三方 HTTP 库；该包编译到 native / wasm / js，不含 wasm-gc。

对不完全可信的输入应优先调用 `fetch_json_pinned`（native / wasm）。它在 `fetch_json_public` 的字面策略之上再加一层**解析后地址固定**：用 `@socket.Addr::resolve` 解析一次，把解析结果本身对照公网地址策略复核，然后直接连这个已校验的 IP 字面量，不再发生第二次解析——校验过的地址就是连上的地址，DNS 重绑定的时间窗因此关闭。被拒的解析结果记 `remote-private-address`，与普通传输失败区分。HTTPS 的 SNI 与证书主机名仍按 URL 里的原主机名校验，固定下来的 IP 只是传输目的地。

`fetch_json_public` 只看 URL **文本**：它在初始 URL 和每次重定向前拒绝 `localhost`、含用户信息的 authority，以及 IPv4 回环/私网/链路本地/CGNAT/文档段/基准测试段/未指定/组播范围和 IPv6 `::`/`::1` 字面地址，返回 `remote-private-address`。这是 fail-fast 基线，一个解析到私网的域名仍能通过它。

重定向策略是显式参数 `redirects~ : RedirectPolicy`：`Follow`（默认，最多 3 跳）或 `NoFollow`（任何 3xx 直接记 `remote-bad-status`，连 `Location` 都不读）。需要在传输层注入自己的地址策略时，用 `fetch_text_with_dialer(url, dialer~)`；`pinned_tunnel` 就是随包提供的那个拨号器。`fetch_text_pinned` 是 `fetch_json_pinned` 的原文体版本，供 Markdown / TSV 这类非 JSON 文档使用。

**js 后端没有地址固定入口**：core 的 js 后端把整次交换交给宿主运行时，DNS 与 socket 都不在包内，`@socket` 在 js 上也没有类型。因此 `pinned_tunnel` / `fetch_json_pinned` / `fetch_text_pinned` 在 js 上**不导出**（编译期即缺失），而不是降级成只查字面量的假防护。

**固定单一地址的代价**：`Tcp::connect_to_host` 原本会做 Happy-Eyeballs 并行回退，固定一个地址就没有回退了。这里刻意不重试——重试别的地址正是要避免的行为。本机实测 `raw.githubusercontent.com` 的 4 个 AAAA 中有 2 个（`2606:50c0:8001::154`、`2606:50c0:8003::154`）6 秒超时不可达，4 个 A 全部连通（84–1108 ms），因此解析时用 `FavorV4`（无 A 记录时仍回落到 IPv6）。首选地址本身不可达时，结果是超时，不是改连未校验的地址。

#### 认证头、代理与信任根：接进同一条抓取管线，边界各自写清

三项能力都接到同一处 `run_fetch`：超时预算、字节上限、重定向处理与 `remote-*` 分类只有一份实现，差别只在「怎么开 socket」。所以它们没有新写一套边界，而是各自继承哪几条既有防线，能说清、也各自留了缺口：

| 入口 | 字面地址策略 | 解析后地址固定 | 认证头 | 安全边界（含缺口） |
| --- | --- | --- | --- | --- |
| `fetch_json` / `fetch_text` | 不看 | 不做 | 可带 | 给可信 URL 用；不可信输入不要用它 |
| `fetch_json_public` | 看（首请求 + 每次重定向） | 不做 | 可带 | **只看 URL 文本**：解析到私网的域名仍能通过，是 fail-fast 基线不是闭环 |
| `fetch_json_pinned` / `fetch_text_pinned` | 看 | **做**（native / wasm） | 可带 | 解析一次、校验同一答案、连同一地址：重绑定窗口关闭 |
| `fetch_json_via_proxy` / `fetch_text_with_transport(proxy=…)` | 看 | **不做** | 可带 | **缺口：经代理时 DNS 重绑定不闭环**——socket 由代理打开，被连的地址是代理的选择，本包只能校验 URL 字面；代理服务器本身的地址也不受本包策略约束；js 无此入口 |
| `fetch_json_trusted` / `fetch_text_with_transport(trust=…)` | 看（默认开） | 不做 | 可带 | 只换 TLS 信任根，主机名与有效期仍校验；可用 `pinned_tunnel` 自行叠加，或接受这条未闭环的缺口 |
| js 后端全部入口 | 看（字面） | **无** | 可带 | DNS 与 socket 都在宿主运行时，入口缺失而不是降级伪装 |

凭据规则是跨入口统一的：**只发给首个 URL 的同源跳**（scheme + authority 相同），跨源重定向丢头，不把 token 转给第二个源；头名必须是 HTTP token、值不得含 CR/LF，否则 `remote-bad-header` 失败而非静默清洗。

**实测范围**：本机在 native / wasm 上用进程内最小 HTTP 服务托管两份互链小 JSON Schema 跑通真实抓取与递归预取，并覆盖 404、非法 JSON、超限响应与不可达降级；js 仅跑纯单元用例。公网探针在 `examples/remote-probe`（`moon run examples/remote-probe --target native|wasm|js`，访问公网与本机回环，CI 不执行），下列公网结果为 2026-12-08 native 本机实测，受控证书端点与地址固定结果见后文 2026-12-09 三后端复测。本地受控 TLS 材料由 `examples/remote-probe/local-certs/` 下的 Python 脚本生成（`cryptography` 51.0.1，本机无 openssl CLI），私钥不入库。

#### 公网远程实测结果（native，2026-12-08）

| 端点 | 场景 | 公开资源大小 | 我方归类 | 结论 |
| --- | --- | --- | --- | --- |
| `https://jsonplaceholder.typicode.com/todos/1` | 合法证书 HTTPS + 200 JSON | 83 字节（Content-Length），解析后 66 字符 | `OK` | **通过**：TLS 握手成功，系统根证书链通过 |
| `https://jsonplaceholder.typicode.com/todos/999999` | 404 | 空体 | `remote-bad-status` HTTP 404 | **通过**：非 2xx 归类正确 |
| `http://api.github.com` | 301 跳转 `https://api.github.com/`，1 跳后最终 200 | 跟随后 2262 字符 JSON | `OK` | **通过**：读取 `Location` 并二次请求，跟随 1 跳后解析最终 200 JSON |
| `http://jsonplaceholder.typicode.com/todos/1` | 明文 HTTP + 200 JSON | 83 字节 | `OK` | **通过**：http scheme 直连 |
| `https://raw.githubusercontent.com/github/rest-api-description/main/descriptions/ghes-3.16/ghes-3.16.json` | 约 10.32 MiB 大响应 | 10,824,159 字节（本机 GET 实测 779 ms 下完） | 边读边判改造后复测 5 次：1 次 `remote-oversized`（4185 ms，命中 1 MiB 上限即中止）；2 次 `remote-unreachable`（`TransportError`，socket 信号量超时）；2 次 `remote-timeout`（30s 预算） | **超限分支已在公网大响应上实测到 `remote-oversized`**；其余几次是本机到 raw.githubusercontent 的传输波动先于超限触发，不是整包读入内存 |

#### 本地受控证书实测（native / Windows Schannel，2026-12-08）

本地 `127.0.0.1` 受控端点分两组。A 组走 `remote.fetch_json`（包内默认 `SystemRoot`）；B 组探针直连 core 客户端，用 `CustomPemFile` 显式信任测试 CA，把「链受信之后主机名与有效期是否仍校验」单独隔离出来。两组都没有使用 `NoVerification`，也没有跳过主机名校验。

**A 组：`fetch_json`，默认系统根校验**

| 本地端点 | 证书场景 | 我方归类 | 结论 |
| --- | --- | --- | --- |
| `https://127.0.0.1:18441/ok` | 测试 CA 签发，SAN 含 `127.0.0.1`/`localhost`，有效期正常 | `remote-unreachable`：链由不受信机构签发 | **拒绝**：私有根不在系统根，链校验生效 |
| `https://127.0.0.1:18442/ok` | 自签名自用，SAN 含 `127.0.0.1`，有效期正常 | `remote-unreachable`：链由不受信机构签发 | **拒绝**：自签根不受信 |
| `https://127.0.0.1:18443/ok` | 测试 CA 签发，SAN 只有 `localhost`（不含 IP） | `remote-unreachable`：链由不受信机构签发 | **拒绝**；链阶段先于主机名检查报错，主机名不符在 B 组隔离验证 |
| `https://127.0.0.1:18444/ok` | 测试 CA 签发，SAN 含 `127.0.0.1`，有效期已过 | `remote-unreachable`：链由不受信机构签发 | **拒绝**；链阶段先于有效期报错，过期在 B 组隔离验证 |
| `http://127.0.0.1:18080/ok` | 明文 HTTP 200 | `OK`（解析后 37 字符） | **通过** |
| `http://127.0.0.1:18080/500` | 本地合成 500 | `remote-bad-status` HTTP 500 | **通过**：500 与 404 同走 non-2xx 分支，归类正确 |

**B 组：直连 core，`CustomPemFile` 信任测试 CA**

| 本地端点 | 证书场景 | 结果 | 结论 |
| --- | --- | --- | --- |
| `https://127.0.0.1:18441/ok` | 测试 CA 签发，SAN 含 `127.0.0.1`，有效期正常 | `OK`，HTTP 200，42 字节 | **通过**：链受信且 SAN 匹配，握手成功 |
| `https://127.0.0.1:18442/ok` | 自签名自用，非测试 CA | `TlsError`：链终止于不受信根 | **拒绝**：自签根不是已信任的测试 CA |
| `https://127.0.0.1:18443/ok` | SAN 只有 `localhost`，按 `127.0.0.1` 连接 | `TlsError`：证书 CN 名与传入值不匹配 | **拒绝**：链受信前提下主机名校验生效 |
| `https://127.0.0.1:18444/ok` | 有效期已过 | `TlsError`：证书不在有效期内 | **拒绝**：链受信前提下有效期校验生效 |

> B 组错误是 core 抛出的原始 `TlsError`；包内 `fetch_json` 把连接/TLS 失败统一包成 `remote-unreachable`（见 A 组）。`fetch_json` 本身不暴露信任根或自定义 CA 入口，B 组是探针直连 core 的取证，不代表包 API 已支持自定义根。

#### 三后端复测（2026-12-09，本机 Windows）

同一套本地受控端点在 native / wasm / js 上各跑一次，补齐此前「wasm/js 未跑受控证书端点」的缺口。

| 组 | native | wasm | js |
| --- | --- | --- | --- |
| A 组 4 个 HTTPS 受控端点（18441–18444） | 4/4 `remote-unreachable`（Schannel 链不受信） | 4/4 `remote-unreachable`（错误文本为 `SChannel status 0x80090325`） | 4/4 `remote-unreachable`（`JsError: "TypeError: fetch failed"`） |
| A 组明文 18080 `/ok` `/500` | 200 / `remote-bad-status` | 200 / `remote-bad-status` | 200 / `remote-bad-status` |
| B 组 `CustomPemFile` 正向（18441） | `OK` 200，42 字节 | `OK` 200，42 字节 | **不可执行**：core 的 `trust` 参数在 JS 后端被标注不支持 |
| B 组自签根 / 主机名不符 / 过期 | 3/3 `TlsError` 分别拒绝 | 3/3 `TlsError` 分别拒绝 | 同上，不可执行 |
| C 组公网 10.32 MiB 大响应 | 本轮 `remote-unreachable`（socket 信号量超时，19455 ms） | **`remote-oversized`，2275 ms**（两次复测均命中） | 本轮 `remote-timeout`（30 s 预算） |

wasm 的错误文本显示本机 wasm 后端同样走 Schannel，而不是此前文档假设的 OpenSSL；这里只记录实测到的错误来源，不对后端实现下更强的断言。js 的负路径已经跑到（四个端点全部失败关闭），缺的是**正向对照**——包内无法注入测试 CA，这是宿主运行时的边界，不是本包可修的缺口。

#### 地址固定与重定向开关实测（2026-12-09，native 与 wasm 结果一致）

| 场景 | 调用 | 结果 | 结论 |
| --- | --- | --- | --- |
| 公网 HTTPS 正向 | `fetch_json_pinned("https://jsonplaceholder.typicode.com/todos/1")` | `OK`，解析后 66 字符 | **通过**：解析→校验→固定→按原主机名做 TLS，整条链在真实公网成立 |
| 公网重定向正向 | `fetch_json_pinned("http://api.github.com")` | `OK`，2262 字符 | **通过**：1 跳到 `https://api.github.com/`，两跳各自解析并固定 |
| 不跟随开关 | 同上，`redirects=NoFollow` | `remote-bad-status: … HTTP 301 (redirects disabled)` | **通过**：显式拒绝被牵到第二个源 |
| 名字门 | `fetch_json_pinned("https://localhost:18441/ok")` | `remote-private-address: localhost` | **拒绝**：字面/名字策略先于建连 |
| **重绑定形状对照** | `fetch_text_with_dialer("http://localhost:18080/ok", dialer=pinned_tunnel)`，关掉字面门 | `remote-private-address: localhost resolved to 127.0.0.1` | **拒绝**：同一个真实可达的本地服务，A 组 `fetch_json` 取到 200（37 字符），这里只剩解析后策略，仍被拒。这就是重绑定防线本身 |
| CLI 公网正向 | `moon-facet inventory <两个 raw.githubusercontent TSV URL> --remote --json` | 3/3 次稳定：`required=3, covered=2`，缺 `export`，退出码 1 | **通过**：与本地文件审计结果一致 |
| CLI 默认不抓取 | 同上但不加 `--remote` | `remote input is disabled by default; pass --remote to fetch …`，退出码 2 | **通过**：默认零网络访问 |

单元测试另覆盖：解析后地址策略的 IPv4/IPv6 判定（含 `::ffff:127.0.0.1` 这类映射地址按内嵌 IPv4 判定）、`pinned_tunnel` 对 `localhost` 抛 `PrivateAddressError`、同一 URL 下普通拨号器成功而固定拨号器被拒的对照、重定向目标被重新判定、`NoFollow` 与 `Follow` 的分支。

#### 能力边界逐项核对

| 能力 | 状态 | 依据 |
| --- | --- | --- |
| 合法证书 TLS 握手 | 通过（native / wasm） | 上表第 1 条与三后端复测 B 组；js 委托宿主 fetch |
| 无效证书拒绝（自签/过期/域名不符） | native / wasm 已实测拒绝；js 负路径已实测、正向对照不可执行 | 三后端复测表：native 与 wasm 的 A/B 两组链不受信、主机名不符、过期均失败；js 四个端点全部 `remote-unreachable`，但 core 的 `trust` 在 JS 后端不支持，无法注入测试 CA 做正向对照；全程未传 `NoVerification`；`fetch_json` 未暴露自定义根入口 |
| DNS 重绑定 / 解析后地址固定 | **通过（native / wasm）** | `pinned_tunnel` 解析一次并连已校验的 IP；重绑定形状对照实验中同一可达服务被拒；js 无此入口（编译期缺失） |
| 重定向策略显式可选 | **通过** | `RedirectPolicy::{Follow, NoFollow}`；`NoFollow` 下 3xx 直接记 `remote-bad-status` 且不读 `Location`；公网与本地各一组用例 |
| 重定向跟随 | 通过（最小实现，3 跳上限 + 环检测） | 跟随 `301/302/303/307/308` 的 `Location`，相对路径按当前 URL 解析，仅允许 http/https；超 3 跳或命中已访问 URL 记 `remote-too-many-redirects`，非 http scheme 记 `remote-unsupported-scheme`；整链共用一个超时预算，每跳仍受 `max_bytes` 分块上限；本地用例覆盖单跳 302、双跳 302→301、超跳、环、`ftp://` 目标；公网 `http://api.github.com` 实测 1 跳到 200 |
| 404 归类 | 通过 | 上表第 2 条 |
| 500 归类 | 通过（本地合成端点） | 上表 A 组末行：`http://127.0.0.1:18080/500` 记 `remote-bad-status` HTTP 500；与 404 同走 non-2xx 分支 |
| 超大响应归类 | 通过（本地用例 + 公网大响应多次命中） | 本地小上限用例覆盖小响应/恰在阈值/超阈值中止；公网 10.32 MiB 资源 2026-12-08 native 命中 1 次，2026-12-09 wasm 两次复测均命中 `remote-oversized`（2275 / 2789 ms）；native 与 js 本轮先受传输波动影响 |
| 大响应内存上限 | **成立（分块边读边判，已隔离测量）** | 按 chunk 增量读，每块核对累计字节，超限立即 `close()` 且不再读剩余体。本机隔离测量（`python scripts/measure_memory.py`，每次一个新进程、取 OS `PeakWorkingSetSize`；基线在 8.0–8.6 MiB 间波动约 ±0.6 MiB，所以看绝对峰值）：接受 256 KiB → 8.36 MiB、1 MiB → 11.38、4 MiB → 23.39、16 MiB → 71.39 MiB；上限 1 MiB 而对端仍要发 16 MiB 或 64 MiB → 8.86 MiB（同一基线量级）。即**驻留由上限与已接受字节决定，不由对端剩余字节决定**；接受体的常数因子实测约 4N（读缓冲增长 + 解码后文本），已如实计入 |
| 认证头（Bearer/Cookie） | **通过（库层 native/wasm/js；CLI native）** | `fetch_*` 系列入口新增 `headers~ : Array[(String, String)]`，配有 `bearer_headers` / `cookie_headers` 构造；名字必须是 HTTP token、值不得含 CR/LF，传输自设的五个头（Host / User-Agent / Accept-Encoding / Content-Length / Transfer-Encoding）直接拒绝，统一 `remote-bad-header`。凭据**只发给首个 URL 的同源跳**，跨源重定向丢头。本机进程内服务实测：带 Bearer 的请求被服务端判定通过；跨源 302 后第二个服务端看到的是空值 |
| HTTP 代理入口 | **通过（native / wasm）** | `fetch_json_via_proxy(url, proxy~)` 与 `fetch_text_with_transport(proxy=…)`，经 core 的 `Proxy::Proxy` 做 `CONNECT` 隧道；js 后端 `Proxy::Proxy` 不存在，入口编译期缺失。实测：同一份可用文档在「代理端口不可达」时失败（`remote-timeout`），直连成功——代理被真的用上而不是被忽略。**代理与地址固定不可叠加**：socket 由代理打开，解析后地址策略无处落地 |
| 自定义信任根 | **通过（native / wasm 入口；TLS 效果按边界记录）** | `fetch_json_trusted(url, trust~)` 与 `fetch_text_with_transport(trust=…)` 接受 `@tls.TrustedRoot`（含 `CustomPemFile`），只替换信任根，主机名与有效期仍校验，每跳经 `ClientConnection` 打开。js 后端 core 标注 `trust` 不支持，入口不导出。本机在明文 http 上跑通该路径（源/目标拆分、请求构造、重定向跟随）；HTTPS 上的根替换效果由 `examples/remote-probe` 用本地受控 CA 取证，需先由脚本生成证书材料 |
| 超时 | 通过（含公网） | 上表第 5 条首轮触发 `remote-timeout` |

CLI 已接入远程输入开关，**默认关闭、默认零网络访问**：`http(s)` 输入路径不加 `--remote` 时直接以退出码 2 拒绝；加了 `--remote` 才走 `fetch_text_pinned`（字面策略 + 解析后地址固定），并附上 `--bearer` / `--cookie` 给出的认证头。`--no-follow` 只在 `--remote` 下有效，单独给出会报错，作用是不跟随重定向；`--bearer` / `--cookie` 同样要求 `--remote`，且在解析参数时就做头校验（非法头当场退出码 2）。远程输入的格式推断按 URL 路径后缀（`.json` / `.yaml` / `.yml` / `.md` / `.tsv`）进行，查询串与 fragment 不参与。代理与自定义信任根目前只开放库入口，未加入 CLI：它们需要额外的信任材料与代理配置，而仓内没有能在 CI 里跑的对应验收，宁可不开放。

```bash
# 默认：拒绝远程输入，不联网
moon-facet inventory https://example.com/required.json ./actual.json
# remote input is disabled by default; pass --remote to fetch …   (exit 2)

# 显式开启：两个公网文档都经解析后地址固定抓取
moon-facet inventory \
  https://raw.githubusercontent.com/Duckweed-yhb/moon-facet/main/examples/manuals/required.topics.tsv \
  https://raw.githubusercontent.com/Duckweed-yhb/moon-facet/main/examples/manuals/delivered.topics.tsv \
  --remote --json

# 开启远程但拒绝被重定向牵引
moon-facet inventory <url> <url> --remote --no-follow
```
- **CLI help 快照**：解析捕获的 `--help` 文本。命令主题 ID 为 `cmd-<command>`，flag 主题 ID 为 `<command>-<flag>`；命令与 flag 名小写、`_` 转 `-`；`<占位符>`、全大写占位词与 `...` 忽略；`--flag|--alt` 按 `|` 展开为多个 flag。空命令名、重复命令、同一命令重复 flag、非法 flag 名、无法识别的裸 token、整份快照无命令全部失败关闭。
- 库 API 可直接传入 `TopicSpec` 数组，对接其他结构化清单。

### 比较与治理

- 单文档对比较：缺失、重复、孤立主题诊断；
- 多文档集合：一份必需清单对多个实现/语言/版本目标，聚合 `covered_in_all` 与 `covered_in_any` 覆盖率，按文档分组报告；
- 基线抑制：人工确认的差异可抑制，原始完整报告保留；不再对应任何问题的条目属于过期抑制，以退出码 2 拒绝；
- 版本生命周期：两次审计之间分类为新增、已解决、仍存在问题，输出覆盖率趋势；仅已解决改进不失败门禁；
- 多基线并排趋势：对多次历史审计记录按主题统计首次出现、最后出现、覆盖次数与逐发布存在曲线，条目按 topic ID 确定性排序，输出文本、JSON 与 SARIF 2.1.0；趋势 SARIF 同时携带 missing、duplicate、orphan 三类结果，按 topic ID 升序、发布下标升序稳定排序；
- 报告格式：文本、JSON、SARIF 2.1.0（`2.1.0` 是格式版本，不是符合性认定，定位见 §SARIF 接 GitHub code scanning）；所有集合输出按类别、topic ID、所属分组确定性排序。

### 基线锁文件

- `moon-facet lock <source> [--out FILE]` 把当前 source 清单归一化为稳定排序、UTF-8 无 BOM 的 `facet.lock.json`（默认写入当前目录，可用 `--out` 覆盖）：顶层字段 `lockfileVersion`（1）、`hashAlgorithmVersion`（`fnv1a-64-v1`，对源文件内容按 UTF-8 字节计算的 64 位 FNV-1a 指纹（哈希前忽略 CR，使 LF/CRLF 检出同一指纹），算法版本显式写入锁文件）、`contentHash` 与 `topics`；每条 topic 记录稳定 `id`、归一化逻辑 `source`（仅输入文件基名，不含机器路径/目录/盘符）与可选 `required` 标记。锁文件不含时间戳、机器路径与随机序，同一输入两次生成字节完全一致（白盒断言）。
- `--baseline facet.lock.json`（按 `.lock.json` 后缀或 JSON 对象内容识别）把比较切换为锁文件基线模式，区分三类结果：`missing`（基线有、目标无，退出码 `1`）、`added`（目标新增，列出但不报错，退出码 `0`）、`baseline-drift`（同一 id 的来源或必需标记相对当前 source 清单改变，独立退出码 `3`；与 `missing` 同时出现时返回 `3` 并在报告中同时列出）；输出文本、JSON（`kind=facet-lock-comparison`）与 SARIF 2.1.0。旧文本 baseline（已接受 topic id 列表）语义与退出码完全不变；锁文件基线只用于双输入比较，`collection`/`diff` 使用锁文件基线以退出码 `2` 拒绝。
- 锁文件语料：`examples/corpus/lock/`（`required.topics.tsv`、`facet.lock.json`、干净/新增/缺失目标手册、改名的 `renamed.topics.tsv` 漂移场景）与 `scripts/check_e2e_corpus.py` 第 17 段。

### 跨版本能力演进（baseline → diff → trend）

- 对同一仓库两个真实 git tag 的能力文档快照（`git show <tag>:<path>` 只读，不 checkout、不改外部仓）抽取稳定 ID 能力清单：旧版为必需清单、新版为目标清单；
- 依次运行本仓 CLI：两边各自 baseline（`inventory` 自比较，退出码 0）、跨版本 `inventory`、生命周期 `diff`、多次发布 `trend` 与 `--sarif`（SARIF 2.1.0）；新增能力表现为相对旧基线的 `orphan`，移除能力表现为 `missing`，语义等价不在本能力面内；
- 复用 `audit/` 的比较、生命周期与趋势内核（不新增第二套比较逻辑）；离线脚本 `scripts/check_capability_evolution.py` 把仓库路径、tag 对、文档路径参数化，顶层默认表覆盖三个真实仓，外部仓库路径不存在时打印 `SKIP` 并以退出码 0 结束，生成的 JSON/SARIF 立即可解析校验（SARIF 版本 `2.1.0`）；
- 2026-12-16 真实版本对证据在 [`docs/evidence/2026-12-16-capability-evolution/`](./docs/evidence/2026-12-16-capability-evolution/README.md)：`moon-opcua-client` `v0.8.0`→`v0.9.0`（34→35，新增 1 项，退出码 1）、`moon-mqtt` `v0.7.3`→`v0.7.4`（5→6，新增 1 项，退出码 1）、`moon-power-flow` `v0.5.0`→`v0.6.0`（13→13，该版本对无能力差异，退出码 0，README 给两版并排）。

## 安装

从源码构建：

```sh
git clone https://github.com/Duckweed-yhb/moon-facet
cd moon-facet
moon test
```

作为依赖接入 MoonBit 项目：

```sh
moon add Duckweed/moon-facet@0.9.0
```

**版本口径（2026-12-31 核实）**：本仓 `moon.mod` 为 `0.9.0`（Mooncakes 注册表 Latest、tag `v0.9.0` 与 `main` 同一提交）；历史版本可用 `moon view Duckweed/moon-facet@<版本号>` 查看（如 `moon view Duckweed/moon-facet@0.8.11`）；注册表已发布 `0.3.0`（2026-12-07）、`0.3.1`、`0.3.2`、`0.4.0`（均 2026-12-09）、`0.5.0`（2026-12-12）、`0.5.1`、`0.5.2`（2026-12-14）、`0.6.0`、`0.6.1`、`0.6.2`、`0.6.3`（2026-12-15）、`0.6.4`、`0.7.0`、`0.8.0`、`0.8.1`（2026-12-16）、`0.8.2`（2026-12-17）、`0.8.3`（2026-12-17）、`0.8.4`（2026-12-18）、`0.8.5`（2026-12-18）、`0.8.6`（2026-12-18）、`0.8.7`（2026-12-18）、`0.8.8`（2026-12-18，仅重新发布，纳入 0.8.7 的 CR 归一化修正）、`0.8.9`（2026-12-19）、`0.8.10`（2026-12-19）、`0.8.11`（2026-12-30）、`0.8.12`（2026-12-31）、`0.8.13`（2026-12-31）与 `0.9.0`（Latest，2026-12-31）。`0.9.0` 仅文档/证据：新增外部公开文档案例（`rust-lang/mdBook` v0.5.4 31/31 + 3 orphan、`rust-lang/book` trpl-v0.3.0 111/111 干净）与 `scripts/check_doc_consistency.py` 并接入 CI，无功能变更；`0.8.13` 仅文档：新增 `参赛资料/README.md` 区分早期材料快照与公开语料评估记录；`0.8.12` 仅文档：`docs/ACCEPTANCE.md` 将旧 CI #46 引用替换为 0.8.11 的 CI #62（run 52771313352 @ 3f2ffb7）与 Code Scanning #32（run 52771313298）并同步 0.8.12，无功能变更；`0.8.11` 仅文档/案例：三仓最新 tag 快照刷新（opcua 0.11.0 39/35、mqtt 0.7.15 19/18、power-flow 0.6.11 23/15，旧快照保留为历史）、opcua 原 5 条 Partial 变化逐条记录、CONTRIBUTION/README/README_EN 文档互链；无功能变更；`0.8.10` 仅文档：案例补 topic ID 来源与 `CONFORMANCE.md` 行对照、新增 `CONTRIBUTING.md` SARIF 漂移维护约定，无功能变更；`0.8.9` 新增真实仓库案例 `docs/CASE_STUDY_THREE_REPOS.md`（三仓声明覆盖实跑、含如何复跑）与仓库自用 SARIF 约定（`capability-gaps.sarif` 纳入版本控制、CI 重新生成并 `git diff --exit-code`），无功能变更；`0.8.7` 新增基线锁文件 `facet.lock.json`（`lock` 子命令生成稳定排序、UTF-8 无 BOM、无时间戳/机器路径的锁文件；`--baseline facet.lock.json` 区分 missing/added/baseline-drift 并新增退出码 3），补 `examples/corpus/lock/` 语料与 e2e 第 17 段；`0.8.6` 新增 AsciiDoc 输入格式标题与属性行子集（`.adoc` / `--format adoc`：`=` 层级 1–6、属性行跳过、其他结构按正文），补 AsciiDoc 语料与 e2e 第 16 段；`0.8.5` 新增 reStructuredText 版本指令（`versionadded` / `versionchanged` / `deprecated`：指令名 + 版本 [说明] + 缩进内容块，作用于下一个标题），TSV/JSON inventory 可选 `since` / `changed` / `deprecated` 字段/列与 `inventory` 输出版本字段，并补版本指令语料与 e2e 第 15 段；`0.8.4` 按 docutils §2.5.5 新增 reStructuredText 字段列表解析（顶层 `:字段名: 值`、字段名可含空格、空字段体允许、字段体续行缩进与空行后缩进第二段）并补字段列表语料与 e2e 第 14 段；`0.8.3` 按 docutils 规范新增 reStructuredText 过渡块（顶格、4 个及以上同一可打印 ASCII 标点、前后空行、非节/文档首尾、不相邻；不计入节字数）并补过渡块语料与 e2e 第 13 段；`0.8.2` 将 reStructuredText 标题子集扩展到 `~`、`^`、`"`（1–5 级）并补季度四维证据索引与日期纠正；`0.8.0` 新增 reStructuredText 标题子集与 `--format rst`（`parse/rst.mbt`、`audit/` 复用同一 `{#topic-id}` 标注归一化；`.rst` 可自动识别且可显式覆盖），新增 `examples/corpus/rst/` 与外部 Sphinx 真实语料回放记录（`docs/evidence/2026-12-16-rst-external/`、`PROVENANCE.md`）；`0.7.0` 新增跨版本能力演进（baseline → diff → trend）离线脚本与三仓真实 tag 证据，未改动 `.mbt`；`0.6.4` 只动文档与验收证据（验收九条逐条复跑记录、对三个真实仓库的外部基线）；`0.6.3` 修 `scripts/check_release.py` 的 GitHub 仓库名混用（此前 Release 自检恒 404）、把 CI 发布核对改为 tag + registry 轻量步骤并新增 `docs/ACCEPTANCE.md` 与发布自检证据，实现与 0.6.0 相同；`0.6.2` 新增发布三点自检脚本、Windows CI 作业与文档；`0.6.1` 只是文档修正（将 README 测试计数表同步为 0.6.0 实测值，实现未变）。`0.6.0` 是解析行为变更（次版本）：路径段不在 `[a-z0-9._-]` 的字符改为可逆百分号编码、AsyncAPI 频道名支持段内 `{param}`，于是 Discord 与 OpenAI 的 OpenAPI 3.1 文档以及 `asyncapi/spec` 的 streetlights 示例可读（3,060 / 8,059 / 4 个操作），证据在 `docs/evidence/2026-12-14-*/`。每版完整内容见 `CHANGELOG.md`。README 中「已实现」指源码已落地并有测试覆盖，「已发布」指注册表上的最新版本（当前为 `0.9.0`）。

## CLI 用法

```sh
# 两份 Markdown 手册
moon run cmd/moon-facet --target native -- markdown source.md target.md
moon run cmd/moon-facet --target native -- markdown source.md target.md --json
moon run cmd/moon-facet --target native -- markdown source.md target.md --sarif
moon run cmd/moon-facet --target native -- markdown source.md target.md --baseline accepted.txt

# 两份 reStructuredText 手册（.rst 自动识别；--format markdown|rst|adoc 可显式覆盖）
moon run cmd/moon-facet --target native -- markdown handbook.rst target.rst --format rst
moon run cmd/moon-facet --target native -- inventory required.topics.tsv handbook.rst

# 两份 AsciiDoc 手册（.adoc 自动识别；--format adoc 可显式覆盖）
moon run cmd/moon-facet --target native -- markdown handbook.adoc target.adoc --format adoc
moon run cmd/moon-facet --target native -- inventory required.topics.tsv handbook.adoc

# 两份清单（.tsv 走 TSV 解析；.json 按形状自动识别能力清单或 OpenAPI/AsyncAPI 规范）
moon run cmd/moon-facet --target native -- inventory required.tsv actual.tsv
moon run cmd/moon-facet --target native -- inventory required.json delivered.json --json
moon run cmd/moon-facet --target native -- inventory required.openapi.json delivered.openapi.json --json

# 一份必需清单对多个目标（实现/语言/版本/手册）
moon run cmd/moon-facet --target native -- collection required.tsv zh.tsv en.tsv --sarif

# 两次发布之间的生命周期差异
moon run cmd/moon-facet --target native -- diff required.tsv prev.tsv curr.tsv --json

# 多次发布的并排覆盖趋势
moon run cmd/moon-facet --target native -- trend required.tsv v1.tsv v2.tsv v3.tsv --json
moon run cmd/moon-facet --target native -- trend required.tsv v1.tsv v2.tsv --sarif

# 两份 CLI help 快照（命令与 flag 能力清单）
moon run cmd/moon-facet --target native -- help-snapshot required.txt actual.txt --json

# 基线锁文件：生成确定性 facet.lock.json，并按 missing / added / baseline-drift 比较
moon run cmd/moon-facet --target native -- lock examples/corpus/lock/required.topics.tsv --out examples/corpus/lock/facet.lock.json
moon run cmd/moon-facet --target native -- inventory examples/corpus/lock/required.topics.tsv examples/corpus/lock/handbook-v0.8.7.md --baseline examples/corpus/lock/facet.lock.json

# 跨文件规范：目录内相对 $ref 一次加载，且开到参数/字段级能力
moon run cmd/moon-facet --target native -- inventory \
  examples/specs/fleet-api.json examples/specs/fleet-api-v0.5.json \
  --ref-dir examples/specs --spec-depth schema

# 跨版本能力演进：从两个真实 tag 的 git 快照生成 baseline / diff / trend / SARIF 证据
python scripts/check_capability_evolution.py --out docs/evidence/2026-12-16-capability-evolution
```

旧版双文件形式仍保留：不带子命令时按扩展名自动探测 Markdown/清单，`--inventory` 显式指定清单。

构建后的独立程序使用稳定退出码：

- `0`：覆盖完整，或生命周期差异中仅有已解决改进，或锁文件基线只有 `added`（列出但不报错）；
- `1`：发现审计问题，或生命周期中存在新增/仍存在问题，或锁文件基线存在 `missing`；
- `2`：参数、文件读取、清单格式、主题标注错误，或文本基线过期，或坏锁文件/锁文件基线用于不支持的模式；
- `3`：锁文件基线的 `baseline-drift`（仅 `--baseline facet.lock.json` 路径使用，与 `missing` 同时出现时优先返回 `3`；旧文本基线不产生该退出码）。

`scripts/check_cli.py` 会在独立进程中验证四档退出码、JSON 字段、SARIF 规则与确定性排序。

端到端耗时口径（本机 2026-12-08，Windows，含 `moon build` 在内，不混列冷热态）：三个验收脚本在已构建的树上合计 4.9 s（`check_cli.py` 3.8 s / `check_bilingual_corpus_test.py` 0.9 s / `check_release.py` 0.2 s）；`moon clean` 后的首次 `check_cli.py` 为 5.8 s；`moon fmt --check` + `check --target all` + `test --target all` 在热树上 10.7 s，紧随冷构建之后跑完整套测试为 18.5 s。14 MB 规范的 native CLI 自比较墙钟：热态约 3.6–8.6 s、冷跑（含增量构建）约 7.2–9.8 s，随机器负载与页缓存浮动。数字只作量级参考，不混列冷热态与后端；14 MB 规范的分后端样本单列在语料评估文档。

## CI 集成

- SARIF 2.1.0 可直接进入代码扫描面板；每条结果携带 ruleId、topicId、工件位置与问题类别。
- JSON 报告包含来源/目标文档、必需与已覆盖数量、逐条问题及其所属文档。
- 集合与生命周期输出适合在版本流水线中跟踪跨版本覆盖率趋势。
- 错误输入失败关闭：格式错误的清单不会返回 `clean`。

### SARIF 接 GitHub code scanning

`.github/workflows/code-scanning.yml` 是一个可直接复制的作业：构建 native CLI → 用 `collection ... --sarif` 产出报告 → `github/codeql-action/upload-sarif@v3` 上传到 code scanning → 同时把报告存成构建产物。CLI 因发现缺口而退出码 `1` 是**预期行为**（报告本身就是产物），工作流用 `set +e` + `test -s` 检查报告非空，再交给上传步骤。

SARIF 在这里只有一个定位：**它是本库诊断结果的输出格式，能上传 GitHub Code Scanning 查看，属于问题定位工具；它不代表对任何规范或标准的符合性认定**——本库不做一致性校验，报告里的每条结果都是能力 ID 级别的 missing / duplicate / orphan。

本地用同一条命令复现，并校验 code scanning 需要的最小契约（`$schema`、`version`、`tool.driver.name`、结果引用的规则必须已声明、每条结果带 `ruleId`/`level`/`message.text`/`artifactLocation.uri`）：

```sh
moon run cmd/moon-facet --target native -- collection \
  examples/corpus/required.topics.tsv examples/corpus/handbook-zh-v0.5.md --sarif

python scripts/check_sarif_report.py     # 本机实测：exit 0，1 条结果 missing:restore-point，779 字符；写回并校验已入库的 capability-gaps.sarif，CI 断言 git diff --exit-code（漂移即红）
```

上传后，缺口会以 code scanning 告警出现，`properties.topic_id` 就是能力 ID；因此告警列表与 README 里的能力 ID 是同一套口径。

本仓 2026-12-13 的推送实跑了这两个作业：`capability-sarif`（run `49110813037`）27 s 成功，`upload-sarif` 接受报告；同一提交的 CI（run `49110813018`）五个作业全绿，`demo` 27 s——在 `dc9019a` 上失败的就是这个作业。

## 真实语料验证

**证据层级（六份语料的覆盖深度不同，不能互相顶替）**：GitHub REST（14 MB）操作级双向 `1288/1288`；schema 深度 `25825/25894`（缺 69、孤立 25、退出码 1，单次 1,458.44 s、峰值 156.8 MiB），这 69 + 25 项全部是 2022→2026 的真实 schema 变更。schema 深度另测了三份语料：Petstore 26 项里覆盖 12 项；Discord `specs/openapi.json` 自比较 3,060/3,060（13.97 s、21.9 MiB）；OpenAI `openapi.json` 自比较 8,059/8,059（110.53 s、63.1 MiB）。第三方 AsyncAPI 2.6 两份（`asyncapi/spec` v2.6.0）分别读出 4 个与 2 个操作。命令、退出码与日志都在 `docs/evidence/2026-12-14-*/`。

对于采用 `README.md` / `README_EN.md` 约定的大型公开仓库，可先审计目录级双语文件覆盖：

```sh
python scripts/check_bilingual_corpus.py path/to/corpus --require-pairs 100 --json
python scripts/check_bilingual_corpus_test.py
```

该适配器只负责文件发现，不把文件名配对冒充正文语义一致。`doocs/leetcode` 的固定 commit、许可证边界、复现统计与已知限制见 [`参赛资料/公开语料评估-doocs-leetcode.md`](./参赛资料/公开语料评估-doocs-leetcode.md)。

OpenAPI 适配器已在 OAI 公开示例 `petstore.json`（固定 commit、CC BY 4.0 / 文档内声明 MIT）上跑过自比较与裁剪缺失回放，统计、映射 ID 与限制见 [`参赛资料/公开语料评估-openapi-petstore.md`](./参赛资料/公开语料评估-openapi-petstore.md)。语料内容不复制进仓库。

**外部案例**：在 `rust-lang/mdBook`（v0.5.4，MPL-2.0）与 `rust-lang/book`（trpl-v0.3.0，MIT OR Apache-2.0）两个与作者无关的公开开源文档仓库固定 commit 上做了「SUMMARY 声明清单 vs 实际文档」回放：31/31 覆盖 + 3 orphan（exit 1）与 111/111 干净（exit 0）；固定 commit、许可证、复跑命令与限制见 [`docs/EXTERNAL_CASES.md`](./docs/EXTERNAL_CASES.md)。

> 说明：`参赛资料/` 目录中 `moon-facet-项目申报书.md` 与 `项目定位与实施边界.md` 为项目早期快照（按用户口径申报书不更新，当前事实以 README、`docs/ACCEPTANCE.md`、`CHANGELOG.md` 为准）；三份 `公开语料评估-*.md` 为持续维护的评估记录。详见 [`参赛资料/README.md`](./参赛资料/README.md)。

### 真实规范的参数级覆盖（OAI Petstore，`--spec-depth schema`）

同一固定 commit `e2a7747e4483544babff9210c1ac98e8ff667fae` 的 `examples/v3.0/petstore.json`（4,140 字节）与 `examples/v3.0/petstore-expanded.json`（7,359 字节），只下载到 `_build/spec-corpus/petstore/`，不入库：

| 比较 | 结果 |
| --- | --- |
| `petstore-expanded` 自比较（schema 深度） | 26/26 能力，退出码 0 |
| `petstore` 自比较（schema 深度） | 23/23 能力，退出码 0 |
| 必需 = `petstore-expanded`，目标 = `petstore`（schema 深度） | 12/26，退出码 1；缺 14 项、孤立 11 项（比例与口径见 §支持的规范与其边界，逐条缺口见 [`docs/规范覆盖缺口.md`](./docs/规范覆盖缺口.md)） |
| 同上，仅操作级 | 2/4 = 50%，退出码 1；缺 2 个操作、孤立 1 个 |

缺的是具体能力而不是笼统的「schema 不一致」，例如 `get-pets-param-id.param.id`（路径参数）、`get-pets.param.tags`（query 参数）、`get-pets-param-id.response.default.code`（响应字段）。路径参数从 `{petId}` 改成 `{id}` 这种情况，操作级只给两条缺失/孤立，schema 深度会把参数与响应字段一并列出。

```sh
# 两个文件下载到 _build/spec-corpus/petstore/ 后（固定 commit 见上），两种深度各跑一次：
moon run cmd/moon-facet --target native -- inventory \
  _build/spec-corpus/petstore/petstore-expanded.json \
  _build/spec-corpus/petstore/petstore.json --spec-depth schema
moon run cmd/moon-facet --target native -- inventory \
  _build/spec-corpus/petstore/petstore-expanded.json \
  _build/spec-corpus/petstore/petstore.json
```

跨版本趋势已在 `github/rest-api-description` 两份日期归档规范（2022-11-28 与 2026-03-10，固定 commit `b92256ce46b5b43d8b43e016c9a8158167a23b0a`、MIT）上接入 `trend` 流程实测：1288 个操作双向比较与两版本并排趋势均干净，操作面零漂移。

2026-12-13 用 `python scripts/measure_spec_perf.py` 重测（本机 Windows 11 `10.0.22631`、Intel64 Family 6 Model 186 Stepping 2、16 逻辑核、RAM 31.7 GiB；每个用例 5 个样本，直接跑构建产物，不经 `moon run` 包装）：

| 后端 | 输入 | 字节 | topics | refs | 5 次耗时 (ms) | 中位 ms | 峰值内存 (MiB) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| native | 2022-11-28 归档 | 14,475,858 | 1288 | 10943 | 1334 / 1319 / 1341 / 1361 / 1313 | 1334 | 107.1 |
| wasm | 2022-11-28 归档 | 14,475,858 | 1288 | 10943 | 976 / 995 / 970 / 970 / 972 | 972 | 15.7* |
| native | 2026-03-10 归档 | 14,435,834 | 1288 | 10939 | 1375 / 1433 / 1336 / 1333 / 1331 | 1336 | 106.9 |
| wasm | 2026-03-10 归档 | 14,435,834 | 1288 | 10939 | 981 / 982 / 994 / 991 / 1006 | 991 | 15.7* |
| native | 合成 14,400,000 字符 | 14,406,342 | 2555 | 2555 | 2263 / 2499 / 2304 / 2235 / 2257 | 2263 | 68.6 |
| wasm | 合成 14,400,000 字符 | 14,406,342 | 2555 | 2555 | 1409 / 1517 / 1474 / 1391 / 1494 | 1474 | 15.8* |
| wasm-gc | 合成 14,400,000 字符 | 14,406,342 | 2555 | 2555 | 486 / 479 / 481 / 491 / 496 | 486 | 16.3* |

> **上表的「合成」行不是真实归档**：这些输入由 `examples/spec-probe --synthetic` 在内存里生成（14,406,342 字符），不碰宿主 IO。真实 14 MB 归档在 wasm-gc 目标下因 core 缺少宿主文件 IO 暂不可读；该限制属上游运行时能力，非本库缺陷。合成语料与真实归档的差别只在 IO 读取路径，解析与生成路径完全相同，因此这些数值反映解析性能，不反映文件读取能力。

\* wasm / wasm-gc 的峰值是 `moonrun` 进程（wasm 程序 + 运行时），不是 wasm 程序单独一份；native 峰值是程序本身。字节数是读取后的字符串长度（磁盘文件加 BOM/空行后略大，两份归档分别为 14,475,939 / 14,435,915）。

```sh
# 语料下载到 _build/spec-corpus/（不入库）；路径按实际替换
moon run examples/spec-probe --target native -- _build/spec-corpus/api.github.com.2022-11-28.json
moon run examples/spec-probe --target wasm   -- _build/spec-corpus/api.github.com.2022-11-28.json

# 计时 + 峰值内存一次量完（Windows；每用例 5 个样本，打印机器信息）
python scripts/measure_spec_perf.py
```

**wasm-gc 现在可以测，但只能测合成文档**：`moonbitlang/core/async/fs` 与 `async/stdio` 把整包实现和 import 都限定在 native / wasm（`fs/moon.pkg` 里 `file.mbt`、`dir.mbt`、`utils.mbt` 等逐个写成 `[ "native", "wasm" ]`），wasm-gc 下 `read_text` 不存在，真实归档读不进线性内存。所以探针提供了**内存生成模式** `--synthetic <chars>`：不碰宿主 IO，用同一套「JSON 解析 → `$ref` 全树遍历 → 操作映射」管线跑一份同规模文档。上表最后一行就是它，**这是可测的部分，不是把真实语料冒充成已复测**。

以 2022 归档为必需清单、两份归档为发布点的趋势命令不变：

```sh
moon run cmd/moon-facet --target native -- trend v2022.json v2022.json v2026.json --json
```

## 发布状态

- **源码可用**：GitHub 仓库 `https://github.com/Duckweed-yhb/moon-facet` 包含全部实现与测试。
- **Mooncakes 发布**：注册表现有二十八个版本：`0.3.0`（2026-12-07）、`0.3.1`、`0.3.2`、`0.4.0`（均 2026-12-09）、`0.5.0`（2026-12-12）、`0.5.1`、`0.5.2`（2026-12-14）、`0.6.0`、`0.6.1`、`0.6.2`、`0.6.3`（2026-12-15）、`0.6.4`、`0.7.0`、`0.8.0`、`0.8.1`（2026-12-16）、`0.8.2`（2026-12-17）、`0.8.3`（2026-12-17）、`0.8.4`（2026-12-18）、`0.8.5`（2026-12-18）、`0.8.6`（2026-12-18）、`0.8.7`（2026-12-18）、`0.8.8`（2026-12-18）、`0.8.9`（2026-12-19）、`0.8.10`（2026-12-19）、`0.8.11`（2026-12-30）、`0.8.12`（2026-12-31）、`0.8.13`（2026-12-31）与 `0.9.0`（Latest，2026-12-31）。GitHub Release 已建 `v0.6.0`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.0）、`v0.6.1`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.1）、`v0.6.2`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.2）、`v0.6.3`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.3）、`v0.6.4`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.4）与 `v0.7.0`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.7.0）、`v0.8.0`（拆出见 `CHANGELOG.md`）与 `v0.8.1`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.1）、`v0.8.2`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.2）、`v0.8.3`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.3）、`v0.8.4`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.4）、`v0.8.5`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.5）、`v0.8.6`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.6）与 `v0.8.7`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.7）、`v0.8.8`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.8）、`v0.8.9`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.9）、`v0.8.10`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.10）、`v0.8.11`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.11）、`v0.8.12`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.12）、`v0.8.13`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.13）与 `v0.9.0`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.9.0）。`v0.8.0` 的 GitHub Release **未建**（0.8.0 的 `windows-cli` 因 Windows 旧代码页编码红，已由 0.8.1 修正，故不补建该版 Release）。安装：`moon add Duckweed/moon-facet@0.9.0`。
- **已发布 vs `main`**：注册表 Latest 为 `0.9.0`（tag `v0.9.0` 与 `main` 同一提交，GitHub Release `v0.9.0` 已建）。`0.9.0` 仅文档/证据：新增 `scripts/check_external_case.py` 与 `docs/EXTERNAL_CASES.md`（`rust-lang/mdBook` v0.5.4 31/31 + 3 orphan、`rust-lang/book` trpl-v0.3.0 111/111 干净；固定 commit 归档只下载到临时目录，不入库）、`scripts/check_doc_consistency.py` 并接入 CI `demo`，同步文档版本锚点；不改比较内核、规则语义、CLI 与测试。上一版 `0.8.13` 仅文档：新增 `参赛资料/README.md` 区分早期材料快照与公开语料评估记录，并在 README/README_EN 说明；`0.8.12` 及更早版本内容见 `CHANGELOG.md`。

## 验证

贡献与维护约定：[CONTRIBUTION.md](./CONTRIBUTION.md)（本期贡献与验证摘要）、[CONTRIBUTING.md](./CONTRIBUTING.md)（改了规则或输出之后的维护约定）。

```sh
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all
```

四后端测试数不同，全部来自「该后端编译不到因而不存在」的测试项，不是同一用例在不同后端得到不同结果。逐项核对方式：`moon test --target <target> --outline` 列出各后端实际会执行的用例，四份清单互相做差即可复现下表（2026-12-31 本机复测：native / wasm / wasm-gc / js 四后端实跑全通过，js 129/129；0.8.0 新增 11 条内核与 2 条 cmd 测试，0.8.2 再新增 5 条 RST 层级测试，0.8.3 再新增 2 条 RST 过渡块测试，0.8.4 再新增 5 条 RST 字段列表测试，0.8.5 再新增 5 条 RST 版本指令测试、2 条可选版本字段测试与 1 条 CLI 测试，0.8.6 再新增 5 条 AsciiDoc 测试、1 条 AsciiDoc 归一化测试与 1 条 CLI 测试，0.8.7 再新增 4 条基线锁文件白盒测试与 2 条锁文件 CLI 测试）。

| 后端 | 纯计算内核（audit/model/parse/metric/render/cases） | `remote/` | `cmd/moon-facet` | 合计 |
| --- | --- | --- | --- | --- |
| native | 121 | 28 | 21 | 170 |
| wasm | 121 | 28 | 0 | 149 |
| js | 121 | 8 | 0 | 129 |
| wasm-gc | 121 | 0 | 0 | 121 |

- **`cmd/moon-facet`（21 项，仅 native）**：包 `supported_targets = "native"`，是唯一的可执行 CLI；这 21 项需要真实进程与真实文件，覆盖退出码、子进程验收、端到端语料、`--ref-dir`、`--format rst|adoc` 与参数级用例（0.8.0 新增 2 条 reStructuredText CLI 测试，0.8.5 新增 1 条 inventory 版本字段输出测试，0.8.6 新增 1 条 AsciiDoc 格式选择与覆盖测试，0.8.7 新增 2 条锁文件子命令与锁文件基线测试）。
- **`remote/`（native / wasm 28 项、js 8 项、wasm-gc 0 项）**：包 `supported_targets = "native+wasm+js"`（wasm-gc 没有工具链的 async HTTP 传输）。js 缺的 20 项都要真 socket 或本地 HTTP 服务（抓取、重定向、分块上限、代理、信任根、地址固定）；js 保留的 8 项是不开连接的策略与校验用例（scheme 判定、公网地址策略、请求头校验、源/目标拆分）。
- **121 项内核在四后端同名同序、全部通过**（0.6.0 在 audit 包新增 2 条，故从 79 变 81；0.8.0 在 parse 包新增 10 条 reStructuredText 标题子集测试、audit 包新增 1 条共享标注归一化测试，故 81→92；0.8.2 在 parse 包新增 5 条 RST 层级测试，故 92→97；0.8.3 在 parse 包新增 2 条 RST 过渡块测试，故 97→99；0.8.4 在 parse 包新增 5 条 RST 字段列表测试，故 99→104；0.8.5 在 parse 包新增 5 条 RST 版本指令测试、audit 包新增 2 条可选版本字段与输出测试，故 104→111；0.8.6 在 parse 包新增 5 条 AsciiDoc 测试、audit 包新增 1 条 AsciiDoc 归一化测试，故 111→117；0.8.7 在 audit 包新增 4 条基线锁文件测试，故 117→121）：所以「四个后端行为一致」只对纯计算内核成立，对 `remote/` 与 `cmd/moon-facet` 不成立——差异是跳过的测试项，不是结果不一致。

产物大小（本机 2026-12-11 四目标构建后实测，按文件字节数取）：

| 目标 | 产物（相对 `_build/`） | 字节 | 约 |
| --- | --- | --- | --- |
| wasm | `wasm/debug/test/remote/remote.blackbox_test.wasm` | 2,271,448 | 2.17 MiB |
| wasm | `wasm/debug/test/audit/audit.blackbox_test.wasm` | 753,017 | 735 KiB |
| wasm | `wasm/debug/build/examples/remote-probe/remote-probe.wasm` | 1,704,047 | 1.63 MiB |
| wasm（release） | `wasm/release/build/examples/remote-probe/remote-probe.wasm` | 621,985 | 607 KiB |
| wasm | `wasm/debug/build/examples/demo/demo.wasm` | 109,577 | 107 KiB |
| wasm-gc | `wasm-gc/debug/test/audit/audit.blackbox_test.wasm` | 507,351 | 495 KiB |
| wasm-gc | `wasm-gc/debug/build/examples/demo/demo.wasm` | 68,171 | 67 KiB |
| native | `native/debug/build/cmd/moon-facet/moon-facet.exe` | 2,035,200 | 1.94 MiB |
| js | `js/debug/build/examples/demo/demo.js` | 76,754 | 75 KiB |

复核方式：`python scripts/measure_sizes.py` 重建四目标并直接打印这张表。**仓内不存在约 14 MB 的编译产物**：文档中出现的 `14 MB` 一律指 GitHub REST 规范语料的大小，与产物无关；此前「wasm / wasm-gc 产物约 14 MB」的说法在本机复测中不成立，这里按实测更正。

CI（`.github/workflows/ci.yml`）实际覆盖：`target-matrix` 作业在 native / js / wasm / wasm-gc 四个目标上分别跑 `moon fmt --check`、`moon check --target <target> --deny-warn`、`moon build --target <target>`、`moon test --target <target>`；`demo` 作业跑 `moon run examples/demo --target native`，并依次执行 `check_cli.py`、`check_bilingual_corpus_test.py`、`check_doc_consistency.py`、轻量步骤 `Verify tag and registry Latest`（校验 `v<version>` 的 `^{}` 指向 `HEAD` 且 `moon view` 的 `Latest` 等于 `moon.mod` 版本）、`check_e2e_corpus.py`；新增 `windows-cli` 作业（`runs-on: windows-2022`）在 Windows 上执行 `moon fmt --check`、四目标 `moon check --target <target> --deny-warn`、`moon test --target native`，并运行与 `demo` 同源的 `check_cli.py` 与 `check_e2e_corpus.py`，覆盖构建 CLI 后的 inventory 两次退出码断言（一次 0、一次 1）。`scripts/check_release.py` 的完整三点自检含 GitHub Release 项、需 `GITHUB_TOKEN` / `GH_TOKEN` 环境变量，只在本机跑，CI 不跑 Release 检查；CI 的轻量步骤不以 `|| true` 跳过任何检查。`scripts/check_sarif_report.py` 不进 CI，SARIF 契约由 `.github/workflows/code-scanning.yml` 产出并上传 `upload-sarif@v3`，本仓两次实跑均成功；契约脚本在本机运行，exit 0。`remote/` 的抓取用例只打进程内本地服务，`examples/remote-probe` 探针（公网与本地受控证书端点）不由 CI 运行；`measure_memory.py`（Windows 专用）与 `measure_sizes.py`（体积复核）也不进 CI；js/wasm-gc 的 14 MB 规范语料读取仍未覆盖（见“当前边界”）。`scripts/check_capability_evolution.py`（跨版本能力演进证据）读取外部仓库的 git tag 快照，同样不进 CI（外部仓不在本仓 CI 内）；`scripts/check_external_case.py` 从 GitHub 下载固定 commit 归档到临时目录，按设计不进 CI，证据与日志见 `docs/EXTERNAL_CASES.md` 与 `docs/evidence/2026-12-31-external-case/`。

## 包结构

| 包 | 职责 |
|---|---|
| `audit/` | 稳定主题身份、跨文档/集合比较、基线、基线锁文件（`facet.lock.json`）、生命周期差异、报告渲染与同步 `$ref` 解析内核 |
| `remote/` | 可选的 `http(s)` `$ref` 预取：超时、字节上限、失败降级、单次审计内按 URL 缓存，并组合出解析器加载器（native / wasm / js） |
| `cases/` | 可复现的双语迁移手册遗漏回放 |
| `parse/` | Markdown ATX 标题和章节正文长度解析 |
| `model/` | 共享节点池、层级图和跨视图对齐模型 |
| `metric/` | 正文长度、占比、子节点数和深度 |
| `render/` | ASCII 层级树 |
| `examples/demo` | 单文档结构分析与双手册覆盖审计演示 |

## 适用场景

1. 用户手册与管理员手册必须共同覆盖安全、备份和迁移主题；
2. 多语言手册章节改名或移动后仍需保持主题对应；
3. API/产品能力清单在多个实现、语言或版本之间保持覆盖；
4. 新版本文档必须覆盖上一版本规定的迁移说明，跨版本跟踪新增与已解决缺口。

## 当前边界

- 内置解析器覆盖 Markdown ATX 标题标注、AsciiDoc 标题与属性行子集、TSV manifest、JSON 能力清单、YAML（规范与能力清单，与 JSON 同一形状分派）、OpenAPI 3.0/3.1 与 AsyncAPI 2.x 的可读子集（覆盖率与缺口见 §支持的规范与其边界）与 CLI help 快照；本地同文档与相对路径 `$ref` 已解析，循环引用与缺失目标以稳定错误码失败关闭；`remote/` 包支持进程内本地 HTTP 实测过的 `http(s)` 预取，公网合法证书握手与 404/500 归类已在探针中实测，native 与 wasm 上链不受信、主机名不符、过期证书均被拒绝，js 四个受控端点全部失败关闭但正向对照不可执行（core 的 `trust` 在 JS 后端不支持）；重定向按最小实现跟随（3 跳上限、环检测、整链共享超时与分块上限）并可显式关闭；native / wasm 提供解析后地址固定以闭合 DNS 重绑定窗口，js 无此入口；认证头（Bearer / Cookie）已开放且只发同源跳，代理与自定义信任根为 native / wasm 库入口——**经代理时 DNS 重绑定不闭环，代理地址本身也不受本包策略约束**；响应体分块边读边判 `max_bytes`、超限即断连，并有隔离测量数字（见上表）；CLI 已接入 `--remote` / `--no-follow` / `--bearer` / `--cookie`，默认不抓取。跨版本趋势已在 GitHub REST 归档规范上实测（操作面零漂移）；schema/参数级差异仍只覆盖适配器取到的操作面，响应与参数内部结构不参与覆盖判断；YAML 只支持上列子集，锚点/别名/标签/多文档/重复键明确拒绝（见语料评估文档）。reStructuredText 支持 `=`/`-`/`~`/`^`/`"` 1–5 级的标题子集（underline-only 与 overline+underline 优先；顶格、装饰线长度不少于标题、空标题不算）、docutils 过渡块（顶格、4 个及以上同一可打印 ASCII 标点字符、前后各须空行、不得位于节/文档首尾或紧邻另一过渡块；合法过渡块不计入正文）、顶层字段列表（`:字段名: 值`，字段名可含空格、空字段体允许、字段体可续行缩进含空行后缩进第二段，前后需空行）与版本指令（`versionadded`/`versionchanged`/`deprecated`：`.. 指令名:: 版本 [说明]` + 缩进内容块，作用于下一个标题；版本信息以可选 `since`/`changed`/`deprecated` 进入 inventory 输出；无归属者进入未归属记录），仍不解析其他指令/角色/选项列表等正文结构语义；`--format markdown|rst|adoc` 可显式覆盖扩展名推断。AsciiDoc 仅支持标题与属性行子集（顶格 1–6 个 `=` 后接空格与标题；顶格 `:name: value` 属性行跳过不进正文；列表/块/宏等按正文处理，不猜语义），**不称完整支持 AsciiDoc**。基线锁文件（`facet.lock.json`）使用显式版本化的 64 位 FNV-1a 内容指纹（`fnv1a-64-v1`，非密码学强度），`source` 只记录输入文件的逻辑基名；`--baseline facet.lock.json` 仅用于双输入比较，旧文本基线语义不变。**本仓范围外（0.8.x）未做**：完整 AsciiDoc 语言，以及 TSV 之外的其他新增文档格式。
- **js 后端文件 IO**：`moonbitlang/core/async/fs` 的读取 FFI 只条件编译到 native 与 wasm，js 目标编译报 `Value read_text not found in package fs`，14 MB 级规范无法从宿主读入；js 仅在内存测试套件中跑同一纯计算内核，小样本可比、大文件不可比（不是内存受限或耗时不可接受）。
- 不判断正文内容是否正确或充分，不验证翻译质量；
- 不使用大模型或模糊语义匹配；
- 大型语料的目录级文件配对由独立 Python 薄适配器完成；
- 公开语料不内置进仓库；复现实验必须固定上游 commit 并记录许可证；
- 不宣称能够验证正文语义正确性。

与普通目录生成器的区别是：`moon-facet` 的核心产物不是单文档目录，而是多个清单之间可进入 CI 的稳定覆盖关系、缺口与版本趋势报告。

## 许可证

MIT。
