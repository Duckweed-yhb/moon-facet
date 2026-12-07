# moon-facet 项目申报书

## 项目名称与方向

`moon-facet`：MoonBit 多文档主题覆盖与同步审计工具，属于语言和开发工具方向。

## 项目简介与通用性

同一产品常同时维护用户手册、管理员手册、多语言手册和不同版本文档。标题会改名、翻译或移动，文件差异和标题比较无法稳定判断必需主题是否遗漏。moon-facet 在 Markdown 标题中使用显式主题 ID，生成可进入 CI 的确定性覆盖报告，适用于任何采用 Markdown 维护多套文档的项目。

## 使用场景

1. 检查用户手册与管理员手册是否共同覆盖安全、备份和迁移主题；
2. 检查中英文手册在章节翻译、改名或移动后是否保持主题对应；
3. 检查版本升级时是否遗漏回滚、兼容性或迁移说明。

## 核心功能

已实现稳定主题 ID 提取、跨文档比较、缺失/重复/孤立主题检测、严格标注校验、文本与 JSON 报告、显式基线及过期抑制检测。Native CLI 以退出码 0/1/2 区分覆盖完整、发现问题和输入错误；审计内核运行于 Native、JavaScript、Wasm、Wasm-GC。目录适配器可检查 `README.md`/`README_EN.md` 配对，并已用 `doocs/leetcode` 固定 commit 的 `solution/` 目录验证 4,138 对真实双语文档。

## 原创与开源说明

项目不是通用 Markdown 解析器或目录生成器；核心贡献是跨文档稳定身份、覆盖关系和 CI 诊断。核心代码为 MoonBit 原生实现，目录发现使用可审计的 Python 薄适配器；仓库采用 MIT 许可证。公开语料不复制进仓库，其来源、固定版本、CC BY-SA 4.0 许可证和使用范围均已记录。

## 仓库

[github.com/Duckweed-yhb/moon-facet](https://github.com/Duckweed-yhb/moon-facet)
