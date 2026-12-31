# 外部公开文档案例证据（2026-12-31）

- **本仓版本**：moon-facet 0.9.0（文档/证据轮；`moon.mod` 版本 0.9.0）
- **外部仓库（与作者无关，公开开源）**：
  - `rust-lang/mdBook`，tag `v0.5.4`，commit `2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d`，MPL-2.0；
  - `rust-lang/book`，tag `trpl-v0.3.0`，commit `4717cec4ba387b4925cff394d71e3d95fb36476b`，MIT OR Apache-2.0。
- **取证日期**：2026-12-31（本机 Windows；脚本使用 Python 标准库，语料只下载到系统临时目录，不写入本仓、不修改外部仓库）。
- **脚本**：`scripts/check_external_case.py`（先下载固定 commit 归档并校验许可证，再从 `SUMMARY.md` 生成声明清单、从实际 `.md` 文件生成带派生 `{#id}` 标注的临时副本，最后运行 native CLI 的 `inventory ... --json`）。
- **原始输出**：`01-external-cases.log`（脚本 stdout 原样保存；含临时目录路径、归档 URL/字节/SHA-256、许可证信息、命令行、退出码与全部 finding）。
- **统计摘要**：

| 外部仓库 | commit | 许可证 | required | covered | missing | duplicate | orphan | exit |
|---|---|---|---:|---:|---:|---:|---:|---:|
| `rust-lang/mdBook` (`v0.5.4`) | `2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d` | MPL-2.0 | 31 | 31 | 0 | 0 | 3 | 1 |
| `rust-lang/book` (`trpl-v0.3.0`) | `4717cec4ba387b4925cff394d71e3d95fb36476b` | MIT OR Apache-2.0 | 111 | 111 | 0 | 0 | 0 | 0 |

- **结果说明与限制**：详见 [`docs/EXTERNAL_CASES.md`](../../EXTERNAL_CASES.md)。这是一次外接公开文档的固定 commit 回放，不是外部项目采用本工具的证据；上游文档不含 `{#topic-id}` 标注，脚本只在临时目录的派生副本里为每个文件的第一个 ATX 标题追加由其路径派生的 ID 标注，不修改上游文件、不把语料入库。声明清单来自上游 `SUMMARY.md` 的页面链接，因此统计口径是「SUMMARY 声明页 vs 实际文档文件首个标题」，不是正文语义覆盖率，也不是声明 vs 源码实现判定。
- **复跑**：

```sh
python scripts/check_external_case.py
```

脚本会把两个归档下载到新的系统临时目录并重新打印上述内容；原始日志中显示的 `%TEMP%/moon-facet-external-*` 路径仅代表当次运行。

- **不在 CI**：外部网络下载不进入 CI；本仓 CI `demo` 作业新增的是只读的 `python scripts/check_doc_consistency.py`（校验 `moon.mod`、`CHANGELOG.md` 最新版本段、`README.md`/`README_EN.md` 安装锚点、`docs/ACCEPTANCE.md` 首部与 `docs/COMPLIANCE.md` 核实时点版本一致），不使用 `|| true`。
