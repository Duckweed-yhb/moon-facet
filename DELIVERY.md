# 交付说明（moon-facet 0.9.0）

> 本文件是 0.9.0 文档/证据轮的交付入口摘要；完整细节以 `README.md`、`docs/ACCEPTANCE.md`、`docs/COMPLIANCE.md`、`CHANGELOG.md` 与 `PROVENANCE.md` 为准。申报书与 `参赛资料/` 既有早期材料正文继续冻结不更新（说明见 `参赛资料/README.md`）。

## 当前版本与验证

- **版本**：`0.9.0`（`moon.mod`；tag `v0.9.0`；Mooncakes Latest `0.9.0`）。
- **四后端测试**：native 170 / wasm 149 / wasm-gc 121 / js 129（全部通过，与 0.8.13 相同；本轮未改 `.mbt`）。
- **既有检查**：`moon fmt --check`、`moon check --target all --deny-warn`、`python scripts/check_sarif_report.py`、`check_cli.py`、`check_e2e_corpus.py`（17 段）、`check_bilingual_corpus_test.py`、`check_capability_evolution.py`、`check_release.py` 按本机实测全通过；`capability-gaps.sarif` 不变。
- **发布状态**：发布提交、tag `v0.9.0`、Mooncakes 0.9.0 与 GitHub Release `v0.9.0` 见 `README.md` §发布状态与 `docs/ACCEPTANCE.md`；CI 运行结果以 GitHub Actions 页与本轮汇报为准。

## 本轮新增（仅文档/证据/检查脚本）

1. **外部公开文档案例（生态增量证据）**：
   - 脚本 `scripts/check_external_case.py`；文档 `docs/EXTERNAL_CASES.md`；原始日志与说明 `docs/evidence/2026-12-31-external-case/`。
   - `rust-lang/mdBook` `v0.5.4`（commit `2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d`，MPL-2.0）：`required=31 covered=31 missing=0 duplicate=0 orphan=3`，exit 1。
   - `rust-lang/book` `trpl-v0.3.0`（commit `4717cec4ba387b4925cff394d71e3d95fb36476b`，MIT OR Apache-2.0）：`required=111 covered=111 missing=0 duplicate=0 orphan=0`，exit 0。
   - 固定 commit 归档只下载到系统临时目录，上游语料不入库；上游 Markdown 无 `{#topic-id}`，临时派生副本仅为每文件首个 ATX 标题加路径派生标注；这是外部公开文档回放，不是外部项目采用证据，限制见 `docs/EXTERNAL_CASES.md`。
2. **文档版本一致性检查**：`scripts/check_doc_consistency.py` 只读校验 `moon.mod`、`CHANGELOG.md` 最新版本段、`README.md`/`README_EN.md` 安装锚点、`docs/ACCEPTANCE.md` 首部与 `docs/COMPLIANCE.md` 核实时点版本一致；已接入 `.github/workflows/ci.yml` 的 `demo` 作业 step `Verify documentation version consistency`（无 `|| true`）。
3. **证据与说明同步**：`README.md` / `README_EN.md` 外部案例链接与版本口径、`CONTRIBUTION.md`、`docs/ROADMAP.md`、`docs/ACCEPTANCE.md`、`docs/COMPLIANCE.md`、`PROVENANCE.md`、`CHANGELOG.md` `[0.9.0]` 与 `moon.mod` 0.9.0。

## 未改动边界

比较内核、规则语义、CLI 行为、`.mbt` 源码、测试断言、`capability-gaps.sarif` 与既有 17 段 e2e/锁文件判定均未改；申报书与 `参赛资料/` 既有文件正文未改；外部仓库工作区未改。
