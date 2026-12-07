# moon-facet

[English](./README_EN.md)

用 MoonBit 实现的多文档主题覆盖审计工具。它使用显式、稳定的主题 ID 比较不同手册：标题改名、翻译或移动章节不会误报，而必需主题缺失、重复定义和目标侧孤立主题会被确定性发现。

## 已实现闭环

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

`audit.compare` 以源手册为必需主题集合，报告：

- 源手册主题在目标手册中缺失；
- 任一手册内同一主题 ID 重复定义；
- 目标手册出现源手册没有的孤立主题；
- 覆盖数量、稳定文本报告和 JSON 报告；
- 严格模式拒绝格式错误的主题标注；
- 显式基线可抑制已经人工确认的差异，同时保留原始完整报告。

普通标题不会被猜测为主题 ID，因此工具不会用标题相似度冒充确定性对应关系。

核心比较并不绑定 Markdown。适配器可构造 `TopicSpec` 清单并调用
`audit.compare_inventory`，用于 JSON 能力清单、API 覆盖矩阵、版本交付清单等结构化数据；Markdown 标题只是当前提供的首个解析适配器。

也可以使用便于任意语言生成的严格清单格式，每行由一个制表符分隔稳定 ID 和标题：

```text
auth<TAB>Authentication
backup<TAB>Backup and restore
```

`audit.parse_inventory_manifest` 会忽略空行和 `#` 注释，并拒绝空字段、非法 ID 或列数错误；示例见 `examples/manuals/*.topics.tsv`。CLI 可用 `--inventory` 直接比较两份清单，空的必需清单会失败关闭。

## 安装

```sh
git clone https://github.com/Duckweed-yhb/moon-facet
cd moon-facet
moon test
```

## 运行

```sh
moon run examples/demo --target native
```

演示同时输出单文档结构统计和跨手册覆盖审计。示例中 `export` 缺失、`audit-log` 仅出现在目标手册，因此会得到可复现的问题清单。

Native CLI 直接审计两份文件：

```sh
moon run cmd/moon-facet --target native -- source.md target.md
moon run cmd/moon-facet --target native -- source.md target.md --json
moon run cmd/moon-facet --target native -- source.md target.md --baseline accepted.txt
moon run cmd/moon-facet --target native -- expected.tsv actual.tsv --inventory
```

构建后的独立程序使用稳定退出码：`0` 表示覆盖完整，`1` 表示发现审计问题，`2` 表示参数、文件读取或主题标注错误。`scripts/check_cli.py` 会在独立进程中验证三种结果。

基线文件每行写一个经过人工确认、暂时接受的 topic ID；空行和 `#` 注释会被忽略。已经不再对应任何问题的条目属于过期抑制，CLI 会以退出码 `2` 拒绝，防止基线永久隐藏已修复问题。

对于采用 `README.md` / `README_EN.md` 约定的大型公开仓库，可先审计目录级双语文件覆盖：

```sh
python scripts/check_bilingual_corpus.py path/to/corpus --require-pairs 100 --json
python scripts/check_bilingual_corpus_test.py
```

该适配器只负责文件发现，不把文件名配对冒充正文语义一致。`doocs/leetcode` 的适用性、许可证边界和复现实验方法见 [`参赛资料/公开语料评估-doocs-leetcode.md`](./参赛资料/公开语料评估-doocs-leetcode.md)。

```sh
moon fmt --check
moon check --target native --deny-warn
moon test --target native
```

当前 Native 共有 33 项测试；四个后端使用相同的纯计算审计内核，Native 额外验证文件 CLI。

## 包结构

| 包 | 职责 |
|---|---|
| `audit/` | 显式主题 ID 提取、跨文档覆盖比较和文本报告 |
| `cases/` | 可复现的双语迁移手册遗漏回放 |
| `parse/` | Markdown ATX 标题和章节正文长度解析 |
| `model/` | 共享节点池、层级图和跨视图对齐模型 |
| `metric/` | 正文长度、占比、子节点数和深度 |
| `render/` | ASCII 层级树 |
| `examples/demo` | 单文档结构分析与双手册覆盖审计演示 |

## 适用场景

1. 用户手册与管理员手册必须共同覆盖安全、备份和迁移主题；
2. 中英文手册章节改名或移动后仍需保持主题对应；
3. 新版本文档必须覆盖上一版本规定的迁移说明。

## 当前边界

- 内置解析器只处理 Markdown ATX 标题中的 `{#topic-id}`，格式无关的清单 API 可由其他适配器调用；
- 不判断正文内容是否正确或充分；
- 不使用大模型或模糊语义匹配；
- 标题级 CLI 接收两份 Markdown 文件；大型语料的目录级文件配对由独立薄适配器完成；
- 已确定 `doocs/leetcode` 作为公开真实目录语料，但仓库不内置其内容；复现实验必须固定上游 commit；
- 不宣称能够验证翻译质量或正文语义正确性。

与普通目录生成器的区别是：`moon-facet` 的核心产物不是单文档目录，而是多个文档之间可进入 CI 的稳定覆盖关系和缺口报告。

## 许可证

MIT。
