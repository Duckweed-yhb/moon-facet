# 12 月验收对照（moon-facet 0.9.0）

> 规则来源：`osc2026-guide/references/MoonBit 黑客松大赛章程.md` §八「验收九条（章程 5.1 阶段三）」；补充口径（11 月验收通知）：`moonc` 版本不低于 `1.0.0-rc1`。
> 取证时点：2026-12-31；当前版本 `0.9.0`（`moon.mod`；tag `v0.9.0` 解引用确认，Mooncakes Latest `0.9.0`）；上一发布版本 `0.8.13`（commit `b8a7237`；`0.8.8` 为 `0.8.7` 的重新发布修正，见第八条）。
> 申报书：`2026-12/参赛材料/moon-facet-项目申报书.md` 初审已过，按用户口径不更新申报书；本文只记录仓库侧验收九条与材料自查，不修改 `2026-12/参赛材料/`。

## 一、验收九条（章程 §八，原文照抄一行一条）

1. 以 MoonBit 为主要实现语言。
2. GitHub 仓库公开可访问，提交记录清晰。
3. 源代码结构清晰，能完成声明的核心功能。
4. 提供 README，说明目标、安装、使用与示例，且可复现。
5. 使用持续集成，覆盖检查、构建、测试。
6. 至少一个可运行示例或最小使用样例。
7. 完整测试覆盖核心功能路径。
8. 发布到 mooncakes.io。
9. 采用 OSI 认可的开源许可证；参考或移植须符合原项目许可证。

### 1. 以 MoonBit 为主要实现语言。

- **现状**：实现代码全部为 MoonBit；`moon.mod` 模块 `Duckweed/moon-facet` 版本 `0.9.0`，源码约 1.07 万行（含测试）。工具链为 `moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448`，满足 `moonc ≥ 1.0.0-rc1`。
- **证据**：`moon.mod`；`audit/`、`model/`、`parse/`、`metric/`、`render/`、`remote/`、`cases/`、`cmd/moon-facet/`、`examples/`；`moon test --target native|wasm|wasm-gc|js` 本机实测 170 / 149 / 121 / 129 全通过；发布提交为 tag `v0.9.0` 解引用所指提交（`git rev-parse v0.9.0^{}`；上一版 v0.8.13 为 `b8a7237`）。
- **缺口**：无。远程传输复用工具链自带 `moonbitlang/core/async/http`、`@tls`、`@socket`（Apache-2.0，随工具链分发），不是外部实现移植；来源与许可证见 `PROVENANCE.md`。

### 2. GitHub 仓库公开可访问，提交记录清晰。

- **现状**：公开仓库 `https://github.com/Duckweed-yhb/moon-facet`，默认分支 `main`，单一作者连续提交；当前 `HEAD` 为 annotated tag `v0.9.0` 所指的发布提交（共 97 个提交，`main` 与 `origin/main` 同点），上一发布提交为 annotated tag `v0.8.13` 所指 `b8a7237`。
- **证据**：`git log --oneline`（首条 `docs(release): 0.9.0...`，其后 `docs(0.8.13): 标注参赛资料历史快照并同步版本锚点`、`docs(release): 0.8.12...`、`chore(release): 0.8.11...`、`chore(release): 0.8.10...`、`chore(release): 0.8.9...`、`chore(release): 0.8.8...`、`chore(release): 0.8.7...`、`chore(release): 0.8.6...`、`chore(release): 0.8.5...`、`chore(release): 0.8.4...`、`chore(release): 0.8.3...`、`chore(release): 0.8.2...`、`chore(release): 0.6.4...`、`ca67302 chore(release): 0.6.3...`、`ae49e2e 0.6.1`、`1b26147 0.6.0` 等）；`git rev-list --count HEAD`（97）；GitHub 仓库 URL；上一发布版本 0.8.13 的 CI #64（run `52909010570`，head `b8a7237`）六个作业全 success（含 `windows-cli`、`target-matrix (native/js/wasm/wasm-gc)`、`demo`）、Code Scanning #34（run `52909010663`）成功；0.9.0 发布提交的 CI / Code Scanning 运行于发版后于 GitHub Actions 页核对并汇报（历史：CI #46（run `49509089425`，head `ca67302`）为 0.6.3/0.7.0 时代运行）；GitHub Release `v0.9.0`。
- **缺口**：无。Gitlink 同步属已结束的 OSC2026 主赛要求，12 月月赛按现行规则只需公开 GitHub 仓库。

### 3. 源代码结构清晰，能完成声明的核心功能。

- **现状**：按职责分包：`parse/`（Markdown/reStructuredText/AsciiDoc 标题解析）、`model/`（节点池与图）、`metric/`（度量）、`audit/`（稳定 ID、比较、基线、基线锁文件、趋势、适配器、`$ref`）、`remote/`（远程 `$ref` 预取与安全策略）、`render/`（文本/JSON/SARIF）、`cmd/moon-facet/`（CLI 八子命令）、`cases/` 与 `examples/`（合成夹具与可运行示例）。声明的核心功能是跨来源能力清单比较、覆盖聚合、基线/生命周期/趋势与确定性报告，已由 CLI 与端到端语料验证。
- **证据**：`README.md` §包结构；`docs/COMPLIANCE.md` §1.2 七个能力面；`cmd/moon-facet/main.mbt`；`scripts/check_cli.py`；`scripts/check_e2e_corpus.py`（17 段，含锁文件基线 clean/added/missing/drift 退出码 0/0/1/3 与确定性断言）；`scripts/check_capability_evolution.py`（跨版本 baseline → diff → trend，读外部仓 tag 快照）；0.9.0 发布提交上的四目标 check/test；脚本 `scripts/check_doc_consistency.py`（文档版本一致性只读检查）、`scripts/check_external_case.py`（外部公开文档固定 commit 回放）；外部公开文档案例见 `docs/EXTERNAL_CASES.md` 与 `docs/evidence/2026-12-31-external-case/`；真实仓库案例见 `docs/CASE_STUDY_THREE_REPOS.md`（2026-12-30 三仓快照，0.8.11 时点的历史快照；0.9.0 未刷新）；案例文档复跑记录见 `_build/cross-repo-1230/` 与 `_build/cross-repo-repro/`（本地生成）；跨仓真实外部基线见 `docs/evidence/2026-12-16-cross-repo/README.md`，跨版本演进证据见 `docs/evidence/2026-12-16-capability-evolution/README.md`、RST 外部语料回放 `docs/evidence/2026-12-16-rst-external/README.md`。
- **缺口**：无。未实现范围按声明关闭在 `docs/COMPLIANCE.md` §1.1 / §1.3 / §1.5（不扩规范范围）。

### 4. 提供 README，说明目标、安装、使用与示例，且可复现。

- **现状**：`README.md`（中文）与 `README_EN.md`（英文）写明问题、目标、安装 `moon add Duckweed/moon-facet@0.9.0`、CLI 用法、一条命令演示、端到端十七段语料、验证方式、发布状态与边界；本机可复现快速演示（退出码 1，`3/4 topics covered`、`missing topic rollback`）。
- **证据**：`README.md`、`README_EN.md`；`examples/manuals/source.md` / `target.md`；`scripts/check_e2e_corpus.py`；`scripts/check_cli.py`；`demo` 与 `windows-cli` 两个 job 在上一发布版本 0.8.13 的 CI #64（run `52909010570`，head `b8a7237`）中均 success，六个作业全绿；Code Scanning #34（run `52909010663`）成功；0.9.0 自身 CI / Code Scanning 于发版后于 GitHub Actions 页核对并汇报；历史：0.6.3/0.7.0 发布提交上的 `demo` 与 `windows-cli` 在 CI #46（run `49509089425`）当时亦 success；0.8.0 的 `windows-cli` 因 Windows 旧代码页无法编码 RST 语料中文标题而红（首条错误 `UnicodeEncodeError: 'charmap' codec can't encode characters in position 129-132`），修复（两个脚本顶部把 stdout/stderr 固定为 UTF-8）已随 0.8.1 发布提交进入 CI。
- **缺口**：无。README 中安装片段与 `moon.mod` / `CHANGELOG.md` 的 0.9.0 版本锚点由 `scripts/check_release.py` 与本机核对保持一致。

### 5. 使用持续集成，覆盖检查、构建、测试。

- **现状**：`.github/workflows/ci.yml` 共三个作业：
  - `target-matrix`（ubuntu-latest，矩阵四目标）：每个目标分别执行 `moon fmt --check`、`moon check --target <target> --deny-warn`、`moon build --target <target>`、`moon test --target <target>`；实际 job 名 `target-matrix (native)`、`target-matrix (js)`、`target-matrix (wasm)`、`target-matrix (wasm-gc)`。
  - `demo`（ubuntu-latest）：`moon run examples/demo --target native`、`python scripts/check_cli.py`、`python scripts/check_bilingual_corpus_test.py`、`python scripts/check_doc_consistency.py`、轻量步骤 `Verify tag and registry Latest`（校验 `v<version>` 的 `^{}` 解引用指向 `HEAD` 且 `moon view` 的 `Latest` 等于 `moon.mod` 版本）、`python scripts/check_e2e_corpus.py`。
  - `windows-cli`（windows-2022，13 步）：`moon fmt --check`、四目标 `moon check --target <target> --deny-warn`、`moon test --target native`、`python scripts/check_cli.py`、`python scripts/check_e2e_corpus.py`（与 ubuntu 同源的 inventory 退出码 0/1 断言）。
  - 另：`.github/workflows/code-scanning.yml` 的 `capability-sarif` 作业（SARIF 上传 code scanning）；GitHub Release 三点自检因需 token，按设计只在本机跑（见 `docs/evidence/2026-12-15-release-selfcheck/README.md`），CI 只跑上述 tag + registry 轻量步骤，不用 `|| true` 跳过。
- **证据**：CI #64（run `52909010570`，head `b8a7237`，上一发布版本 0.8.13 的发布提交）全部 6 个 job success：`windows-cli`（13 步）、`target-matrix (native)`、`target-matrix (js)`、`target-matrix (wasm)`、`target-matrix (wasm-gc)`、`demo`（11 步）；`demo` 含步骤 `Verify documentation version consistency` 与轻量步骤 `Verify tag and registry Latest`；Code Scanning #34（run `52909010663`）`capability-sarif` success；0.9.0 发布提交的 CI 与 Code Scanning 运行在发版后于 GitHub Actions 页核对并汇报；`.github/workflows/ci.yml`；`docs/evidence/2026-12-15-release-selfcheck/`；`docs/evidence/2026-12-16-acceptance-rerun/`（含 0.6.4 发布提交的四条门禁实跑记录 `03-gates-0.6.4.log`）。历史（0.6.3/0.7.0 时代）：CI #46（run `49509089425`，head `ca67302`）当时 6 个 job 亦 success、code scanning #16（run `49509089426`）`capability-sarif` success；0.6.4 发布提交（仅文档改动）的 `CI` run 与 0.7.0 发布提交（新增离线脚本与文档，`.mbt` 未改）的 run 同见 Actions 页。
- **缺口**：无（上一发布版本 0.8.13 的 CI #64 六个作业全绿，`demo` 的 `Verify tag and registry Latest` 校验 `v0.8.13` 指向 `HEAD` 且注册表 Latest 为 `0.8.13`；`demo` 同时运行新增的 `python scripts/check_doc_consistency.py`；0.9.0 自身 CI / Code Scanning 于发版后核对并汇报；Release 三点自检按设计只在本机带 token 运行）。

### 6. 至少一个可运行示例或最小使用样例。

- **现状**：`examples/` 下实际目录：`demo/`、`specs/`、`corpus/`、`manuals/`、`mem-probe/`、`spec-probe/`、`remote-probe/`；另有 `examples/help-snapshot.txt`。至少以下示例无需网络即可运行：`moon run examples/demo --target native`、`moon run cmd/moon-facet --target native -- markdown examples/manuals/source.md examples/manuals/target.md`、`python scripts/check_e2e_corpus.py`。
- **证据**：`examples/` 目录列表；`examples/demo/main.mbt`；`examples/manuals/`；`examples/corpus/`（含 `lock/` 基线锁文件语料）；README 快速演示与端到端案例；上一发布版本 0.8.13 的 CI #64 `demo` job 成功运行前两条命令，run `52909010570`（head `b8a7237`）；0.9.0 自身 CI 于发版后于 Actions 页核对并汇报（历史：CI #46 为 0.6.3/0.7.0 时代运行）。
- **缺口**：无。`examples/remote-probe` 依赖公网/本地受控证书端点，按设计不在 CI 运行，边界已在 README 写清。

### 7. 完整测试覆盖核心功能路径。

- **现状**：测试覆盖核心功能路径（四后端本机实跑全通过；0.8.0 新增 RST 标题子集 13 条，0.8.1 无 `.mbt` 改动，0.8.2 新增 RST 层级 5 条，0.8.3 新增 RST 过渡块 2 条，0.8.4 新增 RST 字段列表 5 条，0.8.5 新增 RST 版本指令 5 条与可选版本字段/输出 2 条，0.8.6 新增 AsciiDoc 5 条与归一化 1 条，0.8.7 新增基线锁文件白盒 4 条与 CLI 2 条，0.8.8 重新发布无新增测试，0.8.9 无功能变更无新增测试，0.8.10 仅文档无新增测试，0.8.11 仅文档无新增测试，0.8.13 仅文档无新增测试，0.9.0 仅文档/证据无新增测试）：native 170 / wasm 149 / wasm-gc 121 / js 129（四后端本机实跑全通过）；内核 121 项四后端同名同序，`remote/` 为 native/wasm 28、js 8、wasm-gc 0，`cmd/moon-facet` 21 项仅 native（目标条件编译差异已写明）。核心路径覆盖稳定 ID、Markdown/TSV/JSON/YAML/OpenAPI/AsyncAPI/CLI help 适配器、文本基线与过期拒绝、锁文件基线 missing/added/baseline-drift 与确定性、diff/trend、SARIF、`$ref` 指针与数组下标、远程策略（公网字面地址、地址固定、重定向、代理、信任根）以及 CLI 退出码 0/1/2/3。
- **证据**：`moon test --target native|wasm|wasm-gc|js` 本机实测 170 / 149 / 121 / 129 全通过；`scripts/check_sarif_report.py` 与 `capability-gaps.sarif` 已入库并由 CI `git diff --exit-code` 校验；`README.md` §验证逐包表；`scripts/check_cli.py`；`scripts/check_e2e_corpus.py`；上一发布版本 0.8.13 的 CI #64 中 `target-matrix (native|js|wasm|wasm-gc)` 与 `windows-cli` 均 success（run `52909010570`，head `b8a7237`），Code Scanning #34（run `52909010663`）亦 success；0.9.0 自身 CI / Code Scanning 于发版后核对并汇报；新增只读文档一致性检查 `scripts/check_doc_consistency.py` 接入 CI `demo`；外部案例复跑脚本 `scripts/check_external_case.py` 不进 CI。
- **缺口**：无。已知平台边界（js/wasm-gc 不能读大文件、wasm-gc 无远程 HTTP/`cmd` 测试）不是漏跑，已在 `README.md` 与 `docs/COMPLIANCE.md` 固化。

### 8. 发布到 mooncakes.io。

- **现状**：`Duckweed/moon-facet` 已发布 28 个版本，Latest 为 `0.9.0`；`v0.9.0` 为 annotated tag，指向本次发布提交；GitHub Release `v0.9.0` 已建，body 取自 `CHANGELOG.md` 的 `[0.9.0]` 段。
- **证据**：`moon view Duckweed/moon-facet` 的实际 `Latest` 行：

  ```text
  Latest: 0.9.0
  ```

  `CHANGELOG.md` `[0.9.0]`（仅文档/证据：新增外部公开文档案例与文档版本一致性检查脚本并接入 CI，同步版本锚点为 0.9.0，无功能变更）、`[0.8.13]`（仅文档：按 0.8.13 同步版本锚点，无功能变更）、`[0.8.1]`（Windows 旧代码页编码修复，`.mbt` 未改）、`[0.8.2]`（RST 标题层级 `~`/`^`/`"` 扩展、季度证据索引、日期纠正）与 `[0.8.3]`（RST 过渡块 transition 与边界规则、过渡块语料与 e2e 第 13 段）、`[0.8.4]`（RST 字段列表 field list 解析与边界规则、字段列表语料与 e2e 第 14 段）、`[0.8.5]`（RST 版本指令 versionadded/versionchanged/deprecated 解析、可选 since/changed/deprecated 输出字段、版本指令语料与 e2e 第 15 段）、`[0.8.6]`（AsciiDoc 标题与属性行子集、`.adoc`/`--format adoc`、AsciiDoc 语料与 e2e 第 16 段）、`[0.8.7]`（基线锁文件 `facet.lock.json`、`lock` 子命令、`--baseline facet.lock.json` 的 missing/added/baseline-drift 与退出码 3、锁文件语料与 e2e 第 17 段）、`[0.8.8]`（仅重新发布：把 `audit/lock.mbt` 的 CR 跳过分支、`.gitattributes` 与 4 条锁文件测试纳入包体，无功能变更）、`[0.8.9]`（真实仓库案例 `docs/CASE_STUDY_THREE_REPOS.md` 与如何复跑、`capability-gaps.sarif` 入库与 CI 漂移断言、声明 vs 实现 future work，无功能变更）、`[0.8.10]`（仅文档：案例补 opcua topic ID 来源与 `CONFORMANCE.md` 行对照、`CONTRIBUTING.md` SARIF 漂移维护约定，无功能变更）、`[0.8.11]`（仅文档/案例：三仓最新 tag 快照刷新与旧快照保留、opcua 原 5 条 Partial 变化记录、文档互链，无功能变更）；`moon.mod` `version = "0.9.0"`；`docs/evidence/2026-12-16-capability-evolution/`（跨版本演进）；`docs/evidence/2026-12-16-acceptance-rerun/`（验收复跑与门禁记录）；`docs/evidence/2026-12-16-cross-repo/`（外部基线）；`docs/evidence/2026-12-31-external-case/`（外部公开文档案例原始日志与 README）；GitHub Release `https://github.com/Duckweed-yhb/moon-facet/releases/tag/v0.9.0`；CI `demo` 作业的 `Verify tag and registry Latest` 步骤自动校验 `v0.9.0` 指向 `HEAD` 且注册表 Latest 为 `0.9.0`，并运行 `python scripts/check_doc_consistency.py`（均不带 `|| true`）。
- **缺口**：无。
- **发布一致性偏差记录（0.8.7 → 0.8.8）**：`0.8.7` 首次 `moon publish` 成功时，包体取自锁文件 CR 归一化提交之前的 `6fdcc86`；随后为修 Windows CI 的 CRLF 问题把发布提交 amend 为 `a7fa61e` 并移动 tag 与 `main`，但同一版本号无法重传，导致注册表 `0.8.7` 的 `audit/lock.mbt` 缺少 `\r` 跳过分支、无 `.gitattributes`、少 4 条锁文件测试。`0.8.8` 不改功能，只把这三处纳入包体，使 `main == tag v0.8.8 == Mooncakes 包 == GitHub Release` 重新闭合。流程教训：**先修完 CI 再 `moon publish`**，不要把 publish 排在可能引发 amend 的修复之前；发布后若必须 amend 提交，一律用新版本号重发。

### 9. 采用 OSI 认可的开源许可证；参考或移植须符合原项目许可证。

- **现状**：仓库根目录 `LICENSE` 为 MIT License，SPDX 标识 `MIT`；`moon.mod` 的 `license = "MIT"` 与之一致。原创实现，无移植；第三方依赖仅为随 MoonBit 工具链分发的 `moonbitlang/core/*`（Apache-2.0），来源、引用范围与许可证逐项记录在 `PROVENANCE.md`；公开评估语料不入库，重新下载时按固定 commit 与许可证执行。
- **证据**：`LICENSE`；`moon.mod`；`PROVENANCE.md`；`docs/COMPLIANCE.md` §1.1 语料来源与许可证列。
- **缺口**：无。

## 二、八项材料自查（章程 §五，初审材料八项硬要求）

1. **项目名称**：有。`2026-12/参赛材料/moon-facet-项目申报书.md` 写明「moon-facet——多来源能力清单治理内核」。
2. **项目简介**：有。申报书「项目简介与通用价值」说明跨来源稳定能力 ID 与 CI 覆盖治理；仓库 `README.md` 首屏同口径。
3. **项目方向与通用性说明**：有。申报书「项目方向：开发者工具——CI 中的多来源能力覆盖治理」及通用价值；README 说明不替代文档质量/OpenAPI 契约差异/SARIF 工具。
4. **至少 3 个完整预期使用场景**：有。申报书「预期使用场景」列 3 条（多语言手册覆盖、多来源归一化 CI 门禁、跨版本能力基线与报告）。
5. **拟实现的核心功能**：有。申报书「核心功能、边界与验证」与 README §已实现能力；边界在 `docs/COMPLIANCE.md` 封闭。
6. **是否为原创、移植或参考已有开源项目**：有。申报书「原创与参考说明」与 `PROVENANCE.md` 声明原创实现，无第三方移植。
7. **如为移植项目，须写明参考项目名称、来源链接和许可证**：不适用。本项目为原创实现而非移植；使用的工具链 core 包（Apache-2.0）仍已在 `PROVENANCE.md` 逐项披露。
8. **GitHub 仓库链接，不少于 10 个有效 commits**：有。`https://github.com/Duckweed-yhb/moon-facet`；截至发布提交 `v0.9.0` 为 97 个连续提交（上一版 `v0.8.13` 即 `b8a7237` 时为 96 个），非空提交/拆分凑数；本条为仓库事实核对，申报书原文按用户口径冻结不更新。

## 三、三组问题 / 三态边界互斥自查（章程 §七与 §八配套口径）

### 三组问题

1. **项目价值与生态定位**：有。申报书「项目简介与通用价值」与 README「解决什么真实问题」给出痛点、生态位与差异；README 明确点名 `MoonDocCheck`/`moondockit`、`moonapi_check`/`oas-auth-diff`、`sarifkit` 的互补边界，并说明为什么文本 diff 与单文档检查回答不了跨来源覆盖问题。
2. **交付范围与工程边界**：有。`docs/COMPLIANCE.md` 是全仓唯一范围定义处：§1.1 固定规范修订号与永久非目标、§1.2 六个能力面一句话边界、§1.3 25 项缺口三分表、§1.4 终态定性句、§1.5 范围级待补与边界项；申报书「明确不做」与 README §当前边界同口径。
3. **实现路径与技术理解**：有。申报书「核心功能、边界与验证」写明选择显式稳定 ID 而非标题相似度的路径与代价、适配器只抽取能力不猜测语义、失败关闭策略；README §稳定主题身份 / §输入适配器与 `docs/COMPLIANCE.md` §1.4 给出完整取舍。申报书按用户口径不更新，仓库文档与实现保持同步。

### 三态边界互斥

- **结论**：有。`docs/COMPLIANCE.md` 用互斥分类约束能力与缺口，不存在同一项同时落入两类：
  - 已支持 / 已实现：§1.2 七个能力面与 README §已实现能力，逐项对应实现路径与测试；
  - 待补（后续工作）：§1.5 当前待补 0 项（原 5 项已在 0.6.0 收掉，并列出已实测关闭项）；
  - 永久非目标 / 永久不做：§1.1 永久非目标表、§1.3 25 项「永久不做」归类、§1.5 三条永久边界（wasm-gc 上游限制、`allOf`/`oneOf` 展开、参数名/状态码归一化）。
- **互斥理由**：§1.4 规定新增规范或能力面必须同时改范围声明、加语料、加测试，否则不算支持；范围内的未覆盖结构只能进 §1.3 永久不做或 §1.5 待补/已声明边界，没有第三种状态；§1.5 计数为「共 5 行：已实测关闭 2、待补 0、永久边界 3」，§1.3 合计 25（永久不做 25、待补实现 0、待补证据 0），各处数字互相对齐。
- **证据**：`docs/COMPLIANCE.md` §1.1 / §1.2 / §1.3 / §1.4 / §1.5；`docs/ROADMAP.md` §当前状态总表；`docs/规范覆盖缺口.md`。

## 四、季度四维证据索引（章程 §4.3；总纲《月度到季度》）

> 仅引用条款编号，不复述原文；取证日期取对应提交的 git 日期（`git log -1 --format=%cs`）。

| 维度（规则依据） | 对应证据文件或 CI run | 取证日期（git 日期） |
| --- | --- | --- |
| 持续贡献（章程 4.2、4.3.1、4.3.4；总纲《月度到季度》） | `CHANGELOG.md`、`docs/ROADMAP.md`、`README.md` §发布状态；连续提交历史 0.3.0→0.9.0；tag `v0.9.0`（与 `main` 同点；上一版 `v0.8.13` 为 `b8a7237`） | 2026-12-16（`v0.8.1`）；2026-12-17（`v0.8.2`、`v0.8.3`）；2026-12-18（`v0.8.4`、`v0.8.5`、`v0.8.6`、`v0.8.7`、`v0.8.8`）；2026-12-19（`v0.8.9`、`v0.8.10`）；2026-12-30（`v0.8.11`）；2026-12-31（`v0.8.13`、`v0.9.0`） |
| 真实用户价值 / 生态增量（章程 4.3.3；总纲《月度到季度》） | `PROVENANCE.md`；`docs/evidence/2026-12-16-cross-repo/README.md`；`docs/evidence/2026-12-16-capability-evolution/README.md`；`docs/evidence/2026-12-16-rst-external/README.md`；`examples/corpus/rst/`；`examples/corpus/lock/`（基线锁文件语料）；`docs/CASE_STUDY_THREE_REPOS.md`（三仓真实仓库案例）；`docs/EXTERNAL_CASES.md` 与 `docs/evidence/2026-12-31-external-case/`（外部公开文档固定 commit 案例）；`capability-gaps.sarif`（仓库自用 SARIF 样例）；`CONTRIBUTING.md`（维护约定） | 2026-12-16（evidence 目录）；2026-12-17（`handbook-v0.8-levels.rst`、`handbook-v0.8.3-transitions.rst`）；2026-12-18（`handbook-v0.8.4-fields.rst`、`handbook-v0.8.5-versions.rst`、`examples/corpus/adoc/handbook-v0.8.6.adoc`、`examples/corpus/lock/facet.lock.json`）；2026-12-19（`docs/CASE_STUDY_THREE_REPOS.md`、`capability-gaps.sarif`、`CONTRIBUTING.md`）；2026-12-30（三仓最新 tag 快照刷新与旧快照保留）；2026-12-31（外部公开文档案例与文档一致性脚本） |
| 工程证据 / 工程深度与实现强度（章程 4.3.1、4.3.4；章程 5.1 阶段三） | `README.md` §验证；`docs/COMPLIANCE.md` §1.1–§1.2；`parse/rst.mbt`、`parse/parse_test.mbt`、`audit/audit.mbt`、`audit/lock.mbt`；`scripts/check_cli.py`、`scripts/check_e2e_corpus.py`（17 段）、`scripts/check_sarif_report.py` 与 `capability-gaps.sarif`、`scripts/check_doc_consistency.py`、`scripts/check_external_case.py`；`CONTRIBUTING.md`；上一发布版本 0.8.13 的 CI #64（run `52909010570`，head `b8a7237`）的 `windows-cli` / `target-matrix` / `demo` 实跑记录与 Code Scanning #34（run `52909010663`）成功；0.9.0 自身 CI / Code Scanning 于发版后核对并汇报（历史：CI #46（run `49509089425`，head `ca67302`）为 0.6.3/0.7.0 时代运行） | 2026-12-15（CI #46 head `ca67302`，历史）；2026-12-18（0.8.6/0.8.7 本地证据）；2026-12-19（0.8.9/0.8.10 本地证据）；2026-12-30（0.8.11 本地证据与 CI #62 / Code Scanning #32）；2026-12-31（0.8.12/0.8.13 本地证据与 CI #64 / Code Scanning #34；0.9.0 本地证据） |
| 其他按条款：技术贡献与攻关（章程 4.3.2） | `docs/COMPLIANCE.md` §1.1/§1.2 的范围与边界声明；`parse/rst.mbt` 的层级映射、顶格、过渡块、字段列表与版本指令解析；`parse/adoc.mbt` 的 AsciiDoc 标题与属性行子集；`audit/audit.mbt` 共享标注归一化与可选版本字段；`audit/lock.mbt` 基线锁文件（确定性 JSON、FNV-1a 版本化内容指纹、三类锁基线结果）；`docs/CASE_STUDY_THREE_REPOS.md`（三仓真实仓库案例、复跑步骤与 opcua topic ID 来源对照）；`docs/EXTERNAL_CASES.md`（外部公开文档固定 commit 回放）；`scripts/check_doc_consistency.py`（文档版本一致性检查）；`CONTRIBUTING.md`（SARIF 漂移维护约定）；`scripts/check_capability_evolution.py`（跨版本 baseline → diff → trend） | 2026-12-16（0.8.0/0.7.0 证据）；2026-12-18（0.8.6/0.8.7 发布提交）；2026-12-19（0.8.9 发布提交） |
