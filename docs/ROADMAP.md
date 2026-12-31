# moon-facet 滚动验收 backlog

> **2026-12-12 重新对齐；2026-12-13 复核**：本文档逐条对过代码与实测。状态只取 `已完成` / `进行中` / `阻塞`（阻塞必须写原因）与“下一轮候选”，每条都要有可复核的证据来源。已完成的事项只留在 §当前状态总表 与 §历史轮次记录（按轮记录当轮做成了什么），**不在任何地方保留“这一轮没做”的叙述**。

## 当前状态总表

| 条目 | 状态 | 证据（可复核） | 剩余缺口 |
| --- | --- | --- | --- |
| 稳定能力 ID 与跨格式/跨语言/跨版本覆盖比较 | 已完成 | `audit/`；`examples/corpus/`；`scripts/check_e2e_corpus.py`（一条命令 **17 段**，退出码 0）；`cmd/moon-facet` 内 native 测试 | 不判断正文语义与翻译质量 |
| Markdown / TSV / JSON 能力清单适配 | 已完成 | `audit/audit.mbt`、`audit/json_list.mbt` | — |
| reStructuredText 标题子集、过渡块、字段列表与版本指令适配（`.rst` / `--format rst`） | 已完成 | `parse/rst.mbt`、`parse/parse_test.mbt`（27 条 RST 测试，含 overline、下划线不足、空标题、中文标题、顶格缩进、共享规范化、`~`/`^`/`"` 层级、混合文档层级、过渡块正常/边界拒绝、字段列表单/多字段/续行/边界拒绝与版本指令单指令/跨空行/三指令组合/多段内容块/未归属记录）；`audit/audit.mbt` `extract_topics_rst*` / `compare_rst*` 复用同一 `{#topic-id}` 归一化并附带可选 `since`/`changed`/`deprecated`；`cmd/moon-facet/main.mbt` `--format markdown|rst|adoc` 与 `.rst` 自动识别/显式覆盖（2 条 cmd 测试）及版本字段包含输出测试；`examples/corpus/rst/` 与 `scripts/check_e2e_corpus.py` 第 8–15 段（新增能力、删除能力、章节移动不算缺口、完整覆盖、`~`/`^` 层级、过渡块、字段列表、版本指令）；外部 Sphinx v7.4.7 `basics.rst` 回放见 `docs/evidence/2026-12-16-rst-external/` 与 `PROVENANCE.md`（2026-12-16 完成） | 支持 `=`/`-`/`~`/`^`/`"` 1–5 级标题子集、docutils 过渡块、顶层字段列表与 `versionadded`/`versionchanged`/`deprecated` 版本指令（版本信息以可选 `since`/`changed`/`deprecated` 进入 inventory 输出）；不解析其他指令/角色/选项列表等 reST 正文结构；完整 AsciiDoc 语言与 TSV 之外其他新增格式本轮不做（AsciiDoc 标题/属性行子集见 0.8.6 行） |
| AsciiDoc 标题与属性行子集适配（`.adoc` / `--format adoc`） | 已完成 | `parse/adoc.mbt`、`parse/parse_test.mbt`（5 条 AsciiDoc 测试：多级标题、`=` 后无空格拒绝、属性行不干扰标题、属性行在文档首/中间位置、其他结构按正文）；`audit/audit.mbt` `extract_topics_adoc*` / `compare_adoc*` 复用同一 `{#topic-id}` 归一化（1 条 audit 测试）；`cmd/moon-facet/main.mbt` `.adoc` 扩展名推断与 `--format markdown|rst|adoc` 覆盖（1 条 cmd 测试）；`examples/corpus/adoc/handbook-v0.8.6.adoc` 与 `scripts/check_e2e_corpus.py` 第 16 段（7/7 覆盖）；规则依据 Asciidoctor 文档 `Section Titles and Levels`、`Attribute Entries`、`Valid user-defined names` | 只支持标题与属性行子集（`=` 数量映射 1–6 级、属性行跳过不进正文、列表/块/宏按正文处理），不解析 AsciiDoc 其余语法，**不称完整支持 AsciiDoc** |
| 基线锁文件（`facet.lock.json`） | 已完成 | `audit/lock.mbt`（`build_topic_lock` / `encode_topic_lock` / `parse_topic_lock` / `compare_topic_lock`，`lockfileVersion: 1`、`hashAlgorithmVersion: fnv1a-64-v1` 64 位 FNV-1a 内容指纹）、`audit/lock_test.mbt`（4 条：确定性/可移植性、坏 JSON 与缺字段逐条、missing/added/drift 与退出码、必需标记漂移）；`cmd/moon-facet/main.mbt` `lock` 子命令与 `--baseline facet.lock.json`（文本/JSON/SARIF，退出码 0/1/3，旧文本基线不变，集合/差异模式退出 2）与 2 条 cmd 测试；`examples/corpus/lock/` 与 `scripts/check_e2e_corpus.py` 第 17 段；`scripts/check_cli.py` 锁文件断言 | 内容指纹非密码学强度；锁文件基线仅支持双输入比较 |
| 真实仓库案例（三仓声明覆盖） | 已完成 | `docs/CASE_STUDY_THREE_REPOS.md`（2026-12-30 快照，0.8.11 时点历史快照、0.9.0 未刷新三仓数字：`moon-opcua-client` 0.11.0 / `1b23f82` 39/35、`moon-mqtt` 0.7.15 / `ce02464` 19/18、`moon-power-flow` 0.6.11 / `6bc20fd` 23/15，退出码均为 1；2026-12-18 旧快照 `54c33fe` / `8150d70` / `78010a1` 37/32、19/18、22/14 保留为历史并注明原 commit；`docs/evidence/2026-12-16-cross-repo/extract.py` 规则未变；0.8.10 补「opcua 的 topic ID 从哪来」与 0.8.11 的原 5 条 Partial 变化逐条记录（`opcua-4-2-04`/`4-3-07`/`4-5-15` 仍 Partial，`4-5-25` 变 Supported，`4-6-27` 漂移为 `4-6-28` 仍 Partial）；`README.md` / `README_EN.md` 首屏引用） | 外部仓不在本仓 CI，需要按固定 commit checkout；`extract.py` 规则按三仓文档结构编写 |
| 声明 vs 实际实现判定（future work，不是 bug） | 下一轮候选 | `docs/CASE_STUDY_THREE_REPOS.md` §局限：当前只判定「声明 vs 声明」，`actual.tsv` 写什么就信什么；`docs/COMPLIANCE.md` §1.2 删除检测也只按能力 ID 集合比较 | 需要从源码/测试抽取实际实现面的新适配器与证据链；属范围扩展，不是现有缺陷，本轮不做 |
| 维护约定（改了规则或输出之后） | 已完成 | `CONTRIBUTING.md`：运行 `scripts/check_sarif_report.py` 重新生成并一并提交 `capability-gaps.sarif`；CI `demo` / `windows-cli` / `code-scanning` 以 `git diff --exit-code -- capability-gaps.sarif` 断言不漂移；环境不稳定先修稳定性，禁止 `|| true` | — |
| 外部公开文档案例（固定 commit 回放） | 已完成 | `scripts/check_external_case.py`；`docs/EXTERNAL_CASES.md`；`docs/evidence/2026-12-31-external-case/`：`rust-lang/mdBook` `v0.5.4`（MPL-2.0）`required=31 covered=31 missing=0 duplicate=0 orphan=3` 退出码 1；`rust-lang/book` `trpl-v0.3.0`（MIT OR Apache-2.0）`required=111 covered=111 missing=0 duplicate=0 orphan=0` 退出码 0；固定 commit 归档只下载到系统临时目录，上游语料不入库；上游 Markdown 不含 `{#topic-id}`，脚本只在临时派生副本给每文件首个 ATX 标题加路径派生 ID 标注 | 不是外部项目采用证据；只比较 `SUMMARY.md` 声明页与资料目录实际文件首个标题，不比较子标题/正文语义；需要网络，脚本不进 CI |
| 文档版本一致性检查 | 已完成 | `scripts/check_doc_consistency.py`（只读校验 `moon.mod`、`CHANGELOG.md` 最新版本段、`README.md`/`README_EN.md` 安装锚点、`docs/ACCEPTANCE.md` 首部与 `docs/COMPLIANCE.md` 核实时点版本，不一致打印 `文件:行号` 并非零退出；不扫描历史 CHANGELOG，README 历史语境行显式白名单）；CI `demo` 新增 step `Verify documentation version consistency`（无 `|| true`） | 仅校验版本锚点，不校验能力声明/测试数字 |
| YAML 规范与 YAML 能力清单（与 JSON 同一管线） | 已完成 | `audit/yaml.mbt`、`audit/yaml_test.mbt`（5 条）；`parse_yaml_inventory_with` | 锚点/别名、标签、复杂键、多文档、重复键显式拒绝 |
| OpenAPI 3.0/3.1 与 AsyncAPI 2.x 操作级能力 | 已完成 | `audit/api_spec.mbt`；`examples/corpus/api-v0.4.yaml` 6/6；`examples/corpus/events-2026-0*.yaml`（AsyncAPI 2.6，4/4 与 3/4）；可读子集与覆盖率口径见 `README.md` §支持的规范与其边界 | 只取 `paths`/`channels` 与操作节点；`webhooks`/`callbacks`/`links`/`allOf` 展开不做；路径项/频道项的结构性键跳过，其他未知键仍失败关闭 |
| 参数/字段级能力（`--spec-depth schema`） | 已完成 | `audit/api_spec.mbt` `append_schema_entries`；`examples/specs/` 夹具；`cmd` 测试断言 `get-backups.param.state` 等 | 类型/必填/默认值只进标题、不进 ID，也不做类型等价判断 |
| 多文件规范目录读取入口（`--ref-dir`） | 已完成 | `cmd/moon-facet/main.mbt` `load_ref_dir` / `spec_loader`；`examples/specs/` 跨文件 `$ref`；`cmd` 测试 | 只加载目录内文档，指向目录外的引用失败关闭；目录上限 4096 个文档 |
| 远程文档抓取（超时、字节上限、重定向、失败关闭） | 已完成 | `remote/fetch.mbt`；`remote/remote_test.mbt` | — |
| 认证头 Bearer / Cookie | 已完成 | `remote/auth.mbt`；测试：服务端判定 Bearer 通过、跨源 302 后第二源看到空值 | CLI 只在 native；js/wasm-gc 走宿主同源策略 |
| 自定义 TLS 信任根 | 已完成 | `remote/transport.mbt` `fetch_json_trusted` / `fetch_text_with_transport(trust=)` | HTTPS 上的根替换由 `examples/remote-probe` 取证（需先生成证书材料）；js 后端 core 不支持 `trust` |
| HTTP 代理入口 | 已完成 | `remote/transport.mbt` `fetch_json_via_proxy`；测试：死代理不被绕过 | 代理与地址固定不可叠加；代理自身地址不受本包策略约束 |
| 解析后地址固定（DNS 重绑定闭环） | 已完成 | `remote/pin.mbt`；重绑定形状对照（同一可达服务被拒） | js 无该入口（编译期缺失） |
| 响应体驻留内存上限 | 已完成 | `scripts/measure_memory.py`：接受 16 MiB → +63.4 MiB；上限 1 MiB 而对端发 64 MiB → +0.9–1.4 MiB | 测量脚本 Windows 专用，其它平台打印 SKIP 并退出 0 |
| 14 MB 大型规范复测 | 已完成（操作级：真实语料 native / wasm；schema 深度：真实语料 native；wasm-gc：合成同规模文档） | 操作级 `python scripts/measure_spec_perf.py`：两版归档 5 样本 1334 / 972 ms 与 1336 / 991 ms，峰值 native 107.1 / 106.9 MiB、wasm（moonrun）15.7 MiB；**schema 深度**（第十三轮）：`25825/25894`、缺 69、孤立 25、退出码 1、单样本 1,458.44 s、峰值 156.8 MiB（见 §第十三轮与 `docs/COMPLIANCE.md` §1.5）；合成 14,406,342 字符在 native / wasm / wasm-gc 为 2263 / 1474 / 486 ms | wasm-gc 跑不了真实文件：core `async/fs`、`async/stdio` 的整包实现与 import 都限定 native / wasm，`read_text` 在 wasm-gc 不存在；合成模式只能证明同一管线的计算能力，不能代替真实文件；schema 深度只跑了单样本 |
| 真实规范（非 GitHub）参数级覆盖度量 | 已完成 | OAI Petstore 固定 commit `e2a7747`：`petstore-expanded` 自比 26/26、`petstore` 自比 23/23、两者比 12/26（缺 14、孤立 11，逐条见 `docs/规范覆盖缺口.md`）；比例与口径只在 `README.md` §支持的规范与其边界 定义一次（§第十轮、§第十一轮） | 语料不入库，需重新下载；类型/必填不参与 |
| SARIF 接 code scanning | 已完成 | `.github/workflows/code-scanning.yml`；`scripts/check_sarif_report.py`（本机 exit 0，1 条结果、779 字符）；`capability-gaps.sarif` 纳入版本控制（`.gitattributes` `*.sarif text eol=lf`），脚本用 POSIX 路径与 LF 写入；CI `demo` / `windows-cli` / `code-scanning` 重新生成并 `git diff --exit-code -- capability-gaps.sarif` 断言漂移即红 | 上传后的告警列表需在 GitHub 侧看，本地只能验证 SARIF 契约；SARIF 是诊断结果的输出格式，不是符合性认定 |
| 范围声明（封闭） | 已完成 | `docs/COMPLIANCE.md`：规范基线固定到修订号（OpenAPI 3.0.0 / 3.0.3 / 3.1.0、AsyncAPI 2.6.0，含官方地址与本机抓取日期）；六个能力面的一句话边界；25 项缺口三分表（永久不做 25、待补实现 0、待补证据 0）；§1.5 共 5 行：待补 0、已实测关闭 2、永久边界 3（其中 wasm-gc 为上游限制） | 「支持」= 结构子集可读，不是合规校验；表外修订号无实测证据 |
| 第三方规范语料实测 | 已完成 | `docs/evidence/2026-12-14-*/`：Discord `specs/openapi.json`（`a69cfd5c`，1,208,634 B）250 操作 / schema 3,060 项；OpenAI `openapi.json`（`f74d8bb`，5,467,113 B）425 操作 / schema 8,059 项；`asyncapi/spec` v2.6.0 `slack-rtm.yml` 2 操作、`streetlights-kafka.yml` 4 操作；全部退出码 0 | 都是自比较；语料不入库，按固定 commit 重下 |
| 跨版本能力演进核对（baseline → diff → trend） | 已完成 | `scripts/check_capability_evolution.py`；`docs/evidence/2026-12-16-capability-evolution/`：`moon-opcua-client` `v0.8.0`→`v0.9.0` 能力 34→35（1 条 `new/orphan`，退出码 1）、`moon-mqtt` `v0.7.3`→`v0.7.4` 能力 5→6（1 条 `new/orphan`，退出码 1）、`moon-power-flow` `v0.5.0`→`v0.6.0` 能力 13→13（该版本对无能力差异，退出码 0，README 给两版并排）；读 git 版本快照，外部仓工作区未被改动 | 不判断能力语义等价；只按稳定 ID 集合比较 |
| 版本与发布 | 已完成 | 注册表 `0.9.0` 为 Latest（2026-12-31：仅文档/证据——新增外部公开文档案例（`rust-lang/mdBook` v0.5.4 31/31 + 3 orphan、`rust-lang/book` trpl-v0.3.0 111/111 干净，固定 commit 归档只下载到临时目录）与只读文档版本一致性检查 `scripts/check_doc_consistency.py` 并接入 CI，无功能变更）；tag `v0.9.0` 与发布提交一致；GitHub Release `v0.9.0` 已建；上一版 `0.8.13`（2026-12-31：仅文档——新增 `参赛资料/README.md` 区分早期材料快照与公开语料评估记录；tag `v0.8.13` 与发布提交一致，Release 已建）；`0.8.12`（2026-12-31：仅文档——`docs/ACCEPTANCE.md` 清理旧 CI #46 引用并同步现时口径）；`0.8.11`（2026-12-30：仅文档/案例——三仓最新 tag 快照刷新（opcua 0.11.0 39/35、mqtt 0.7.15 19/18、power-flow 0.6.11 23/15，旧快照保留）、opcua 原 5 条 Partial 变化逐条记录、CONTRIBUTION/README 文档互链，无功能变更）；`0.8.10`（2026-12-19：仅文档——案例补 opcua topic ID 来源与 `CONFORMANCE.md` 行对照、新增 `CONTRIBUTING.md` SARIF 漂移维护约定，无功能变更）；`0.8.9`（2026-12-19：新增三仓真实仓库案例与如何复跑、`capability-gaps.sarif` 入库与 CI 漂移断言、ROADMAP 声明 vs 实现 future work，无功能变更）；`0.8.8`（2026-12-18：仅重新发布，把 `0.8.7` 漏掉的锁文件 CR 归一化、`.gitattributes` 与 4 条锁文件测试纳入包体，无功能变更）；`0.8.7`（2026-12-18：新增基线锁文件 `facet.lock.json` 与 `lock` 子命令、`--baseline facet.lock.json` 的 missing/added/baseline-drift 与退出码 3，补锁文件语料与 e2e 第 17 段；该版注册表包体早于 CR 归一化提交，已由 0.8.8 重发修正）；`0.8.5`（2026-12-18：RST 版本指令与可选 `since`/`changed`/`deprecated` 输出字段）；`0.8.4`（2026-12-18：字段列表解析与边界规则）；`0.8.3`（2026-12-17：RST 过渡块与边界规则）；`0.8.2`（2026-12-17：RST 标题层级扩展至 `~`/`^`/`"`，补季度证据索引与日期纠正）；`0.8.1` 相对 `0.8.0` 只修 Windows 旧代码页编码（修 CI #49 `windows-cli`；`.mbt` 未动）；`v0.8.0` 的 Release 不补建（该版 CI 红）；已建 `v0.6.0`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.0）、`v0.6.1`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.1）、`v0.6.2`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.2）、`v0.6.3`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.3）、`v0.6.4`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.4）与 `v0.7.0`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.7.0）、`v0.8.0`（见 `CHANGELOG.md`，Release 未建）、`v0.8.1`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.1）、`v0.8.2`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.2）、`v0.8.3`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.3）、`v0.8.4`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.4）、`v0.8.5`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.5）、`v0.8.6`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.6）、`v0.8.7`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.7）、`v0.8.8`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.8）、`v0.8.9`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.9）、`v0.8.10`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.10）、`v0.8.11`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.11）、`v0.8.12`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.12）、`v0.8.13`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.8.13）与 `v0.9.0`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.9.0） | `v0.8.0` GitHub Release 未建（0.8.0 的 `windows-cli` 红，由 0.8.1 修正）；`0.8.7` 的注册表包体落后一提交，由 `0.8.8` 重发闭合 |

## 旧条目的去向

早期各轮列过的待办，逐条落到今天（已完成的只在这里存一行指针）：

| 历史条目 | 今天的状态 | 落在哪里 |
| --- | --- | --- |
| 公网超大响应实测到 `remote-oversized` | 已完成 | 2026-12-08/09 公网 10.32 MiB 资源命中（README 公网实测表） |
| 认证头（Bearer/Cookie） | 已完成 | 第九轮：`remote/auth.mbt` + 测试 + CLI `--bearer` / `--cookie` |
| 对外 HTTP 代理入口 | 已完成 | 第九轮前（第八轮）：`remote/transport.mbt` `fetch_json_via_proxy` |
| `fetch_json` 暴露自定义信任根 | 已完成 | 第八轮：`fetch_json_trusted` / `fetch_text_with_transport(trust=)` |
| YAML 规范 | 已完成 | 第八轮：`audit/yaml.mbt`，与 JSON 同一形状分派 |
| 响应体驻留内存的精确隔离测量 | 已完成 | 第八轮：`scripts/measure_memory.py` + README 数字表 |
| 指针空成员名段 RFC 语义 | 已完成 | 0.3.2：只忽略起始 `/` 产生的首个分隔段 |
| 远程预取接入 CLI / CLI 远程开关 | 已完成 | 0.4.0：`--remote` / `--no-follow` |
| 重定向「不跟随」开关 | 已完成 | 0.4.0：`RedirectPolicy::NoFollow` |
| 跨文件规范目录多文件 CLI 读取 | 已完成 | 第九轮：`--ref-dir` |
| schema/参数级差异对比 | 已完成 | 第九轮：`--spec-depth schema`（以能力 ID 输出，不滑向 OpenAPI diff） |
| wasm 14 MB 复测 | 已完成 | 第九轮：`examples/spec-probe`，计数 1288 / 10943，耗时见 §第九轮 |
| wasm-gc 14 MB 复测 | 部分可测（第十轮） | 真实归档仍读不进：core `async/fs`、`async/stdio` 的 FFI 只编 native / wasm；`examples/spec-probe --synthetic` 用同规模合成文档在 wasm-gc 跑通（§第十轮） |
| js 后端大文件读取 | 阻塞 | 同一根因（js 连 `read_text` 都不存在）；js 只跑内存测试套件 |
| 升版与 mooncakes 发布 | 已完成 | 2026-12-14 注册表 `0.5.2` 为 Latest；`0.5.1` 与 `main` 同一提交（`fd896b9`），`0.5.2` 为文档校订版并打 tag `v0.5.2`，Release 列表 `v0.3.0`–`v0.5.2` | — |

## 九条审计

来源说明：截至 2026-12-08，未在本地评审规划目录、12 月参赛资料目录、本仓 `docs/` 与根目录找到组委会原始的「12 月验收九条」原文。章程侧可核对的通用底线是《MoonBit 黑客松赛事总纲-2026-11-29.md》§七（MoonBit 为主、仓库公开、能够运行、工作有效、开源合规、AI 可解释，以及月度通知补充的 CI 覆盖检查/构建/测试、至少一个可运行示例、核心路径测试、发布 mooncakes.io、OSI 许可证）。因此本仓九条口径由两部分合成：

- **用户给定六项**：月报结构、README 可复现、CI 覆盖 check/build/test、至少一个可运行示例、mooncakes 发布状态、许可证；
- **评审三项**（《四项目-代码评审-2026-12-08.md》moon-facet 节）：贡献地图、耗时区间口径、`$ref` 数组下标。

| 条目 | 现状 | 验收标准 | 证据来源 | 判定 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 月报结构 | 章程/总纲未要求独立月报文档；仓库有 `docs/REPORT-2026-12.md`，`CONTRIBUTION.md` 四段（基线—新增—验证—边界）可复用为月度闭环载体 | 赛事交付留有可复用的月度闭环材料，数字均基于实测、不编造 | 总纲 §七；`CONTRIBUTION.md`；`docs/REPORT-2026-12.md` | 部分满足 | 已完成 |
| README 可复现 | 源码构建命令与 `moon add Duckweed/moon-facet@0.5.0` 安装命令可复现；README、`moon.mod` 与已发布的 `0.5.0` 一致 | README 安装与运行命令照抄可跑；版本与能力口径不夸大 | `README.md` 安装段；`moon.mod`；`CHANGELOG.md`；`scripts/check_release.py` | 满足 | 已完成 |
| CI 覆盖 check/build/test | `.github/workflows/ci.yml` 的 `target-matrix` 在 native/js/wasm/wasm-gc 四目标上分别跑 `fmt --check`、`check --deny-warn`、`build`、`test`；`demo` 作业跑示例与四个 Python 验收脚本（`check_cli`、`check_bilingual_corpus_test`、`check_release`、`check_e2e_corpus`）；另有 `.github/workflows/code-scanning.yml` 把 SARIF 上传到 code scanning（`scripts/check_sarif_report.py` 不进 CI，本机运行） | CI 覆盖检查、构建与测试流程，文档不虚标「CI 全绿」 | `.github/workflows/ci.yml`；`README.md` 验证段 | 满足 | 已完成 |
| 至少一个可运行示例 | `examples/demo`、`examples/corpus`（一条命令七段）、`examples/spec-probe` 均可运行 | 至少一个可运行示例，命令与输出摘要可复现 | `examples/demo/main.mbt`；`examples/corpus/`；`examples/spec-probe/main.mbt`；`README.md` 端到端案例段 | 满足 | 已完成 |
| mooncakes 发布状态 | 注册表 Latest 为 `0.5.0`（本机 `moon search` 实测）；tag `v0.5.0` 与 Release 均已推 | 项目已发布到 mooncakes.io；已发布内容与 README 能力声明对齐 | `moon search Duckweed/moon-facet`；`README.md` 发布状态段 | 满足 | 已完成 |
| 许可证 | `LICENSE` 为 MIT，`moon.mod` 的 `license = "MIT"` 一致；`PROVENANCE.md` 列明第三方来源与 `moonbitlang/core/*`（Apache-2.0）边界 | 使用 OSI 认可许可证，移植/参考来源与许可证可追溯 | `LICENSE`；`moon.mod`；`PROVENANCE.md` | 满足 | 已完成 |
| 贡献地图 | `CONTRIBUTION.md` 四段结构 + 每轮补强小节，数字为本机实测 | 评委能一页读完本期新增、验证方式与边界 | `CONTRIBUTION.md` | 满足 | 已完成 |
| 耗时区间口径 | README 与语料文档给区间并标注冷热态、是否含构建；14 MB 规范的分后端耗时随第十轮复测重记（见 §第十轮） | 解析耗时给区间不给单点，标注测量条件，冷热态与后端不混列 | `README.md` 耗时段；`参赛资料/公开语料评估-github-rest-versions.md`；`examples/spec-probe` | 满足 | 已完成 |
| `$ref` JSON Pointer | RFC 6901 数组下标、对象空键和尾随空成员片段均已实现；越界 `ref-missing`，非法数组段或缺起始 `/` 为 `ref-invalid`，循环 `ref-cycle` | 指针行为与文档一致，三类错误码稳定，不静默跳过 | `audit/ref_resolve.mbt`；`audit/audit_test.mbt`；`README.md` 错误码表 | 满足 | 已完成 |

## 当前阻塞

- **wasm-gc 的 14 MB 规范复测**：`moonbitlang/core/async/fs` 的 `moon.pkg` 把打开文件的 FFI 全部标成 `#cfg(target="native")` / `#cfg(target="wasm")`，`async/stdio` 同样只在 native+wasm 编译。因此 wasm-gc 目标下 `read_text` 直接不存在（`Value read_text not found in package fs`），文件内容无法进入 wasm-gc 线性内存。要解除阻塞需要 core 侧提供 wasm-gc 的宿主 IO 绑定，本仓无法在包内绕过。
- **js 后端大文件读取**：同一根因，已在 `README.md`「当前边界」与 `CONTRIBUTION.md` 固化。
- **0.5.0 发布与 Release**：已由维护者在 2026-12-13 完成（注册表 `0.5.0` 为 Latest，Release 列表 `v0.3.0`–`v0.5.0` 齐备）；仓库侧不再有待人工步骤。

## 历史轮次记录（按轮记录当轮做成了什么）

- **第二轮本机实测**（2026-12-08）：`moon fmt --check` 通过；四目标 `check --deny-warn` 通过；`moon test` 计数 native 84/84、js 72/72、wasm 75/75、wasm-gc 69/69；`remote/` 在 native/wasm 上跑通进程内本地服务抓取与递归预取，覆盖 404、非法 JSON、超限、不可达降级。
- **第三轮公网探针**（native，2026-12-08，`examples/remote-probe`，CI 不跑）：`https://jsonplaceholder.typicode.com/todos/1` 200 OK（83 字节）；`.../todos/999999` 404 记 `remote-bad-status`；`http://api.github.com` 301 不跟随、记 `remote-bad-status`；明文 http 端点 200 OK；10,824,159 字节的 raw.githubusercontent 大文件首轮 15 s `remote-timeout`、90 s 预算下 `remote-unreachable`。
- **第四轮本地受控 TLS 探针**（native/Windows Schannel，2026-12-08）：证书材料由 `local-certs/make_certs.py`（`cryptography` 51.0.1）生成到 `generated/`（gitignore 排除，私钥不入库）。A 组 `fetch_json`（SystemRoot）：18441 CA 签发正确 SAN、18442 自签、18443 SAN 仅 localhost、18444 过期，全部 `remote-unreachable`（链不受信）；18080 `/ok` 200 OK，`/500` 归 `remote-bad-status`。B 组直连 core `CustomPemFile(测试 CA)`：18441 `OK` 200/42 字节；18442 自签根、18443 主机名不匹配、18444 过期分别被 `TlsError` 拒绝。全程未用 `NoVerification`。
- **第五轮流式上限改造**（native，2026-12-08）：`fetch_json` 改走 `@http.get_stream`，用 `@buffer.Buffer` 分块累积，每读完一块核对累计字节，超 `max_bytes` 立即 `defer close()`；超时取消同样关连接。新增 1 条 native/wasm 门控单测（小响应通过、恰在阈值通过、超阈值归 `remote-oversized`）。四后端计数 native 85/85、js 72/72、wasm 76/76、wasm-gc 69/69。
- **第六轮重定向跟随**（native，2026-12-08）：`301/302/303/307/308` 读 `Location`，绝对/协议相对/绝对路径/相对路径四类按当前 URL 解析为绝对，仅 http/https；跳数上限 3 + 环检测；整链共享一个 `with_timeout_opt`；每跳仍走分块累积 + `max_bytes`。新增 5 条门控单测。公网 `http://api.github.com` 实测 1 跳后 200。四后端计数 native 90/90、js 72/72、wasm 81/81、wasm-gc 69/69。
- **第七轮地址固定 + 显式重定向策略 + CLI 远程开关**（2026-12-09，随 `0.4.0` 发布）：
  - **接缝核查**：core `client_connection.mbt` 确认带 `proxy~` 时先 `(proxy.setup)(hostname, port)` 拿 passthrough 连接，再在其上按原 hostname 叠 TLS，因此「解析 → 校验 → 连已校验 IP → passthrough」既固定地址又不破坏 SNI 与证书主机名校验。
  - **实现**：新增 `remote/pin.mbt`（`PrivateAddressError`、`ip_is_public`、`pinned_tunnel`）；`fetch_chain` / `run_fetch` / `dispatch_hop` 重构；新增 `RedirectPolicy::{Follow,NoFollow}`、`fetch_json_pinned`、`fetch_text_pinned`、`fetch_text_with_dialer`。CLI 增 `--remote` / `--no-follow`。
  - **js 边界**：core 的 js 后端没有 `@socket`，`ClientConnection` 也没有 `enter_passthrough_mode`，故 `pin.mbt` 与 `fetch_json_pinned` / `fetch_text_pinned` 全部 `#cfg` 到 native / wasm；`PrivateAddressError` 用 `#warnings("-unused_constructor")` 抑制 js 上的未用构造器。
  - **四后端实测**：native 103/103、js 78/78、wasm 94/94、wasm-gc 72/72。
  - **三后端受控证书复测**：native 与 wasm 的 A 组 4/4 链不受信、B 组 18441 OK 200/42 字节且自签根/主机名不符/过期三项分别拒绝；wasm 的错误文本为 `SChannel status 0x80090325`（纠正「wasm=OpenSSL」的旧假设）；js 四个端点全部 `remote-unreachable`，B 组正向对照因 core 标注 `trust` 不支持而 SKIP。
  - **D 组地址固定实测**：`fetch_json_pinned` 打 jsonplaceholder → OK 66 字符；打 `http://api.github.com` → OK 2262 字符（1 跳）；`NoFollow` → `remote-bad-status: … HTTP 301 (redirects disabled)`；`https://localhost:18441/ok` → `remote-private-address`。**D3 重绑定形状对照**：关掉字面门后 `fetch_text_with_dialer("http://localhost:18080/ok", dialer=pinned_tunnel)` → `remote-private-address: localhost resolved to 127.0.0.1`，而同一服务在 `fetch_json` 下取到 200/37 字符。
  - **一个已测量的设计代价**：固定单地址放弃 Happy-Eyeballs 回退；`raw.githubusercontent.com` 的 4 个 AAAA 中 2 个 6 s 不可达、4 个 A 全部连通（84–1108 ms），据此改用 `protocol=FavorV4`，首选地址不可达就超时，不改连未校验地址。
  - **CLI 验收**：默认远程输入 exit 2；`--no-follow` 单独给 exit 2；`--remote` 打回环 → `remote-private-address` exit 2；`--remote` 打两个 raw.githubusercontent TSV → `required=3, covered=2`，exit 1。
- **第八轮（2026-12-11，随 `0.5.0` 进入注册表）**：
  - **端到端语料**：`examples/corpus/`（14 项能力的中英文手册 + 6 项 API 能力的 YAML 规范 + 0.5 版删减件 + JSON 能力清单）与 `scripts/check_e2e_corpus.py`，一条命令跑「翻译/移章不误报」「删能力点名」「跨格式干净」「规范删 operation 点名」「JSON 清单 ≡ TSV」五段（第十轮扩到七段）。
  - **YAML 走同一管线**：YAML → `@json.Json` → 与 JSON 同一形状分派；不支持的语法失败关闭。
  - **远程三项**：认证头（Bearer/Cookie，凭据只发同源跳）、自定义信任根、HTTP 代理入口；三者共用一份超时/上限/重定向/错误分类实现。
  - **响应体驻留内存**：`scripts/measure_memory.py`，每配置一个新进程 + OS 峰值，拿到分档数字。
  - **产物与测试数**：`scripts/measure_sizes.py`；四后端 116 / 85 / 105 / 77；wasm 最大产物 2,271,448 B、wasm-gc 490 KiB 级。「wasm/wasm-gc 产物约 14 MB」的说法按实测更正：14 MB 指 GitHub REST 规范语料大小。

## 第九轮（2026-12-12，验收补强）

- **ROADMAP 与代码对齐**：删除各轮遗留的待办叙述，改为 §当前状态总表 + §旧条目的去向，一条一条给证据。
- **参数/字段级能力（`--spec-depth schema`）**：`audit/api_spec.mbt` 新增 `SpecDepth::{Operations, Schema}`，Schema 下每个操作额外产出参数（`<op>.param.<name>`）、请求体顶层字段（`<op>.body.<field>`）、响应（`<op>.response.<status>`）与其顶层字段（`<op>.response.<status>.<field>`）能力项；ID 不含类型，类型只进标题——类型变化不是能力消失，也不做类型等价判断。`examples/specs/` 提供跨文件 `$ref` 夹具：v0.4 对 v0.5 在 Schema 深度报 `14/16`，点名 `get-backups.param.state` 与 `get-backups-param-backup-id.response.200.bytes`；同两版在 Operations 深度为 `3/3` 干净。
- **多文件规范目录（`--ref-dir DIR`）**：CLI 启动时把目录下所有 JSON/YAML 文档一次性读入（上限 4096 个），`$ref` 加载器变成查表；指向目录外的引用仍失败关闭（`ref-missing`）。`examples/specs/schemas/common.json` 被 `fleet-api.json` 的 `$ref` 引用，作为该入口的常驻夹具。
- **可复用的 14 MB 探针（`examples/spec-probe`）**：读规范 → 统计操作数、`$ref` 总数与解析成功数 → 打印一行 JSON（文件、字节、topics、refs、refsResolved、refFailures、ms）。本机 2026-12-12 实测（文件下载到 `_build/spec-corpus/`，不入库；固定 commit `b92256ce46b5b43d8b43e016c9a8158167a23b0a`）：

| 归档 | 磁盘字节 | topics | refs | refsResolved | refFailures | native ms（2–3 次） | wasm ms（2–3 次） |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `api.github.com.2022-11-28.json` | 14,475,939 | 1288 | 10943 | 10943 | 0 | 1800 / 1824 / 1833（另一次 1906） | 1322 / 1383 / 1462（另一次 1635） |
| `api.github.com.2026-03-10.json` | 14,435,915 | 1288 | 10939 | 10939 | 0 | 1815 / 1913 | 1278 / 1389 |

- **wasm-gc 复测阻塞（原因已固化）**：core `async/fs` 的打开文件 FFI 只标 `native` 与 `wasm`，`async/stdio` 同样；wasm-gc 目标编译直接报 `Value read_text not found in package fs`。要测需要 core 侧补 wasm-gc 宿主 IO，本仓无法绕过，因此 `examples/spec-probe` 的 `supported_targets` 写成 `native+wasm`（第十轮改为 `native+wasm+wasm-gc` 并加合成模式）。
- **版本与发布**：`moon.mod` / `README` 安装片段 / `CHANGELOG` 升到 `0.5.0`；`moon publish --dry-run` 通过；tag `v0.5.0` 已推送。**由维护者在仓库外完成**：`moon publish` 上传注册表、GitHub Release（含补 v0.3.0 的 Release）——这两步在 2026-12-13 已由维护者执行完成，Release 列表当前为 `v0.3.0`、`v0.3.1`、`v0.3.2`、`v0.4.0`、`v0.5.0`。
- **本轮四后端实测**：见 `README.md` 验证段与 `CONTRIBUTION.md`；数字以最后一次本机运行为准。

## 第十轮（2026-12-13，0.5.0 之后的补强）

- **CI `demo` 作业失败的根因修复**：`dc9019a` 的 `target-matrix` 四后端全绿，但 `demo` 的「Verify native CLI and exit codes」在 Linux runner 上失败。根因是 `audit/ref_resolve.mbt` 的 `join_relative` 用 `dir_segments()` 丢空段，POSIX 绝对路径因此丢了根——`/home/runner/work/.../fleet-api.json` 把 `./schemas/common.json` 拼成 `home/runner/.../common.json`，Linux 上永不命中（Windows 的 `E:/...` 因盘符段非空掩盖了它）。修复：base 以 `/` 或 `\` 开头时结果保留前导 `/`；回归测试「relative refs keep the root of an absolute base」断言 POSIX 绝对路径、Windows 盘符与相对三种 base 的 `$ref` key。同时 `cmd/moon-facet/main.mbt` 的 `forward_slashes` 合并连续斜杠并保留单个 `/`（`examples//specs` → `examples/specs`）。
- **wasm-gc 的 14 MB 阻塞给出可测出口**：`examples/spec-probe` 新增 `--synthetic <chars>`（内存生成同规模文档，不碰宿主 IO），`moon.pkg` 的 `supported_targets` 改为 `native+wasm+wasm-gc`，`async/fs` 与 `debug` 用 `#cfg(native|wasm)` 门控。合成 14,406,342 字符（2555 主题 / 2555 处引用全解析 / 0 失败）在 native / wasm / wasm-gc 上中位 2263 / 1474 / 486 ms（各 5 样本）。真实归档在 wasm-gc 仍读不进，原因固化在 §当前阻塞 与 README。
- **真实规范（非 GitHub）的参数级覆盖数字**：OAI Petstore 固定 commit `e2a7747e4483544babff9210c1ac98e8ff667fae`，`--spec-depth schema` 下 `petstore-expanded` 自比较 26/26、`petstore` 自比较 23/23、expanded → petstore 12/26（缺 14、孤立 11，退出码 1），操作级 2/4。比例与口径只在 `README.md` §支持的规范与其边界 定义一次，逐条缺口见 `docs/规范覆盖缺口.md`；语料只下到 `_build/spec-corpus/petstore/`，不入库。
- **SARIF 接 code scanning**：`.github/workflows/code-scanning.yml`（构建 native CLI → 产 SARIF → `github/codeql-action/upload-sarif@v3`，同时留 artifact；CLI 因缺口退出码 1 是预期，用 `set +e` + `test -s` 处理）与 `scripts/check_sarif_report.py`（校验 `$schema`、`version`、`tool.driver.name`、结果引用的规则已声明、每条结果带 `ruleId`/`level`/`message.text`/`artifactLocation.uri`）。本机 exit 0：1 条结果 `missing:restore-point`，780 字符。本仓 2026-12-13 推送实跑：`capability-sarif` 27 s 成功（run `49110813037`，`upload-sarif` 接受）；同提交的 CI 五个作业全绿、`demo` 27 s（run `49110813018`）。
- **端到端语料扩到七段**：新增 AsyncAPI 2.6 事件清单三版（2026-04 / 05 / 06）。`python scripts/check_e2e_corpus.py` 退出码 0；第 6、7 段是「换规范家族 + 翻译 + 重排频道」4/4 干净与「合并掉一个结算订阅」3/4（点名 `subscribe-orders-settled`）。
- **结构性键容忍**：`audit/api_spec.mbt` 的 `is_structural_key` 跳过 `description`、`summary`、path/channel 级 `parameters`、`servers`、`bindings`、`deprecated`、`$ref`，其他未知键仍失败关闭；测试「path-level structural keys are skipped, unknown keys fail closed」。
- **性能与峰值内存单列表**：`scripts/measure_spec_perf.py` 打印机器信息（Windows 11 `10.0.22631`、Intel64 Family 6 Model 186 Stepping 2、16 逻辑核、RAM 31.7 GiB）、每个用例 5 样本。两版真实归档 native 1334 / 1336 ms（峰值 107.1 / 106.9 MiB）、wasm 972 / 991 ms（15.7 MiB，计的是 `moonrun` 进程）；合成文档 native 2263 ms / 68.6 MiB、wasm-gc 486 ms / 16.3 MiB。
- **本轮四后端实测**：native 122、js 87、wasm 107、wasm-gc 79，全部通过；`moon fmt --check` 与四目标 `check --deny-warn` 全绿（数字与 `README.md` 验证段一致）。

## 第十一轮（2026-12-13，口径统一）

- **「支持规范」的边界**：`README.md` / `README_EN.md` 新增「支持的规范与其边界」，把「支持」拆成可读性与覆盖度两层；三份规范（GitHub REST 的 OpenAPI 3.0.3 归档、OAI Petstore 的 OpenAPI 3.0.0 示例、AsyncAPI 2.6.0 自撰语料）用同一模板给出基准来源、语料规模、分子/分母与未覆盖项去向。协议句从「适配器覆盖 OpenAPI 3.x / AsyncAPI 2.x」改为「支持 OpenAPI 3.1 的子集」，覆盖比例限制在节内定义一次（第十二轮按修订号更正为「OpenAPI 3.0 / 3.1 的可读子集」，见 §第十二轮）。
- **缺口清单**：新增 `docs/规范覆盖缺口.md`，逐条列出 Petstore 的 14 项缺失与 11 项孤立并标注成因（写法不同 15 项、能力本身不同 10 项、适配器不展开 `allOf`）；顺带更正此前误记的「孤立 12 项」。
- **性能语料的替代性质**：README 性能表下写明合成 14,406,342 字符由 `--synthetic` 在内存生成，真实 14 MB 归档在 wasm-gc 因 core 缺宿主文件 IO 暂不可读、属上游运行时能力；两者差别只在 IO 读取路径，数值反映解析性能而非文件读取能力。
- **四后端差异**：README §验证 给出 79（内核）/ 28、8、0（`remote/`）/ 15、0（`cmd`）的逐包分解，合计 native 122、wasm 107、js 87、wasm-gc 79，并写明 `moon test --target X --outline` 的复核方式；「四后端一致」只对纯计算内核成立。
- **SARIF 定位**：三处文档统一写明 SARIF 是诊断结果的输出格式与问题定位工具，不是对任何规范或标准的符合性认定。
- **版本口径**：发布状态区分「已发布 `0.5.0`（`dc9019a`）」与「`main` 上未发布提交（`git log --oneline v0.5.0..main`）」；不写死提交个数，避免文档自己一提交就过期；未改版本号、未打新 tag、未发布。

## 第十二轮（2026-12-14，范围封闭）

- **范围声明落地**：新增 `docs/COMPLIANCE.md` 作为全仓唯一的范围定义处，四节：1.1 规范基线（固定到修订号 + 官方地址 + 本机抓取日期）、1.2 六个能力面的一句话边界（解析 / 改写 / 删除 / 备份与恢复 / CLI / SARIF）、1.3 缺口三分表（25 项逐条）、1.4 终态定性句；另设 1.5 列范围级待补项，避免与 1.3 的 25 项混算。
- **基线按修订号固定**：OpenAPI 3.0.3（GitHub REST 两份归档，文件内 `"openapi": "3.0.3"`）、OpenAPI 3.0.0（Petstore 两份）、OpenAPI 3.1.0（`examples/corpus/api-v0.4/0.5.yaml`）、AsyncAPI 2.6.0（`events-2026-0*.yaml`）；四个官方地址本机 2026-12-14 抓取均 HTTP 200（字节数记在文件里）。同时更正此前把 GitHub REST 归档写成「OpenAPI 3.1」的表述。
- **缺口三分**：25 项（14 缺失 + 11 孤立）逐项归类为 永久不做 25 = 身份模型 15 + 语料差异 10；待补（实现缺口）0；待补（证据缺口）0。理由逐条写在表里，不用「其他」「待定」。
- **证据层级写明**：README 与 `docs/规范覆盖缺口.md` 都写明 GitHub REST（14 MB）只有操作级双向 1288/1288、**未做 schema 深度覆盖**；schema 深度只在 Petstore（26 项里 12 项）测得（第十三轮已补跑 14 MB 的 schema 深度，见 §第十三轮）。
- **Petstore 可复现链补齐**：`docs/规范覆盖缺口.md` 增加两个 raw 地址（固定 commit `e2a7747`）、目标路径 `_build/spec-corpus/petstore/`、字节数校对（7,359 / 4,140）与运行命令；本机 2026-12-14 实测两个 URL 均 200 且字节数与本地一致。
- **版本口径**：状态表与「旧条目的去向」两处从 `0.5.0` 更新到 `0.5.1`（注册表 Latest、tag 与 `main` 同一提交 `fd896b9`）；未改版本号、未打新 tag、未发布。

## 第十三轮（2026-12-14，实测扩面）

- **14 MB 归档的 schema 深度（A1）**：`moon-facet inventory _build/spec-corpus/api.github.com.2022-11-28.json _build/spec-corpus/api.github.com.2026-03-10.json --spec-depth schema` → `25825/25894 topics covered`、缺 69、孤立 25、退出码 1；单样本 **1,458.44 s**、峰值 **156.8 MiB**（Windows `GetProcessMemoryInfo`，独立进程）。69 + 25 项全部是 2022→2026 的真实 schema 变更（缺失：62 个响应字段 + 2 个响应 + 5 个请求体字段；孤立：18 个 `451` 字段 + 7 个 `202`/`451` 响应），无解析失败。COMPLIANCE §1.5 该行从「待补（证据缺口）」改为「已实测」。
- **第三方 AsyncAPI 2.6（A2）**：`asyncapi/spec` v2.6.0（`1824379`）的 `examples/slack-rtm.yml`（21,769 B）读出 2 个操作、退出码 0；`examples/streetlights-kafka.yml`（5,649 B）因频道名段内 `{streetlightId}` 报 `unbalanced brace`、退出码 2（`normalize_topic_id` 只按 `/` 切段）。
- **第三方 OpenAPI 3.1（A2）**：Discord `specs/openapi.json`（`a69cfd5c`，1,208,634 B）停在 `/applications/@me`；OpenAI `openapi.json`（`f74d8bb`，5,467,113 B）停在 `/responses?beta=true`；两者退出码 2，路径段字符集只允许 `[A-Za-z0-9._-]`。因此**没有取得 3.1 的覆盖数**，记为证据缺口 + 实现缺口。
- **wasm-gc 复核（A3，不改实现）**：`examples/spec-probe` 真实归档 native 1,673 ms、wasm 1,300 ms（1288 操作、10943 引用全解析、退出码 0）；wasm-gc 退出码 2（`read-error: file mode needs host file IO`）。
- **口径同步**：COMPLIANCE §1.1 基线表补第三方语料、§1.2 补规模（1,288 操作 → 25,894 项）、§1.5 重写为 8 行；README / README_EN / `docs/规范覆盖缺口.md` / CONTRIBUTION 同步；四后端测试数与代码均未变（122 / 87 / 107 / 79）。

## 第十四轮（2026-12-14，0.6.0：收掉 1.5 的待补项）

- **路径段字符集（实现）**：`normalize_segment` 把不在 `[a-z0-9._-]` 的字符按 UTF-8 百分号编码（`%hh`，小写；`%` → `%25`），`is_id_char` 接受 `%`；映射可逆，不改变此前已被接受的 ID。Discord `specs/openapi.json`（`a69cfd5c`，1,208,634 B）250/250 操作、schema 深度自比较 3,060/3,060（13.97 s、峰值 21.9 MiB）；OpenAI `openapi.json`（`f74d8bb`，5,467,113 B）425/425 操作、schema 深度自比较 8,059/8,059（110.53 s、63.1 MiB）；退出码均 0。
- **AsyncAPI 段内参数（实现）**：频道名里的 `{streetlightId}` 改走同一套编码（`%7bstreetlightid%7d`），`asyncapi/spec` v2.6.0 的 `examples/streetlights-kafka.yml`（5,655 B）读出 4 个操作、退出码 0；`examples/slack-rtm.yml` 仍 2 个操作。
- **wasm-gc（上游限制）**：`--synthetic 14400000 schema` 在 native / wasm / wasm-gc 三后端计数一致（14,406,342 字节、7,665 项、2,555 引用全解析、0 失败）；文件模式 wasm-gc 退出码 2（core 无 wasm-gc 宿主文件 IO），wasm 正常（1,288 操作、2,337 ms）。宿主注入方案已评估不可复现，本轮不做。
- **证据目录**：`docs/evidence/2026-12-14-path-segment-charset/`、`docs/evidence/2026-12-14-asyncapi-inline-params/`、`docs/evidence/2026-12-14-schema-depth-third-party/`、`docs/evidence/2026-12-14-wasm-gc-synthetic/`，每个都带命令、退出码与原始日志。
- **§1.5 收缩**：8 行 → 5 行（待补 0；已实测关闭 2；永久边界 3，其中 wasm-gc 为上游限制）。§1.3 的 25 项归类未动。
- **测试与发布**：四后端 124 / 89 / 109 / 81（各 +2）；`moon fmt --check`、四目标 `check --deny-warn`、四目标 `test`、`check_release.py`、`check_sarif_report.py` 全绿；升 0.6.0（解析行为变更，次版本）并推 tag `v0.6.0`、发 Mooncakes；随后 `0.6.1` 把 README 的四后端测试表与 CONTRIBUTION 计数行补正到 124 / 89 / 109 / 81（实现与 0.6.0 相同），tag `v0.6.1` 与 `main` 同点。GitHub Release 已补建 `v0.6.0`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.0）与 `v0.6.1`（https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.6.1）。
