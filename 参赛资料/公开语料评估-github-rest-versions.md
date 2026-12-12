# 公开语料评估：GitHub REST Description 跨版本归档规范

## 结论

用内置 OpenAPI 3.x 适配器跑了同一 API 的两份按日期归档规范（2022 与 2026），并接入既有 `trend` 流程形成两版本并排趋势。在适配器可见的操作面上（`paths` + 动词操作），两份归档的操作集合、路径与 summary 完全一致，覆盖率 1288/1288，双向比较与趋势均为干净、退出码 0；唯一可测到的内部差异是 `components.schemas` 数量 1017 → 1016，该差异位于响应与参数内部结构，不在当前适配器建模范围内。本轮新增本地 `$ref` 解析后，两份规范全树清点的内部引用（10943 / 10939 处）全部解析成功，无循环、无缺失、无非法引用。语料只下载到临时目录，不复制进仓库。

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
- 本地同文档 `#/...` 指针与相对路径跨文件 `$ref` 由内置解析器解引用；单文件适配器对外部文件引用返回失败关闭；远程 HTTP/HTTPS 引用不抓取；不引入第三方规范解析器；不处理 YAML 规范。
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
| 全树字面 `$ref` 数量 | 10943 | 10939 |
| 解析成功（resolved） | 10943 | 10939 |
| `ref-cycle` / `ref-missing` / `ref-invalid` | 0 / 0 / 0 | 0 / 0 / 0 |
| `components.schemas` 数量 | 1017 | 1016 |

适配器实测（native 目标；解析耗时与后端对比见下一节）：

- 自比较（2022 对自身）：required 1288，covered 1288，clean `true`，issues 空，退出码 0。
- 跨版本比较 2022 → 2026：required 1288，covered 1288，clean `true`，issues 空，退出码 0。
- 反向比较 2026 → 2022：required 1288，covered 1288，clean `true`，退出码 0。
- 并排趋势：required 1288；两个发布点均为 1288/1288 covered、clean；全部条目 `present=[true,true]`，退出码 0；文本首行 `trend: 1288 required across 2 releases`。
- 趋势 SARIF 2.1.0：`results` 为空数组，退出码 0。
- 根操作 `GET /`（summary「GitHub API Root」）映射为 `get-root`。

## 2026-12-08 `$ref` 解析实测（含后端对比）

### 环境与口径

- 运行环境：Windows，PowerShell 7.6.4，moon 0.1.20261126 / moonc v1.0.0-rc1 / moonrun 0.1.20261126，node v22.23.2。
- 计时为 `moon run` 墙钟时间，包含 runner 进程启动与增量构建检查；测量程序在进程内完成文件读取、JSON 解析、适配器清单提取与全树 `$ref` 遍历。该测量程序为临时探针，未进入仓库。
- 引用计数口径：遍历源文档一次，每个字面 `$ref` 节点计一次；解引用只跟随指针，不重复钻进被共享的目标子树，同一组件被多处引用不会被重复计数。

### 解析耗时（v2026 归档，14,435,915 字节）

| 后端 / 路径 | 采样次数 | 样本耗时 (ms) | min | median | mean | max |
| --- | --- | --- | --- | --- | --- | --- |
| native 探针（单文件解析 + 全树引用遍历） | 5 | 2447.2 / 2744.2 / 2829.1 / 2972.9 / 3040.4 | 2447.2 | 2829.1 | 2806.8 | 3040.4 |
| native CLI 自比较（两份解析 + 比较 + 报告渲染） | 3 | 4325.5 / 4559.7 / 5730.2 | 4325.5 | 4559.7 | 4871.8 | 5730.2 |
| wasm 探针（单文件解析 + 全树引用遍历） | 3 | 2303.0 / 2352.9 / 2833.4 | 2303.0 | 2352.9 | 2496.4 | 2833.4 |

- 2026-12-08 本轮复测（native CLI `inventory` 对同一 v2026 归档自比较，墙钟含 runner 启动与增量构建检查）：`moon clean` 后冷跑 7.19 s（含增量构建），热态三次 3.62 / 3.80 / 3.77 s。连同同日早先批次（CLI 自比较 4.33 / 4.56 / 5.73 s；评审记录另一批热态 8.04 / 8.10 / 8.64 s、冷跑 9.8 s 含构建），对外口径为：native 墙钟热态约 3.6–8.6 s、冷跑（含增量构建）约 7.2–9.8 s，随机器负载与页缓存状态浮动；冷热态与不同后端不混列。
- **2026-12-12 可复用探针复测**（不同机器，数字不与此前批次混列）：仓库新增 `examples/spec-probe`，一次跑完「读文件 + JSON 解析 + 全树 `$ref` 遍历 + 操作映射」并打印一行 JSON。文件下载到 `_build/spec-corpus/`（不入库）：

| 归档 | 磁盘字节 | topics | refs | refsResolved | refFailures | native ms | wasm ms |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `api.github.com.2022-11-28.json` | 14,475,939 | 1288 | 10943 | 10943 | 0 | 1800 / 1824 / 1833（另一次 1906） | 1322 / 1383 / 1462（另一次 1635） |
| `api.github.com.2026-03-10.json` | 14,435,915 | 1288 | 10939 | 10939 | 0 | 1815 / 1913 | 1278 / 1389 |

  与早先批次相比绝对耗时更低（机器与页缓存不同），但**计数逐项一致**（1288 / 10943 / 10939，失败均为 0），这才是要稳定的口径。

- 探针计数：native 与 wasm 完全一致——operations 1288，`ref_total` 10939，`ref_resolved` 10939，`ref_cycle` 0，`ref_missing` 0，`ref_invalid` 0，退出码 0。
- v2022 归档探针计数：operations 1288，`ref_total` 10943，`ref_resolved` 10943，三类失败均为 0。
- 两份归档的引用全部为内部 `#/components/...` 形式，没有跨文件相对路径引用；跨文件 `./`、`../` 解析分支由仓库单元测试覆盖。
- 失败清单：循环、缺失、非法三类均为空，本批规范没有需要列出的问题路径。

### 非 native 后端说明

- **wasm**：14MB 规范实际跑通（上表与 2026-12-12 复测），解析计数与 native 逐项一致。
- **js**：14MB 未在 js 后端测量，原因是宿主文件 IO 绑定缺失，不是内存限制或耗时不可接受：核心 `moonbitlang/core/async/fs` 的读取 FFI 只条件编译到 native 与 wasm；在 js 目标下编译探针报 `Value read_text not found in package fs`（并伴 `unused_try` 警告），规范文件无法从宿主读进内存。此外 CLI 包 `supported_targets = "native"`，`moon build --target js cmd/moon-facet` 直接被包配置拒绝。js 后端仅在内存测试套件中运行同一纯计算内核。
- **wasm-gc：阻塞（原因已固化）**：`moonbitlang/core/async/fs` 的 `moon.pkg` 把打开文件与读写的 FFI 全部标成 `#cfg(target="native")` / `#cfg(target="wasm")`，`async/stdio` 同样只在 native+wasm 编译。wasm-gc 目标下编译 `examples/spec-probe` 直接报 `Value read_text not found in package fs`，14MB 文件进不了 wasm-gc 线性内存。要解除阻塞需要 core 侧提供 wasm-gc 宿主 IO，本仓无法在包内绕过；探针 `supported_targets` 因此写成 `native+wasm`。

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

- 默认（操作级）适配器只取 `paths`/操作；安全方案、参数约束、响应 schema、请求体结构不进覆盖判断。加上 `--spec-depth schema` 后，参数、请求体顶层字段、响应与响应顶层字段各自成为能力项（`<op>.param.<name>` 等），但**类型/必填/默认值只进标题、不进 ID**，类型变化不算能力消失；schema 内部更深层结构仍不参与。
- 本地同文档与相对路径 `$ref` 已解析；CLI 加 `--ref-dir DIR` 后可一次性加载目录内全部 JSON/YAML 文档，指向目录外的引用仍失败关闭。`components.schemas` 的内部变化需在 Schema 深度下才会显现，且仅限顶层字段。远程 URL 引用不抓取；数组下标按 RFC 6901 处理（非负整数选中元素，越界记 `ref-missing`，非数字段/前导零/`-`/溢出 Int32 记 `ref-invalid`）。
- `x-webhooks` 等扩展字段不纳入主题清单。
- 14MB 级规范在 native 与 wasm 目标实测（计数逐项一致）；wasm-gc 阻塞于 core 缺失宿主文件 IO，原因见 §非 native 后端说明。
- 本批两份归档在操作面上零漂移，趋势报告只能证明解析、映射与跨版本比较流程稳定，不能据此推断厂商 API 在 schema 层面无演进。
- 统计绑定上述固定 commit；上游后续提交可能改动归档内容，复现必须重新记录 commit、文件路径、命令与时间。

## 未执行项

- 跨文件相对路径引用在本批两份规范中没有出现；CLI 单文件入口的 loader 对外部文件返回失败，多文件规范目录的读取入口尚未接入。
- 远程 HTTP/HTTPS `$ref` 不抓取；数组下标已跟随（RFC 6901），远程引用与 YAML 规范仍不处理。
- 跨版本 schema/参数级差异对比（基于已解析的组件结构）仍待后续评估。
