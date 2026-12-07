# Changelog

本项目遵循 Keep a Changelog 与语义化版本。

## [Unreleased]

- 新增 `--inventory` CLI、严格 `TopicSpec` 构造和空必需清单拒绝，格式无关能力不再只存在于库 API。
- 新增严格的通用 topic manifest 解析器（`id<TAB>title`）和非 Markdown 示例清单。
- 新增格式无关的 `TopicSpec` 与 `compare_inventory`，Markdown 不再是核心比较模型的唯一输入；
- 新增 `README.md` / `README_EN.md` 目录覆盖扫描器及独立进程验收；
- 新增 `doocs/leetcode` 非内置、固定 commit 的公开语料复现实验说明。

## [0.2.0] - 2026-12-06

- 从单文档目录原型升级为跨文档主题覆盖审计内核；
- 支持显式稳定主题 ID、改名/翻译/移动容忍，以及缺失、重复和孤立主题诊断；
- 新增严格标注校验、文本和 JSON 报告；
- 新增显式基线与过期抑制检测；
- 新增 Native 文件 CLI 和稳定的 0/1/2 退出码；
- 新增四后端测试矩阵、独立进程 CLI 验收和双语迁移遗漏回放。

## [0.1.0] - 2026-11-09

- 初始节点池、层级图、Markdown 标题解析、度量和 ASCII 树原型。
