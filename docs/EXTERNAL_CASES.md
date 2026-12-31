# 外部公开文档案例（固定 commit 回放）

> 本页记录用 `moon-facet` 在**与作者无关的公开开源文档仓库**上做的真实回放，作为「生态增量」的补充证据。
> 取证日期：2026-12-31；本仓版本：0.9.0（文档/证据轮）。
> **诚实边界**：这是本仓在外部公开文档上的复现案例，不是外部项目采用 `moon-facet` 的证据；上游文档也没有内置 `moon-facet` 的 `{#topic-id}` 标注。脚本只把固定 commit 的归档下载到临时目录，绝不把上游语料提交进本仓，也不修改外部仓库。

## 1. 方法：声明清单 vs 实际文档

两个仓库都使用 mdBook 的 `SUMMARY.md` 作为「声明清单」，并在固定 commit 的实际文档目录上做对照：

- **声明清单**：`SUMMARY.md` 中指向 `.md` 文件的链接（忽略外链、非 `.md` 链接与锚点），每个链接转换成一个 `topic-id<TAB>title` 需求条目；`topic-id` 由资料根起的相对路径确定性生成（小写、非字母数字转为 `-`），标题取链接文字。
- **实际文档**：资料目录下全部 `.md` 文件（排除 `SUMMARY.md` 本身）。上游 Markdown 标题没有 `{#topic-id}` 标注，所以脚本**只在临时目录的派生副本中**给每个文件的第一个 ATX 标题追加一个 `{#<路径派生 ID>}` 标注；不修改其余正文、不修改上游仓库，也不把派生副本写入本仓。标注只在代码围栏之外识别，避免把代码示例当成标题。
- **比较命令**：`moon run cmd/moon-facet --target native -- inventory <临时目录>/required.tsv <临时目录>/actual.md --json`。
- **统计口径**：`required` / `covered` 来自 CLI JSON；`missing` / `duplicate` / `orphan` 为 CLI `issues` 中对应 `kind` 的条数；退出码 `0` 表示 `clean=true`，`1` 表示存在 finding（如 `missing` 或 `orphan`）。
- 该口径只比较「SUMMARY 声明的页面 vs 资料目录中实际存在的页面（以首个标题为锚点）」，不是能力语义覆盖率，也不是「声明 vs 源码实现」判定；每个文件只标注首个标题，子标题不参与本案例。

原样日志、精确命令与临时路径见 [`docs/evidence/2026-12-31-external-case/01-external-cases.log`](./evidence/2026-12-31-external-case/01-external-cases.log)；复跑入口见下。

## 2. 案例一：`rust-lang/mdBook`（v0.5.4）

| 项 | 值 |
|---|---|
| 仓库 | <https://github.com/rust-lang/mdBook> |
| 固定 tag / commit | `v0.5.4` / `2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d` |
| 许可证 | **MPL-2.0**（上游 `LICENSE`，15,921 字节，首行 `Mozilla Public License, version 2.0`） |
| 归档 URL | <https://github.com/rust-lang/mdBook/archive/2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d.zip> |
| 归档字节 / SHA-256 | 1,270,779 B / `872242c176c3c27c80cee7641816b01c6050455920d057efc50d0dc35ca2aba7` |
| 资料根 / SUMMARY | `guide/src/` / `guide/src/SUMMARY.md` |
| 声明条目（唯一路径） | 31（31） |
| 实际 `.md` 文件（排除 SUMMARY） | 34，全部有首个 ATX 标题 |
| CLI 退出码 | **1**（存在 orphan finding） |
| 统计 | `required=31 covered=31 missing=0 duplicate=0 orphan=3 clean=false` |

三条 `orphan`（都是实际文档目录中存在、但 `SUMMARY.md` 没有声明的页面）：

- `mdbook-guide-src-404` — `Document not found (404)`
- `mdbook-guide-src-cli-arg-watcher` — `` `--watcher` ``
- `mdbook-guide-src-guide-readme` — `User guide`

结论：31 个声明页面全部在实际文档中找到对应首个标题（31/31 覆盖，0 缺失、0 重复）；同时工具点出了 3 个未在 `SUMMARY.md` 声明的真实页面（404 页、内部 `--watcher` 页与 `guide/README.md`），因此退出码为 1。这对应实际维护中「目录/书签未收录全部文档页」的一类真实漂移。

## 3. 案例二：`rust-lang/book`（trpl-v0.3.0）

| 项 | 值 |
|---|---|
| 仓库 | <https://github.com/rust-lang/book> |
| 固定 tag / commit | `trpl-v0.3.0` / `4717cec4ba387b4925cff394d71e3d95fb36476b` |
| 许可证 | **MIT OR Apache-2.0**（上游 `LICENSE-MIT` 1,071 B + `LICENSE-APACHE` 10,847 B） |
| 归档 URL | <https://github.com/rust-lang/book/archive/4717cec4ba387b4925cff394d71e3d95fb36476b.zip> |
| 归档字节 / SHA-256 | 8,993,900 B / `afa79af691480aa702fadee7949bcdbccee1c9f98705de0c8a1f35046a04d01a` |
| 资料根 / SUMMARY | `src/` / `src/SUMMARY.md` |
| 声明条目（唯一路径） | 111（111） |
| 实际 `.md` 文件（排除 SUMMARY） | 111，全部有首个 ATX 标题 |
| CLI 退出码 | **0** |
| 统计 | `required=111 covered=111 missing=0 duplicate=0 orphan=0 clean=true` |

结论：111 个声明章节全部对应实际章节文件，无缺失、重复或未声明页面，CLI 退出码 0；这是声明清单与实际文档完全对齐的干净样本。

## 4. 复跑

前提：可访问 GitHub（脚本使用 Python 标准库下载归档；若环境需要代理，请设置 `HTTPS_PROXY` / `HTTP_PROXY`），并已安装本仓所需的 `moon` 工具链。

```sh
python scripts/check_external_case.py
```

脚本会：

1. 输出临时工作目录（`%TEMP%/moon-facet-external-*`，系统临时目录，**不写入仓库**）；
2. 下载两个固定 commit 的归档，打印字节数与 SHA-256；
3. 校验并打印上游许可证文件；
4. 生成临时 `required.tsv` 与 `actual.md`（后者仅给每个文件首个 ATX 标题追加 `{#id}`）；
5. 打印完整 CLI 命令、退出码、JSON 统计与 finding 清单。

本目录下的原始日志即该命令在 2026-12-31 本机 Windows 环境的一次实跑输出。

## 5. 限制与结论

- **不是外部采用**：两个仓库与本项目作者无关，也没有使用本工具；本页只证明工具在外部公开文档的固定快照上能复跑并给出确定性统计。
- **派生标注**：上游 Markdown 不含 `{#topic-id}` 标注，脚本在临时副本中为每个文件首个 ATX 标题按路径派生注入标注；若上游原本已有标注或把能力写进正文而非标题，口径会不同。这是适配层限制，不是上游文档缺陷。
- **粒度**：声明清单是 `SUMMARY.md` 的页面级链接，实际文档只取每文件首个 ATX 标题；不比较子标题、不比较正文语义，也不做「声明 vs 实现」。
- **离线可复现性**：归档在运行时下载到临时目录；本仓不提交上游内容，只提交脚本与统计日志；归档字节与 SHA-256 已记在上面，若 GitHub 生成的归档字节以后变化，以固定 commit 的内容为准并重新记录。
- **不在 CI**：外部网络下载不进入 CI；本仓 CI 只新增只读的 `scripts/check_doc_consistency.py` 文档版本一致性检查。外部案例由本脚本按需复跑。
