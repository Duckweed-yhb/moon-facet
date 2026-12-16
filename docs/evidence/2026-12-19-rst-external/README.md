# 证据：外部真实 reStructuredText 语料（0.8.0）

**来源**：`sphinx-doc/sphinx`，固定 tag `v7.4.7`（annotated tag object `73730243d31c7e5fb76a7fe1555f53aa37d6fd4b`），commit `0d912c85fd3ec385432fe707f6a0678425d1e841`（2024-07-20，`Bump to 7.4.7 final`）。

- 许可证：BSD-2-Clause（上游 `LICENSE.rst`，3,135 字节，Copyright (c) 2007-2024 by the Sphinx team）。
- 文件范围：只取 `doc/usage/restructuredtext/basics.rst`（20,824 字节，638 行）。
- 存储位置：只下载到临时目录 `_build/rst-external/`（`.gitignore` 排除）；**上游文件不提交进仓库**，本目录只保留命令输出与统计日志。

## 复现

在 `2026-12/moon-facet` 下：

```sh
mkdir -p _build/rst-external
cd _build/rst-external
git init -q
git fetch --depth 1 https://github.com/sphinx-doc/sphinx.git refs/tags/v7.4.7
git rev-parse "FETCH_HEAD^{commit}"          # 0d912c85fd3ec385432fe707f6a0678425d1e841
git show FETCH_HEAD:doc/usage/restructuredtext/basics.rst > basics.rst
git show FETCH_HEAD:LICENSE.rst > SPHINX_LICENSE.rst
cd ../..
```

随后在本仓运行（输出见 `01`–`04` 日志）：

| 命令 | 退出码 | 结果 |
| --- | --- | --- |
| `markdown _build/rst-external/basics.rst _build/rst-external/basics.rst --format rst` | 0 | `0/0 topics covered`（原始上游文档没有 `{#topic-id}` 标注） |
| `markdown _build/rst-external/annotated.rst _build/rst-external/annotated.rst --format rst` | 0 | `21/21 topics covered`（临时派生副本为 21 个顶格标题加 `{#rst-N}` 标注） |
| `inventory _build/rst-external/annotated.rst _build/rst-external/basics.rst --json` | 1 | `required=21, covered=0`，21 条 `missing` |
| `inventory _build/rst-external/annotated.rst _build/rst-external/annotated.rst --json` | 0 | `required=21, covered=21, clean=true` |

## 回放缺口与边界

- 原始 `basics.rst` 是普通 reST 文档，标题没有显式稳定 ID；本仓的跨文档身份只来自 `{#topic-id}` 标注（与 Markdown 同一套规则），不从标题文本推断，因此直接自比较读出 0 项。用派生标注副本作必需清单时，原始文档的 21 项全部为 `missing`——这是身份模型口径下的**已知回放缺口**，不是解析错误或崩溃。
- `parse/rst.mbt` 本轮只支持 `=`（1 级）与 `-`（2 级）的 underline-only 与 overline+underline 标题子集；上游 `basics.rst` 中还有 2 处 `~` 装饰线的另一级标题，不在子集内，按设计忽略。缩进 literal block 里的标题示例按「标题与装饰线须顶格」规则忽略（对应 `parse_test.mbt` 的缩进测试）。
- 派生副本在临时目录生成，仅用于验证真实标题形状与统计；不改动上游文件，也未入库。
