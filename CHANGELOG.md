# Changelog

本项目遵循 Keep a Changelog 与语义化版本。

## [Unreleased]

## [0.9.0] - 2026-12-31

- 新增外部公开文档案例（生态增量证据，不改比较内核、规则语义、CLI、测试与 `capability-gaps.sarif`）：
  - 新增 `scripts/check_external_case.py`：在固定 commit 上把 `rust-lang/mdBook`（`v0.5.4`，`2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d`，MPL-2.0）与 `rust-lang/book`（`trpl-v0.3.0`，`4717cec4ba387b4925cff394d71e3d95fb36476b`，MIT OR Apache-2.0）归档下载到系统临时目录（语料不入库、不改外部仓），以 `SUMMARY.md` 链接生成声明清单、在临时副本为每个实际 `.md` 首个 ATX 标题加路径派生 `{#id}` 标注，运行 native CLI `inventory ... --json`。实测：mdBook `required=31 covered=31 missing=0 duplicate=0 orphan=3`、exit 1；book `required=111 covered=111 missing=0 duplicate=0 orphan=0`、exit 0。新增 `docs/EXTERNAL_CASES.md` 与 `docs/evidence/2026-12-31-external-case/`（README + 原始日志），README/README_EN 增加外部案例链接；`PROVENANCE.md` 记录来源与许可证。
  - 新增 `scripts/check_doc_consistency.py`：只读校验 `moon.mod` 版本、`CHANGELOG.md` 最新版本段、`README.md`/`README_EN.md` 安装锚点 `moon add Duckweed/moon-facet@x.y.z`、`docs/ACCEPTANCE.md` 首部版本与 `docs/COMPLIANCE.md` 核实时点版本一致；不一致非零退出并打印具体文件与行号；历史 CHANGELOG 段不扫描，README 历史语境行有显式白名单。CI `demo` 作业新增 `Verify documentation version consistency` step（无 `|| true`）。
- 文档同步：`moon.mod` 0.9.0；`README.md` / `README_EN.md` 安装锚点、版本口径（28 个发布版本，0.9.0 Latest）、发布状态与外部案例链接；`CONTRIBUTION.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md`、`docs/COMPLIANCE.md` 版本/证据口径同步；四后端测试数不变（native 170 / wasm 149 / wasm-gc 121 / js 129）；`scripts/check_e2e_corpus.py` 17 段、`check_cli.py`、`check_sarif_report.py`、`check_bilingual_corpus_test.py`、`check_capability_evolution.py` 判定不变；申报书/参赛材料原文继续冻结不更新。

## [0.8.13] - 2026-12-31

- 仅文档/仓库说明整理（不改比较内核、规则语义、CLI、测试与 capability-gaps.sarif）：
  - 新增 `参赛资料/README.md`：说明 `moon-facet-项目申报书.md`（0.4.0 时点）与 `项目定位与实施边界.md`（0.3.0 时点）为早期历史快照、申报书按用户口径不更新，当前事实以 README / docs/ACCEPTANCE.md / CHANGELOG.md 为准；三份 `公开语料评估-*.md` 为持续维护的评估记录；未修改任何既有申报材料正文。
  - README.md / README_EN.md 在公开语料评估段落后补充参赛资料目录说明，并同步安装锚点、版本口径与发布状态到 0.8.13（27 个发布版本）。
  - 版本锚点同步 0.8.13：`moon.mod`、`docs/ACCEPTANCE.md`、`docs/COMPLIANCE.md`、`docs/ROADMAP.md`；四后端测试数保持 native 170 / wasm 149 / wasm-gc 121 / js 129。
## [0.8.12] - 2026-12-31

- 仅文档：`docs/ACCEPTANCE.md` 验收口径同步到 0.8.12，并清理过期的旧 CI 引用（原多处引用 0.6.3/0.7.0 时代 CI #46 / run `49509089425` @ `ca67302`；现时口径改为上一发布版本 0.8.11 的 CI #62 / run `52771313352` @ `3f2ffb7`，六个 job 全 success（`windows-cli`、`target-matrix (native/js/wasm/wasm-gc)`、`demo`），Code Scanning #32 / run `52771313298` 成功；0.8.12 自身 CI / Code Scanning 于发版后核对并汇报；保留的 0.6.3/0.7.0 引用明确标注历史）；九条验收项证据路径逐条核对；`docs/CASE_STUDY_THREE_REPOS.md` 的 2026-12-30 三仓快照保留为历史快照，不刷新数字。
- 文档同步：`moon.mod` 0.8.12；`README.md` / `README_EN.md` 安装锚点与版本口径（26 个发布版本，0.8.12 Latest，历史版本用 `moon view Duckweed/moon-facet@<版本号>` 查看）、发布状态同步为 0.8.12；`docs/COMPLIANCE.md` 核实时点、`docs/ROADMAP.md` 版本/发布行同步为 0.8.12；未改比较内核、规则语义、CLI、测试与 `capability-gaps.sarif`；四后端测试数与 0.8.11 相同（native 170、wasm 149、wasm-gc 121、js 129）；申报书原文按用户口径冻结不更新。

## [0.8.11] - 2026-12-30

- 仅文档/案例口径收口：`docs/CASE_STUDY_THREE_REPOS.md` 刷新三仓最新 tag 快照——`moon-opcua-client` 0.11.0（`1b23f82`）39/35、`moon-mqtt` 0.7.15（`ce02464`）19/18、`moon-power-flow` 0.6.11（`6bc20fd`）23/15，退出码均为 1；2026-12-18 旧快照（37/32、19/18、22/14，原 commit `54c33fe` / `8150d70` / `78010a1`）保留为历史并注明原 commit；`extract.py` 规则无需修正。
- opcua 原 5 条 Partial 在 0.11.0 的变化逐条记录：`opcua-4-2-04`（L108→L112）、`opcua-4-3-07`（L116→L120）、`opcua-4-5-15`（L134→L138）仍为 `Partial`；`opcua-4-5-25` Republish（L144→L148）变为 `Supported`，不再 missing；`opcua-4-6-27` 的通知序列号追踪移至 L156 且因 §4.5 新增 `TransferSubscriptions` 行漂移为 `opcua-4-6-28`（仍 `Partial`）；opcua 缺口 5→4，required 37→39、actual 32→35。
- 文档互链：`CONTRIBUTION.md` 开头新增指向 `CONTRIBUTING.md` 的链接；`README.md` / `README_EN.md` 在 §验证 / §Verification 同时指向 `CONTRIBUTION.md` 与 `CONTRIBUTING.md`；`CONTRIBUTING.md` 原有指向 `CONTRIBUTION.md` 的句子保持不变。
- `docs/ROADMAP.md` 的「声明 vs 实际实现判定」仍为下一轮候选，本轮不启动、不新增承诺；比较内核、规则语义、CLI、测试与 `capability-gaps.sarif` 均未改；四后端测试数与 0.8.10 相同（native 170、wasm 149、wasm-gc 121、js 129）。文档同步：`moon.mod` 0.8.11；`README.md` / `README_EN.md` 安装与版本锚点、发布状态、Latest 同步为 0.8.11；`docs/ACCEPTANCE.md`、`docs/COMPLIANCE.md`、`docs/ROADMAP.md` 版本行同步为 0.8.11；申报书原文按用户口径冻结不更新。

## [0.8.10] - 2026-12-19

- 仅文档：案例 `docs/CASE_STUDY_THREE_REPOS.md` 新增「opcua 的 topic ID 从哪来（与 `CONFORMANCE.md` 实际行对照）」小节，写清 `docs/evidence/2026-12-16-cross-repo/extract.py` 的 `--rule opcua` 位置型 ID 生成规则（小节号点换横线 + 跨节全局行序号补两位，不是仓库小节编号），并逐条给出 5 条缺口 topic ID ↔ `CONFORMANCE.md`（commit `54c33fe`）实际行的对照（L108 / L116 / L134 / L144 / L151，均为 `Partial`）。
- 新增 `CONTRIBUTING.md` 维护约定「改了规则或输出之后」：运行 `scripts/check_sarif_report.py` 重新生成并一并提交 `capability-gaps.sarif`，CI 以 `git diff --exit-code -- capability-gaps.sarif` 断言不漂移；若因环境差异不稳定先修稳定性，不许加 `|| true`。
- 未改比较内核、规则语义、CLI 与测试；`capability-gaps.sarif` 内容不变；四后端测试数与 0.8.9 相同（native 170、wasm 149、wasm-gc 121、js 129）。文档同步：`moon.mod` 0.8.10；`README.md` / `README_EN.md` 安装与版本锚点、发布状态、Latest 同步为 0.8.10；`docs/ACCEPTANCE.md`、`docs/COMPLIANCE.md`、`docs/ROADMAP.md` 版本行同步为 0.8.10；申报书原文按用户口径冻结不更新。

## [0.8.9] - 2026-12-19

- 新增真实仓库案例 `docs/CASE_STUDY_THREE_REPOS.md`（三个独立真实 MoonBit 仓库的能力声明覆盖实跑：`moon-opcua-client` 37/32、`moon-mqtt` 19/18、`moon-power-flow` 22/14，退出码均为 1），`README.md` / `README_EN.md` 首屏加入案例引用；无功能变更（未改解析行为、CLI 语义、退出码与既有测试期望，四后端测试数与 0.8.8 相同：native 170、wasm 149、wasm-gc 121、js 129）。
- 案例文档补「如何复跑」：写清三仓 checkout commit（`54c33feb…` / `8150d705…` / `78010a12…`）、`docs/evidence/2026-12-16-cross-repo/extract.py` 的调用方式、`inventory` 与 `lock --baseline facet.lock.json` 的命令及预期退出码 1；不提供未经验证的一键脚本。
- 仓库自用（dogfood）：将 `capability-gaps.sarif` 纳入版本控制并从 `.gitignore` 移出，`.gitattributes` 增加 `*.sarif text eol=lf`；`scripts/check_sarif_report.py` 改用 POSIX 路径与 LF 写入，使 Windows/Linux 生成字节一致；CI 的 `demo`、`windows-cli` 与 `code-scanning` workflow 新增重新生成并 `git diff --exit-code -- capability-gaps.sarif` 断言（漂移即红，不用 `|| true`）。
- `docs/ROADMAP.md` 明确「声明 vs 实际实现判定」为未来工作（下一轮候选，不是现有缺陷）：当前只判声明 vs 声明，`actual.tsv` 写什么就信什么。
- 文档同步：`moon.mod` 0.8.9；`README.md` / `README_EN.md` 的安装与版本锚点、发布状态、Latest 同步为 0.8.9；`docs/ACCEPTANCE.md`、`docs/COMPLIANCE.md`、`docs/ROADMAP.md` 版本行同步为 0.8.9；申报书原文按用户口径冻结不更新。

## [0.8.8] - 2026-12-18

- 仅重新发布，不含功能变更。`0.8.7` 的包体在锁文件 CR 归一化提交之前上传，注册表上的 `0.8.7` 因此缺少三处修正：`audit/lock.mbt` 中哈希前跳过 `\r` 的分支（LF/CRLF 检出血指不一致）、`.gitattributes`（`*.lock.json text eol=lf`）与 `audit/lock_test.mbt` 中随之新增的断言。本版把这三处纳入发布包体，代码行为与 tag `v0.8.7` 所指提交一致，`main == tag v0.8.8 == Mooncakes 包 == GitHub Release` 恢复闭合。发布流程上的教训已记入 `docs/ACCEPTANCE.md` 的「发布一致性偏差记录」：先修完 CI 再 `moon publish`，不要把 publish 排在可能引发 amend 的修复之前。
- 未改解析行为、CLI 语义、退出码与既有测试期望；四后端测试数与 0.8.7 相同（native 170、wasm 149、wasm-gc 121、js 129）。

## [0.8.7] - 2026-12-18

- 新增 `audit/lock.mbt` 基线锁文件内核：`build_topic_lock` 把 source 清单归一化为稳定排序的 `TopicLock`（顶层 `lockfileVersion: 1`、`hashAlgorithmVersion: "fnv1a-64-v1"`、`contentHash` 与 `topics`；每条 topic 记录 `id`、归一化逻辑 `source`（仅输入文件基名，不含机器路径/目录/盘符）与可选 `required` 标记）；`encode_topic_lock` 输出固定字段顺序、LF 换行、UTF-8 无 BOM 的确定性 JSON（同一输入两次生成字节完全一致，不含时间戳/机器路径/随机序）；`parse_topic_lock` 对坏 JSON、BOM、缺失字段、未知 schema/哈希算法版本、非法 hash、非法 id/source、重复 id 逐条失败关闭；`compare_topic_lock` 区分 `missing`（基线有、目标无）/ `added`（目标新增，列出不报错）/ `baseline-drift`（同一 id 的来源或必需标记相对当前 source 改变），独立退出码 0/1/3；内容指纹为显式版本化的 64 位 FNV-1a（UTF-8 字节，哈希前忽略 CR 使 LF/CRLF 检出得到同一指纹，非密码学用途）。新增 4 条 audit 白盒测试（编码确定性与可移植性、坏 JSON/缺字段逐条、三类结果与退出码、必需标记漂移）。
- `cmd/moon-facet/main.mbt` 新增 `lock <source> [--out FILE]` 子命令（默认写 `facet.lock.json`，支持既有输入格式与 `--format`/`--ref-dir`/`--spec-depth`；拒绝 `--json`/`--sarif`/`--baseline` 与 `--out` 误用），并让 `--baseline facet.lock.json`（按 `.lock.json` 后缀或 JSON 对象内容识别）切换到锁文件基线比较：文本/JSON/SARIF 输出（JSON `kind=facet-lock-comparison`），退出码 `0` 干净（允许列出 `added`）、`1` 仅 `missing`、`3` `baseline-drift`（与 `missing` 同时出现时优先返回 `3`）；旧文本基线（已接受 topic id 列表）语义与退出码完全不变；锁文件基线仅支持双输入比较，`collection`/`diff` 使用时报错退出 2；不改既有 audit 判定与退出码语义，不新增输入格式（现有 8 类不变）。新增 2 条 cmd 测试；四后端测试数 native 170（内核 121、cmd 21）/ js 129（outline）/ wasm 149 / wasm-gc 121。
- 新增 `examples/corpus/lock/` 基线漂移语料（`required.topics.tsv`、committed `facet.lock.json`、干净/新增/缺失目标手册、改名 `renamed.topics.tsv`）与 `scripts/check_e2e_corpus.py` 第 17 段（确定性锁文件生成、clean 0、added 0、missing 1、baseline-drift 3；e2e 由 16 段扩为 17 段）；`scripts/check_cli.py` 增补锁文件子进程断言（确定性字节、无 BOM/LF、字段契约、坏锁文件退出 2、四档退出码与 SARIF）；新增 `.gitattributes`（`*.lock.json text eol=lf`）确保 Windows/Linux 检出的 `facet.lock.json` 字节一致。
- 文档同步：`moon.mod` 0.8.7；`README.md` / `README_EN.md` 新增「基线锁文件 / Baseline lockfile」一节、CLI 用法与退出码、测试表与 0.8.7 版本锚点；`docs/COMPLIANCE.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md` 按已发布 0.8.7（tag `v0.8.7`、Mooncakes Latest `0.8.7`、GitHub Release 与 `main` 同提交）口径同步；申报书原文按用户口径冻结不更新。

## [0.8.6] - 2026-12-18

- 新增 `parse/adoc.mbt`：AsciiDoc 标题与属性行子集（按 Asciidoctor 文档核对：`Section Titles and Levels`、`Attribute Entries`、`Valid user-defined names`）——顶格 1–6 个 `=` 后接空格与标题文字（数量即本仓 level，`=`→1 级；Asciidoctor 本身把 `=` 视为文档标题 level 0、`==`–`======` 为 1–5 级章节，本仓为与 Markdown/RST 共用 1–6 级口径按 `=` 数量映射）；`=` 后无空格、空标题、缩进或 7 个及以上 `=` 不算标题。顶格属性行 `:name: value` / `:name:` 识别后跳过，不当标题、不计正文；name 至少 1 字符、以字母/数字/下划线开头、仅含字母/数字/下划线/连字符，不含空格与点；值须以至少一个空格与结束冒号分隔或留空。列表、块、宏等其他 AsciiDoc 结构按正文处理，不猜语义；不称完整支持 AsciiDoc。
- `audit/audit.mbt` 新增 `extract_topics_adoc` / `extract_topics_adoc_checked` / `compare_adoc` / `compare_adoc_checked`，复用同一 `{#topic-id}` 标注归一化与比较内核；`cmd/moon-facet/main.mbt` 新增 `.adoc` 扩展名推断、`--format markdown|rst|adoc` 显式覆盖、`inventory` / `collection` 的 `.adoc` 目标支持；不改判定口径与退出码语义。新增 5 条 parse 白盒测试、1 条 audit 归一化测试与 1 条 CLI 格式选择/覆盖测试；四后端测试数 native 164 / js 125 / wasm 145 / wasm-gc 117（内核 117、cmd 19）。
- 新增 `examples/corpus/adoc/handbook-v0.8.6.adoc`（7 个能力标注、`=` 层级 1–6、文档首与正文中属性行、列表/块/宏按正文）与 `scripts/check_e2e_corpus.py` 第 16 段（7/7 覆盖）；e2e 由 15 段扩为 16 段。
- 文档同步：`moon.mod` 0.8.6；`README.md` / `README_EN.md` 支持格式表与输入适配器/边界、测试表与 0.8.6 版本锚点；`docs/COMPLIANCE.md`、`PROVENANCE.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md` 按已发布 0.8.6（tag `v0.8.6`、Mooncakes Latest `0.8.6`、GitHub Release 与 `main` 同提交）口径同步；申报书原文按用户口径冻结不更新。

## [0.8.5] - 2026-12-18

- `parse/rst.mbt`：按 reStructuredText 指令语法（docutils 指令文档：`.. 指令名:: 参数` + 缩进内容块）新增 `versionadded` / `versionchanged` / `deprecated` 版本指令解析：`parse_rst_version_directives` 返回指令名、版本号、说明文字与多段内容块（内容块不作正文标题）；指令作用于紧随其后（可隔空行）的下一个标题，无归属标题时进入 `unassigned` 记录（不静默丢弃）。新增 5 条白盒测试（单指令单标题、跨空行、三指令组合、内容块多段、未归属记录）。
- `audit/` 与输出层：`TopicSpec` / `TopicOccurrence` 增加可选 `since` / `changed` / `deprecated`；TSV manifest 支持可选第 3–5 列、JSON 能力清单支持同名字段（旧 2 列/无字段输入保持原形状）；`inventory` 文本与 JSON 仅在标注存在时输出版本字段（JSON `topics` 数组，文本 `+ version ... since=...`），无标注输出字节形状不变；2 条 audit 测试 + 1 条 CLI 测试；不改判定口径与退出码语义；四后端测试数 native 157 / js 119 / wasm 139 / wasm-gc 111（内核 111、cmd 18）。
- 新增 `examples/corpus/rst/handbook-v0.8.5-versions.rst` 与 `scripts/check_e2e_corpus.py` 第 15 段（7/7 覆盖）；e2e 由 14 段扩为 15 段。
- 文档同步：`moon.mod` 0.8.5；`README.md` / `README_EN.md` 的 RST 范围、TSV/JSON 可选字段与输出形状、测试表与 0.8.5 版本锚点；`docs/COMPLIANCE.md`、`PROVENANCE.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md` 按已发布 0.8.5（tag `v0.8.5`、Mooncakes Latest `0.8.5`、GitHub Release 与 `main` 同提交）口径同步；申报书原文按用户口径冻结不更新。

## [0.8.4] - 2026-12-18

- `parse/rst.mbt`：按 docutils《reStructuredText Markup Specification》§2.5.5 Field Lists 新增字段列表（field list）解析：`parse_rst_field_lists` 识别顶层 `:字段名: 值` 标记，字段名可含空格（支持 `\` 转义）、空字段体允许、字段体可续行缩进并以空行分隔缩进第二段；字段列表须在文档开头或空行后的块边界开始，紧随段落行不开启新列表，未缩进行不归属字段体。新增 5 条白盒测试（单字段、多字段含空格名与空字段体、续行与缩进第二段、边界拒绝、空行边界）；不改 `cmd/` 与 `audit/` 对外行为；四后端测试数 native 149 / js 112 / wasm 132 / wasm-gc 104（内核 104）。
- 新增 `examples/corpus/rst/handbook-v0.8.4-fields.rst`（含单字段、多字段、空字段体、续行与缩进第二段）与 `scripts/check_e2e_corpus.py` 第 14 段（7/7 覆盖）；e2e 由 13 段扩为 14 段。
- 文档同步：`moon.mod` 0.8.4；`README.md` / `README_EN.md` 的 RST 范围（标题子集 + 过渡块 + 字段列表）、测试表与 0.8.4 版本锚点；`docs/COMPLIANCE.md` §1.1/§1.2、`PROVENANCE.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md` 按已发布 0.8.4（tag `v0.8.4`、Mooncakes Latest `0.8.4`、GitHub Release 与 `main` 同提交）口径同步；申报书原文按用户口径冻结不更新。

## [0.8.3] - 2026-12-17

- `parse/rst.mbt`：按 docutils《reStructuredText Markup Specification》§2.4.3 Transitions 新增过渡块（transition）支持——顶格、4 个及以上同一可打印 ASCII 标点字符组成的水平线，前后各须空行，不得位于节/文档开头或结尾，不得与另一过渡块相邻。合法过渡块是结构而非正文（不计入节字数、也不作为标题），不满足条件的标点行退回普通正文；标题子集与其他正文结构范围不变（不改 `cmd/` 与 `audit/` 对外行为）。`parse/parse_test.mbt` 新增 2 条白盒测试（合法过渡块不计正文、边界拒绝：过短/缩进/缺空行/节首尾/相邻/混合标点）；原「不支持装饰字符」测试按新行为改名，保留 `Title` + `*****` 不构成标题的断言；四后端测试数 native 144 / js 107 / wasm 127 / wasm-gc 99（内核 99）。
- 新增 `examples/corpus/rst/handbook-v0.8.3-transitions.rst`（段落间含 `--------` / `********` / `~~~~~~~~` / `^^^^^^^^` 过渡块）与 `scripts/check_e2e_corpus.py` 第 13 段（7/7 覆盖）；e2e 由 12 段扩为 13 段。
- 文档同步：`moon.mod` 0.8.3；`README.md` / `README_EN.md` 的 RST 范围（标题子集 + 过渡块）、测试表与 0.8.3 版本锚点；`docs/COMPLIANCE.md` §1.1/§1.2、`PROVENANCE.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md` 按已发布 0.8.3（tag `v0.8.3`、Mooncakes Latest `0.8.3`、GitHub Release 与 `main` 同提交）口径同步；申报书原文按用户口径冻结不更新。

## [0.8.2] - 2026-12-17

- `parse/rst.mbt`：reStructuredText 标题子集扩展 `~`（3 级）、`^`（4 级）与 `"`（5 级）下划线/上划线，保持 `=` 1 级、`-` 2 级与 overline+underline 优先；装饰线长度仍须 ≥ 标题字符数。新增 5 条单测（三种下划线各一条、长度不足拒绝、混合文档五级与 overline 优先），四后端测试数 native 142 / js 105 / wasm 125 / wasm-gc 97。
- 新增 `examples/corpus/rst/handbook-v0.8-levels.rst`（`~`/`^` 标题）与 `scripts/check_e2e_corpus.py` 第 12 段（7/7 覆盖）；`check_e2e_corpus.py` 由 11 段扩为 12 段。
- `docs/ACCEPTANCE.md` 新增「季度四维证据索引」表（章程 §4.3 四维，仅引用条款编号；对应证据文件或 CI run 与 git 日期）。
- 日期纠正（只改日期，不改历史内容）：CHANGELOG 各版本日期改为 tag 提交日（0.6.0/0.6.1/0.6.3 为 2026-12-15，0.6.4/0.7.0/0.8.0/0.8.1 为 2026-12-16）；`docs/evidence` 目录名晚于首次提交日的 5 个目录用 `git mv` 改为首次提交日（cross-repo / acceptance-rerun / capability-evolution / rst-external 为 2026-12-16，release-selfcheck 为 2026-12-15）并同步引用；文档中未来日期按 git 实际日期回写为 2026-12-16。
- 版本 0.8.1→0.8.2：`moon.mod`、`README.md` / `README_EN.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md`、`CHANGELOG.md`；`README.md`/`README_EN.md`/`docs/COMPLIANCE.md`/`docs/ROADMAP.md` 的 RST 覆盖范围同步为 `=`/`-`/`~`/`^`/`"` 1–5 级；本轮仅本地提交，未 push、未打 tag、未 publish、未建 Release，由维护者核验后发布。

## [0.8.1] - 2026-12-16

- 修复 CI #49 windows-cli 失败：step Verify inventory exit-code assertions 首条错误 `UnicodeEncodeError: 'charmap' codec can't encode characters in position 129-132`（Windows runner 默认旧代码页无法编码 RST 语料的希腊/中文标题）。scripts/check_e2e_corpus.py 与 scripts/check_cli.py 顶部把 sys.stdout/sys.stderr 通过 econfigure(encoding="utf-8", errors="replace") 固定为 UTF-8，并在注释里写明原因；其余逻辑与断言未改。
- 验证：用 PYTHONIOENCODING=cp1252 模拟 Windows 旧代码页在本机复跑 python scripts/check_e2e_corpus.py（11 段）与 python scripts/check_cli.py，均 exit 0；.mbt 未改动，四后端测试数仍为 native 137 / js 100 / wasm 120 / wasm-gc 92。
- 文档同步：README.md / README_EN.md 版本锚点与发布状态、docs/ACCEPTANCE.md（0.8.1 口径：83 提交、137/100/120/92、Release 0.8.1）、docs/ROADMAP.md 发布行。`v0.8.0 的 GitHub Release 不补建（该版 CI 红，由 0.8.1 修正）。
## [0.8.0] - 2026-12-16

- 新增 `parse/rst.mbt`：reStructuredText 标题子集，只支持 underline-only（`Title` + 全 `=` / `-` 装饰线）与 overline+underline（上下同字符装饰线）；`=`→1 级、`-`→2 级（与 Markdown 层级编号一致），标题与装饰线须顶格，装饰线长度不得少于标题字符数，空标题不算标题，其他装饰字符（如 `~`）忽略。稳定 ID 复用与 Markdown 同一套 `{#topic-id}` 标注归一化（`audit/audit.mbt` `extract_topics_rst*` / `compare_rst*`），不为 reST 另立标准。
- CLI 新增 `--format markdown|rst`（缺失值、重复或未知值失败关闭）；`.rst` 扩展名自动识别（legacy 两文件与 `inventory` / `collection` / `diff` / `trend` 的 `.rst` 目标），`--format markdown|rst` 可显式覆盖；现有 Markdown 行为不变。
- 单测：`parse/parse_test.mbt` 新增 10 条 RST 标题子集测试（overline、下划线长度不足、空标题、中文标题、带标注标题、字数口径、不支持装饰、超长下划线、缩进 literal block 忽略等）；`audit/audit_test.mbt` 新增 1 条 RST 与 Markdown 同名 ID 归一化对照与坏标注失败关闭；`cmd/moon-facet` 新增 2 条 CLI 测试（`--format` 解析/覆盖与 RST 比较）；四后端测试数 native 137 / js 100 / wasm 120 / wasm-gc 92。
- 新增原创合成语料 `examples/corpus/rst/`（假想产品「Atlas Vault」）与 `scripts/check_e2e_corpus.py` 第 8–11 段：v0.7 缺新增能力 `audit-export`、v0.8 章节重排/改名/换标题形式不算缺口且新增能力为 orphan、删除回放点名 `manual-restore`、v0.8 完整覆盖 7/7；`scripts/check_cli.py` 补 RST 子进程验收。
- 外部真实语料：Sphinx `v7.4.7`（commit `0d912c85fd3ec385432fe707f6a0678425d1e841`，BSD-2-Clause）的 `doc/usage/restructuredtext/basics.rst`（20,824 B）下载到临时目录 `_build/rst-external/` 回放（上游内容不入库），记录见 `PROVENANCE.md` 与 `docs/evidence/2026-12-16-rst-external/`：原始文件无 `{#id}` 标注自比较 0/0，派生标注副本 21/21；派生必需 vs 原始 21 项 missing（已知身份边界）；`~` 标题与缩进 literal block 示例按子集忽略。
- 文档同步：`README.md` / `README_EN.md` 输入适配器与 CLI 用法/边界/测试计数、`docs/COMPLIANCE.md` §1.1/§1.2、`docs/ROADMAP.md` 当前状态总表、安装锚点升到 `0.8.0`。未做：AsciiDoc、TSV 之外的其他新增格式本轮都不做。按顺序发布 `0.8.0` 并推送 `main` 与 tag `v0.8.0`；GitHub Release `v0.8.0` 未建（本机无 `gh`/token，留给维护者）。

## [0.7.0] - 2026-12-16

- 新增离线脚本 `scripts/check_capability_evolution.py`：参数化仓库路径、tag 对与能力文档路径（顶层默认表含 `moon-opcua-client`、`moon-mqtt`、`moon-power-flow`），用 `git -C <repo> show <tag>:<path>` 读取两个真实 tag 的能力文档快照到临时目录（不 checkout、不改外部仓），校验 tag 指向的 commit 与 `moon.mod` 版本，抽取稳定 ID 能力清单后依次运行本仓 native CLI 的 baseline（`inventory` 自比较）、跨版本 `inventory`、`diff`、`trend` 与 `--sarif`；生成的 JSON/SARIF 立即校验可解析且 SARIF 版本为 `2.1.0`；外部仓路径不存在打印 `SKIP` 且退出码 0。
- 新增证据 `docs/evidence/2026-12-16-capability-evolution/`（三仓各含旧/新 JSON、两次 baseline、comparison、diff、trend、SARIF 与 meta；README 记录命令、tag、commit、版本与退出码）：`moon-opcua-client` `v0.8.0`（`a2d88a7`）→ `v0.9.0`（`8f393f9`）`CONFORMANCE.md` 能力 34→35，新增 `CreateMonitoredItems DataChangeFilter（MonitoringFilter id 724，绝对/百分比死区）` 1 项（diff 1 条 `new/orphan`，comparison/diff/trend/SARIF 退出码 1）；`moon-mqtt` `v0.7.3`（`506f3e0`）→ `v0.7.4`（`ee18572`）`docs/MQTT5_COVERAGE.md` 能力 5→6，新增 `Subscription Options（No Local / Retain As Published / Retain Handling）` 1 项（1 条 `new/orphan`，退出码 1）；`moon-power-flow` `v0.5.0`（`ea9ad10`）→ `v0.6.0`（`4939126`）`docs/SCOPE.md` 能力 13→13，**该版本对无能力差异**（comparison/diff/trend/SARIF 退出码 0，README 给两版并排）。
- `README.md` / `README_EN.md` 与 `docs/COMPLIANCE.md` §1.2 补「跨版本能力演进（baseline → diff → trend）」能力面；`docs/ROADMAP.md` 当前状态总表补一行；安装锚点升到 `0.7.0`。实现与解析行为不变（未改动 `.mbt`），四后端测试数仍为 native 124 / js 89 / wasm 109 / wasm-gc 81；真实版本对未触发误报、漏报、崩溃或 JSON 字段不一致。仓内所有改动仅本地提交，未 push、未打 tag、未 publish。

## [0.6.4] - 2026-12-16

- 文档与验收证据，无源码改动（四后端测试数仍为 native 124 / js 89 / wasm 109 / wasm-gc 81）：新增 `docs/evidence/2026-12-16-acceptance-rerun/`（验收九条逐条复跑的命令、退出码与首行输出）、`docs/evidence/2026-12-16-cross-repo/`（对 `moon-opcua-client`（0.8.0）、`moon-mqtt`（0.7.3）、`moon-power-flow`（0.5.0）三个真实仓库目录跑 `inventory` 的外部基线，含三份原样 stdout、对比表与只读抽取脚本）；`docs/ACCEPTANCE.md` 的取证时点、提交数、CI run 与 Release 口径按本轮实测校准，并补上上述两份证据的入口。
- 口径：跨仓基线是**外部真实仓库**（不在本仓 CI 内），三个仓的 `inventory` 退出码均为 1，原因是对手方文档自身存在 `Partial` / `待补` / `后续里程碑` 条目；按实记录，未为凑 0 修改任何外部仓库。本仓在这三份真实输入上未出现误报、漏报或崩溃。

## [0.6.3] - 2026-12-15

- 修 check_release.py 的 GitHub 仓库名混用，自检此前恒 404：拆成 `MOONCAKES_REPO = "Duckweed/moon-facet"`（`moon view`）与 `GH_REPO = "Duckweed-yhb/moon-facet"`（GitHub Releases API）；失败信息带实际请求 URL 与 HTTP 码，并区分 401（token 无效或未授权）与 404（仓库/路径或 Release 不存在）；无 token 时仍打印 `SKIP no-token` 并跳过 Release 项，其余两项照跑。修复后带 `GITHUB_TOKEN` 实跑三项全 PASS、exit 0，证据在 `docs/evidence/2026-12-15-release-selfcheck/`。
- `.github/workflows/ci.yml` 的 `demo` 作业把发布核对改为轻量步骤 `Verify tag and registry Latest`：校验 `v<version>` 的 `^{}` 解引用指向 `HEAD`，且 `moon view Duckweed/moon-facet` 的 `Latest` 等于 `moon.mod` 版本；完整三点自检（含 Release 项）需 token，只在本机运行，CI 不跑该项，也不用 `|| true` 跳过。
- 新增 `docs/ACCEPTANCE.md`（12 月验收九条原文逐条对照 + 八项材料自查 + 三组问题/三态边界互斥自查），并同步 `README.md` / `README_EN.md` / `docs/COMPLIANCE.md` / `docs/ROADMAP.md` 的版本与发布口径；实现与解析行为不变，四后端测试数仍为 native 124、js 89、wasm 109、wasm-gc 81。

## [0.6.2] - 2026-12-15

- `scripts/check_release.py` 扩为发布三点自检：`git ls-remote --tags origin` 上存在 annotated tag `v<version>` 且 `^{}` 解引用指向 `HEAD`；GitHub Release `v<version>` 存在且 body 长度 > 200（token 只从环境变量 `GITHUB_TOKEN` / `GH_TOKEN` 读取，没有 token 时打印 `SKIP no-token` 并跳过该项，其余两项照跑，不静默通过）；`moon view Duckweed/moon-facet` 的 `Latest` 等于 `version`；任一不满足退出码 1。保留原有 `moon.mod` / `CHANGELOG.md` / `README.md` / `README_EN.md` 锚点检查。
- `.github/workflows/ci.yml` 新增 `windows-cli` 作业（`runs-on: windows-2022`）：执行 `moon fmt --check`、四目标 `moon check --target <target> --deny-warn`、`moon test --target native`，并运行与 ubuntu 作业同源的 `scripts/check_cli.py` 与 `scripts/check_e2e_corpus.py`，覆盖构建 CLI 后 inventory 的两次退出码断言（一次 0、一次 1）。
- 文档同步：`docs/ROADMAP.md` 标注 `v0.6.0` / `v0.6.1` Release 已建并给出链接；`README.md` / `README_EN.md` 验证段补 `windows-cli` 作业；`docs/COMPLIANCE.md` §1.2 CLI 面补「Windows 与 Linux 均入 CI」。
- 实现与解析行为不变；四后端测试数仍为 native 124、js 89、wasm 109、wasm-gc 81。

## [0.6.1] - 2026-12-15

- 文档修正：`README.md` / `README_EN.md` 的四后端测试表与 `CONTRIBUTION.md` 的计数行同步为 0.6.0 实测值（内核 81，native 124 / js 89 / wasm 109 / wasm-gc 81），并标注 GitHub Release 尚在 `v0.5.2`（`v0.6.0` / `v0.6.1` 的 tag 已推，Release 条目待维护者创建）。实现与 0.6.0 相同。

## [0.6.0] - 2026-12-15

- 路径段字符集改为可逆百分号编码：`audit/api_spec.mbt` 的 `normalize_segment` 把不在 `[a-z0-9._-]` 的字符按 UTF-8 字节编码为 `%hh`（小写十六进制，`%` 自身编码为 `%25`），`audit/audit.mbt` 的 `is_id_char` 接受 `%`；整段 `{name}` 仍映射为 `param-<name>`。映射可逆，且不改变此前已被接受的 ID。效果：Discord `specs/openapi.json`（commit `a69cfd5c`，1,208,634 B）250/250 操作、OpenAI `openapi.json`（commit `f74d8bb`，5,467,113 B）425/425 操作，退出码均 0（0.5.2 在 `/applications/@me`、`/responses?beta=true` 退出码 2）。
- AsyncAPI 频道名支持段内 `{param}`：不再报 `unbalanced brace`，改走同一套百分号编码（`{streetlightId}` → `%7bstreetlightid%7d`）；`asyncapi/spec` v2.6.0 的 `examples/streetlights-kafka.yml`（5,655 B）读出 4 个操作、退出码 0。
- 新增两条测试：`path segments outside the id charset are percent-encoded and stable` 与 `AsyncAPI channel names with in-segment parameters keep stable ids`（都断言两次解析的 ID 完全一致）。四后端测试数：native 124、js 89、wasm 109、wasm-gc 81。
- 第三方 OpenAPI 3.1 的 schema 深度实测：Discord 自比较 3,060/3,060（13.97 s、峰值 21.9 MiB）、OpenAI 自比较 8,059/8,059（110.53 s、63.1 MiB），退出码均 0；日志在 `docs/evidence/2026-12-14-schema-depth-third-party/`。
- wasm-gc 再核：`examples/spec-probe --synthetic 14400000 schema` 在 native / wasm / wasm-gc 三后端计数一致（14,406,342 字节、7,665 项、2,555 引用全解析、0 失败）；文件模式 wasm-gc 退出码 2（core 无 wasm-gc 宿主文件 IO，属上游限制、非本库缺陷），wasm 文件模式正常（1,288 操作、2,337 ms）。宿主注入方案已评估：wasm-gc 无 stdin、Windows 命令行总长上限约 32 KB，无可复现注入路径，本轮不做。证据：`docs/evidence/2026-12-14-wasm-gc-synthetic/`。
- `docs/COMPLIANCE.md` §1.5 从 8 行收缩为 5 行：待补 0 项；已实测关闭 2 项（schema 深度覆盖面、第三方 AsyncAPI 语料）、永久边界 3 项（wasm-gc 上游限制、`allOf`/`oneOf` 展开、参数名/状态码归一化）。§1.3 的 25 项归类未动。
- 证据目录：`docs/evidence/2026-12-14-path-segment-charset/`、`docs/evidence/2026-12-14-asyncapi-inline-params/`、`docs/evidence/2026-12-14-schema-depth-third-party/`、`docs/evidence/2026-12-14-wasm-gc-synthetic/`。

## [0.5.2] - 2026-12-14

- 新增 `docs/COMPLIANCE.md`（范围声明，全仓唯一范围定义处）：规范基线固定到修订号（OpenAPI 3.0.0 / 3.0.3 / 3.1.0、AsyncAPI 2.6.0，附官方地址与本机抓取日期与字节数）、六个能力面的一句话边界、25 项缺口的三分表（永久不做 25、待补实现 0、待补证据 0）、范围级待补 5 项（实现 3、证据 2；另列 1 项已实测关闭、2 项永久不做），以及终态定性句。`README.md` / `README_EN.md` §支持的规范与其边界 开头加指向该文件的入口句。
- 更正基线表述：GitHub REST 两份归档的 `openapi` 字段是 `3.0.3`（此前被写成 OpenAPI 3.1），OAI Petstore 两份是 `3.0.0`，AsyncAPI 语料是 `2.6.0`；README 的来源列改为修订号，许可证按文件内声明分别标注（`petstore.json` MIT、`petstore-expanded.json` Apache 2.0）。
- 写明证据层级：GitHub REST（14 MB）与 Petstore 的 schema 深度覆盖各自独立、不能互相顶替；14 MB 的数字见下条本轮实测。
- 14 MB 真实归档补跑 schema 深度（2026-12-14 单样本）：`25825/25894 topics covered`、缺 69、孤立 25、退出码 1、1,458.44 s、峰值 156.8 MiB；69 + 25 项逐类归因（缺失：62 个响应字段 + 2 个响应 + 5 个请求体字段；孤立：18 个 `451` 字段 + 7 个 `202`/`451` 响应），全部是 2022→2026 的真实 schema 变更，无解析失败。数字与限制写进 `docs/COMPLIANCE.md` §1.5。
- 第三方语料实测：`asyncapi/spec` v2.6.0 的 `examples/slack-rtm.yml` 读出 2 个操作（退出码 0），`examples/streetlights-kafka.yml` 因频道名段内 `{streetlightId}` 报 `unbalanced brace`（退出码 2）；Discord 与 OpenAI 的 OpenAPI 3.1 文档分别因 `/applications/@me` 的 `@` 与 `/responses?beta=true` 的 `?`/`=` 被路径字符集拒绝（退出码 2）。两条都记为 1.5 的实现缺口，本轮不改实现。
- `docs/COMPLIANCE.md` §1.1 / §1.2 / §1.3 同步：第三方语料进基线表；「只读 `paths` 下操作」补上规模（1,288 个操作 → schema 深度 25,894 项）；1.3 的计数注与 1.5 的待补项数（实现 3、证据 2）对齐。
- `docs/规范覆盖缺口.md` 补下载地址（固定 commit `e2a7747`）、目标路径、字节数校对与运行命令，并新增「证据边界」一节（其中「未做 schema 深度」已改为本轮实测结果）。

## [0.5.1] - 2026-12-14

- 修复相对 `$ref` 在 POSIX 绝对路径下丢失根的问题：`/home/x/spec.json` 过去把 `./common.json` 拼成 `home/x/common.json`，在 Linux 上永不命中（Windows 的 `E:/...` 因盘符段非空而掩盖了它）；`dc9019a` 的 CI `demo` 作业就是因此失败。现保留根分隔符，并加了三条回归断言（POSIX 绝对路径、Windows 盘符、相对路径）。
- OpenAPI / AsyncAPI 适配器容忍路径项/频道项的结构性键（`description`、`summary`、path 级 `parameters`、`servers`、`bindings`、`deprecated`），不再把它们当作未知动词；其他未知键仍然失败关闭。带频道说明的真实 AsyncAPI 文档因此可直接读。
- `examples/spec-probe` 新增 `--synthetic <chars>` 内存生成模式，并可在 wasm-gc 上运行：真实 14 MB 归档在 wasm-gc 仍读不进（`moonbitlang/core/async/fs` 与 `async/stdio` 的整包实现与 import 都限定在 native / wasm），但同规模的合成文档可以用同一套「解析 → `$ref` 全树遍历 → 操作映射」管线跑出计数与耗时。
- 新增 `scripts/measure_spec_perf.py`：打印机器信息，按 5 个样本测 14 MB 归档（native / wasm）与合成文档（native / wasm / wasm-gc）的耗时与峰值内存（native 为程序本身，wasm/wasm-gc 为 `moonrun` 进程）。
- 新增 `.github/workflows/code-scanning.yml` 与 `scripts/check_sarif_report.py`：本地一条命令产出 SARIF 并校验 code scanning 需要的最小契约，CI 侧用 `github/codeql-action/upload-sarif@v3` 上传，缺口以 code scanning 告警出现在能力 ID 上。本仓 2026-12-13 推送实跑：`capability-sarif` 27 s 成功（run `49110813037`），同一提交的 CI 五个作业全绿（run `49110813018`）。
- 端到端语料扩到**七段**：新增 AsyncAPI 2.6 事件清单三版（2026-04 / 05 / 06），验证「换规范家族 + 翻译 + 重排频道」不误报（4/4），以及「合并掉一个订阅能力」被点名（3/4，缺 `subscribe-orders-settled`）。
- README 增加 OAI Petstore 真实规范的 `--spec-depth schema` 覆盖度量：`petstore-expanded` 自比较 26/26、`petstore` 自比较 23/23；两份示例之间的覆盖比例与缺口口径只在 `README.md` §支持的规范与其边界 定义一次，逐条缺口见 `docs/规范覆盖缺口.md`。
- 四后端测试数（2026-12-13 本机实测，全部通过）：native 122、js 87、wasm 107、wasm-gc 79；`moon fmt --check` 与四目标 `check --deny-warn` 全绿。

- 文档口径统一：`README.md` / `README_EN.md` 新增「支持的规范与其边界」，把「支持」拆成可读性与覆盖度两层，三份规范（GitHub REST OpenAPI 3.1、OAI Petstore 3.0 示例、AsyncAPI 2.6）用同一模板给出基准来源、语料规模、分子/分母与未覆盖项去向；覆盖比例只在 README 该节定义一次。新增 `docs/规范覆盖缺口.md`，逐条列出 Petstore 的 14 项缺失与 11 项孤立并标注成因（并更正此前误记的「孤立 12 项」）。性能表下写明合成语料与真实归档的差别；四后端测试数给出 79（内核）/ 28、8、0（`remote/`）/ 15、0（`cmd`）的逐包分解；SARIF 定位写明不是符合性认定；发布状态区分已发布 `0.5.0` 与 `main` 上未发布提交。

## [0.5.0] - 2026-12-12

- 新增参数/字段级能力视图 `--spec-depth schema`（`audit.SpecDepth::{Operations, Schema}`）：每个操作额外产出参数（`<op>.param.<name>`）、请求体顶层字段（`<op>.body.<field>`）、响应（`<op>.response.<status>`）与其顶层字段的能力项，仍以能力 ID 为单位输出。类型不进 ID、只进标题：类型变化不是能力消失，也不做类型等价判断。`examples/specs/` 的 v0.4 → v0.5 夹具在 Schema 深度报 `14/16`，点名 `get-backups.param.state` 与 `get-backups-param-backup-id.response.200.bytes`；同两版在 Operations 深度仍是 `3/3`。
- 新增多文件规范目录入口 `--ref-dir DIR`：启动时把目录下所有 JSON/YAML 文档一次读入（上限 4096），`$ref` 加载器变成查表；指向目录外的引用仍失败关闭（`ref-missing`）。`examples/specs/` 是常驻夹具。
- 新增可复用的 14 MB 探针 `examples/spec-probe`（native / wasm）：统计操作数、`$ref` 总数与解析数并计时。本机实测两版 GitHub REST 归档均为 1288 个操作、10943 / 10939 处引用全解析、0 失败；native 1800–1913 ms、wasm 1278–1635 ms。wasm-gc 因 core `async/fs`、`async/stdio` 的 FFI 只在 native/wasm 编译而阻塞，原因已写入文档。
- 端到端语料增加第 5 段：同一份能力清单的 JSON 形式与中文手册比较 `14/14` 干净，证明换格式不是换能力。
- `docs/ROADMAP.md` 与代码逐条重新对齐：删掉各轮已完成的「未执行」条目，改为当前状态总表 + 旧条目的去向，每条附证据与剩余缺口。
- 四后端测试数（2026-12-12 本机实测，全部通过）：native 120、js 85、wasm 105、wasm-gc 77。
- 新增端到端语料 `examples/corpus/`：同一份 14 项能力清单写成中文手册与英文手册（标题全部翻译、章节顺序与层级不同），另有 6 项备份 API 能力写成 OpenAPI YAML。`python scripts/check_e2e_corpus.py` 一条命令复现四段结果：翻译/移章不误报（14/14，退出码 0）、删掉一项能力必报（13/14，点名 `restore-point` 与所属文档）、中文 TSV 对 YAML 规范 6/6 干净、规范删掉一个 operation 必报（5/6，点名 `post-backups-param-backup-id-restore`）。同一行为另有 native 仓内测试兜底。
- 新增 YAML 输入适配：YAML 先读成 `@json.Json`，再进入与 JSON **同一个**形状分派（`paths`/`channels` 走规范适配器，否则按能力清单），身份规则、`$ref` 解析与错误码不新开一条旁路。支持块映射与块序列、普通与引号标量、流式集合、`|`/`>` 块标量、注释与文档标记；制表符缩进、锚点/别名、标签、复杂键、第二个文档与重复键失败关闭。
- CLI 输入分派扩展：`.yaml`/`.yml` 走 YAML 适配器，`.md` 目标按严格标注抽成能力列表，于是「必需清单 vs 多语言手册」可直接在一张表里比较。
- 远程三项能力落地，且都接进同一处 `run_fetch`：请求头（`headers~`，配 `bearer_headers` / `cookie_headers`；凭据只发首个 URL 的同源跳，跨源重定向丢头，非法头记 `remote-bad-header`）；自定义信任根（`fetch_json_trusted` / `fetch_text_with_transport(trust=…)`，native / wasm）；HTTP 代理入口（`fetch_json_via_proxy` / `fetch_text_with_transport(proxy=…)`，native / wasm）。文档如实标注缺口：经代理时 DNS 重绑定不闭环，代理自身地址不受本包策略约束；js 后端既无代理也无信任根入口。
- CLI 新增 `--bearer <token>` 与 `--cookie name=value`，均要求 `--remote`，并在参数解析阶段就完成头校验。
- 响应体驻留内存给出隔离测量（`python scripts/measure_memory.py`）：每次一个新进程，取 OS `PeakWorkingSetSize`。本机实测接受 256 KiB → 8.36 MiB、1 MiB → 11.38、4 MiB → 23.39、16 MiB → 71.39 MiB（基线本身在 8.0–8.6 MiB 间波动，故以绝对峰值为准）；上限 1 MiB 而对端仍要发 16 MiB 或 64 MiB 时为 8.86 MiB，即驻留由上限与已接受字节决定。
- 产物体积复测（`python scripts/measure_sizes.py`，含 wasm / wasm-gc 测试产物，2026-12-12 重测）：wasm 最大为 `remote.blackbox_test.wasm` 2,271,448 B、`remote-probe.wasm` 1,704,047 B（release 621,985 B）、`audit.blackbox_test.wasm` 753,017 B；wasm-gc 最大 `audit.blackbox_test.wasm` 507,351 B；native CLI 2,035,200 B；js demo 76,754 B。仓内不存在约 14 MB 的编译产物——`14 MB` 指 GitHub REST 规范语料的大小，文档已按实测更正。
- 第八轮补强时的四后端测试数为 native 116、js 85、wasm 105、wasm-gc 77（2026-12-11）；第九轮新增 4 条 native 用例后为 120 / 85 / 105 / 77（见上）。
- CI 的 `demo` 作业增加 `check_e2e_corpus.py`（不联网）。

## [0.4.0] - 2026-12-09

- 新增解析后地址固定，闭合 DNS 重绑定窗口：`pinned_tunnel` 用 `@socket.Addr::resolve` 解析一次，对解析结果本身复核公网地址策略，再直连这个已校验的 IP 字面量，不再发生第二次解析；被拒的解析结果抛 `PrivateAddressError`，在抓取层归 `remote-private-address`。HTTPS 的 SNI 与证书主机名仍按 URL 原主机名校验。
- 新增 `fetch_json_pinned` / `fetch_text_pinned`（native / wasm）。js 后端把整次交换交给宿主运行时、`@socket` 无类型，因此这两个入口在 js 上不导出，而不是降级成只查字面量的假防护。
- 新增 `fetch_text_with_dialer(url, dialer~)`：通过 core 的 `Proxy::custom_tunnel` 注入连接工厂，是宿主自定义地址策略的接缝；`pinned_tunnel` 为随包实现。
- 新增 `ip_is_public`：对解析后的地址判定公网性，覆盖 IPv4 未指定/回环/私网/链路本地/CGNAT/文档段/基准段/组播与保留，IPv6 未指定/回环/链路本地/唯一本地/组播/带 zone index，以及 `::ffff:` 映射与 `::` 兼容形式按内嵌 IPv4 判定。
- 重定向策略显式可选：新增 `RedirectPolicy::{Follow, NoFollow}` 与 `redirects~` 参数；`NoFollow` 下任何 3xx 直接记 `remote-bad-status` 且不读 `Location`。
- CLI 新增 `--remote` 与 `--no-follow`：`http(s)` 输入默认拒绝、零网络访问，加 `--remote` 才经 `fetch_text_pinned` 抓取；`--no-follow` 依赖 `--remote`。URL 格式推断忽略查询串与 fragment。
- 字面地址策略同步收紧：IPv4 增加 192.0.2.0/24、198.51.100.0/24、203.0.113.0/24 文档段与 198.18.0.0/15 基准段。
- 固定单一地址放弃了 Happy-Eyeballs 回退，解析改用 `FavorV4`（无 A 记录时仍回落 IPv6）。本机实测 `raw.githubusercontent.com` 的 4 个 AAAA 中 2 个 6 秒超时不可达、4 个 A 全部连通，故取此偏好；首选地址不可达时结果是超时，不改连未校验地址。
- `examples/remote-probe` 扩到 native / wasm / js 三后端，新增 D 组（地址固定）、D2 组（重定向开关）、D3 组（重绑定形状对照）；补齐此前 wasm/js 未跑本地受控证书端点的缺口。
- `scripts/check_cli.py` 增加远程开关验收段（默认拒绝、`--no-follow` 依赖、`--remote` 拒私网字面量、重复选项、`--help` 文案），全部不联网，随 CI 的 `demo` 作业执行。
- 本轮四后端严格检查与测试通过：native 103/103、js 78/78、wasm 94/94、wasm-gc 72/72（基线 96/78/87/72，native 与 wasm 各 +7）。

## [0.3.2] - 2026-12-09

- 修复 RFC 6901 空成员名语义：只忽略 JSON Pointer 起始 `/` 产生的首个分隔段，后续空段可解析对象空键与尾随空成员；非空 fragment 未以 `/` 起始时失败为 `ref-invalid`，新增 3 条回归测试。
- 新增 `fetch_json_public` 公网字面地址策略：初始请求和每次重定向前拒绝 localhost、用户信息 authority、IPv4 回环/私网/链路本地/CGNAT/未指定/组播范围及 IPv6 `::`/`::1`，稳定标签为 `remote-private-address`；文档明确 DNS 重绑定仍需宿主传输层闭环。
- 本轮四后端严格检查与测试通过：native 96/96、js 78/78、wasm 87/87、wasm-gc 72/72。

## [0.3.1] - 2026-12-09

- 新增 `remote/` 包：为 `$ref` 解析提供可选的 `http(s)` 文档预取，同一 URL 在一次审计内只抓一次；超时、响应字节上限、非 2xx、非法 JSON 与不可达均降级为带 `remote-*` 明细标签的 `Result`，不静默跳过。
- 响应体分块边读边判 `max_bytes`：每读完一块核对累计字节，超限立即关闭连接、不再读取剩余体，驻留内存不超过上限加一个在途 chunk。
- 重定向最小跟随：`301/302/303/307/308` 带 `Location` 时按当前 URL 解析相对路径，只允许 `http`/`https`，最多 3 跳并做环检测；整条链共用同一超时预算，每跳仍受分块上限约束；超限/超跳/环分别记 `remote-oversized` / `remote-too-many-redirects`。
- 传输只复用工具链自带 `moonbitlang/core/async/http`（Apache-2.0），未引入第三方 HTTP 库；`remote/` 编译到 native / wasm / js。
- 新增 OpenAPI 3.x / AsyncAPI 2.x 能力清单适配器：每个 operation 映射为稳定 topic ID（动词 + 归一化路径，参数段 `{user_id}` 记为 `param-user-id`），复用核心 `TopicSpec` 与比较内核；非法 JSON、缺 `paths`/`channels`、重复 `operationId`、非法路径模板、非对象节点与未知动词全部失败关闭。
- 新增多基线并排趋势视图：对多次历史审计记录按主题统计首次出现、最后出现、覆盖次数与逐发布存在曲线，条目按 topic ID 确定性排序，输出文本、JSON 与 SARIF 2.1.0；SARIF 记录各发布的 missing、duplicate、orphan 三类问题，按 topic ID 升序、发布下标升序确定性排序，干净趋势 `results` 为空；严格拒绝空必需清单、空发布集、重复发布标签与非法规格。
- 新增 CLI help 快照适配器：解析捕获的 `--help` 文本，命令主题 `cmd-<command>`、flag 主题 `<command>-<flag>`（小写、`_` 转 `-`），复用核心 `TopicSpec` 与比较内核；空命令、重复命令、重复 flag、非法 flag 名、无法识别裸 token 与无命令快照全部失败关闭；CLI 提供 `help-snapshot` 子命令，退出码沿用 0/1/2。
- OpenAPI 适配器在 OAI 公开示例 `petstore.json`（固定 commit `e2a7747e4483544babff9210c1ac98e8ff667fae`，CC BY 4.0）上完成自比较与裁剪缺失回放，统计与限制记入参赛资料语料评估文档；语料不入库。
- 跨版本真实语料趋势：在 `github/rest-api-description` 两份日期归档规范（固定 commit `b92256ce46b5b43d8b43e016c9a8158167a23b0a`，MIT）上接入 `trend` 流程实测，1288 个操作双向比较与两版本趋势均干净、操作面零漂移；统计、复现命令与 `$ref` 限制记入参赛资料语料评估文档，语料不入库。
- OpenAPI 归一化兼容根路径 `/`，映射为 `<verb>-root`。
- 新增本地 `$ref` 解析：支持同文档 `#/...` JSON Pointer 与相对路径跨文件引用（`./`、`../`，文件由调用方提供的加载器读取）；循环引用、缺失目标、非法引用分别以 `ref-cycle` / `ref-missing` / `ref-invalid` 稳定错误码失败关闭，不无限递归；OpenAPI 适配器在提取 `operationId`/`summary` 前先解引用路径项与操作节点。14MB GitHub REST 两份归档规范全树清点 10943 / 10939 处引用全部解析成功，无循环、无缺失；wasm 复测一致，js 后端无宿主文件绑定，仅在内存测试中跑小样本。
- `$ref` 指针支持数组下标（RFC 6901）：非负整数段选中该元素，越界记 `ref-missing`，非数字段、前导零 `01`、追加标记 `-` 与溢出 Int32 的超长下标记 `ref-invalid`，不静默跳过；新增 7 条单测（正例选中、越界、非数字、`-`、前导零、溢出、经数组下标的循环引用）。
- 文档补端到端耗时口径（README）：三个验收脚本合计 4.9 s、`moon clean` 后首次 `check_cli.py` 5.8 s、热树门禁 10.7 s、冷构建后完整测试 18.5 s，标注含构建与冷热态、仅作量级参考。
- 四后端测试计数（2026-12-09 发版时本机实测）：native 90、js 72、wasm 81、wasm-gc 69，全部通过。

## [0.3.0] - 2026-12-07

- CLI 重构为显式 `markdown` / `inventory` / `collection` / `diff` 子命令，旧版双文件形式按扩展名自动探测；拒绝重复选项、互斥输出格式、未知参数与缺失选项值。
- 新增 SARIF 2.1.0 机器可读报告：每条结果携带 ruleId、topicId、工件位置与问题类别，结果按类别、topic ID、所属分组确定性排序。
- 新增多文档集合比较：一份必需清单对多个实现/语言/版本目标，聚合 `covered_in_all` 与 `covered_in_any` 覆盖率，按文档分组报告问题；严格拒绝空必需清单、空目标集与重复目标名。
- 新增 JSON 能力清单适配器（`{"capabilities":[{"id":"...","title":"..."}]}`），复用核心 `TopicSpec` 模型；非法 JSON、缺字段、类型错误与非法 ID 全部失败关闭。
- 新增版本生命周期差异：两次审计之间分类为新增、已解决、仍存在问题，输出覆盖率趋势与过期抑制清单；仅已解决改进不失败门禁。
- 问题 JSON 对象补充所属文档字段；基线抑制保留原始完整报告，过期抑制以退出码 2 拒绝。
- 四后端测试矩阵（native、js、wasm、wasm-gc）与独立进程 CLI 验收覆盖退出码 0/1/2、JSON、SARIF、集合与生命周期输出。

## [0.2.0] - 2026-12-06

- 从单文档目录原型升级为跨文档主题覆盖审计内核；
- 支持显式稳定主题 ID、改名/翻译/移动容忍，以及缺失、重复和孤立主题诊断；
- 新增严格标注校验、文本和 JSON 报告；
- 新增显式基线与过期抑制检测；
- 新增 Native 文件 CLI 和稳定的 0/1/2 退出码；
- 新增四后端测试矩阵、独立进程 CLI 验收和双语迁移遗漏回放。

## [0.1.0] - 2026-11-09

- 初始节点池、层级图、Markdown 标题解析、度量和 ASCII 树原型。
