# moon-facet 项目申报书

- **项目名称**：moon-facet——多来源能力清单治理内核
- **项目方向**：开发者工具——CI 中的多来源能力覆盖治理
- **参赛者**：余泓彬（GitHub：Duckweed-yhb；Mooncakes：Duckweed）
- **仓库**：<https://github.com/Duckweed-yhb/moon-facet>（60 个连续提交）
- **许可证与发布**：MIT；`Duckweed/moon-facet@0.4.0` 已发布，当前 `main` 与发布版一致。

## 项目简介与通用价值

同一项产品能力常同时存在于中英文手册、CLI 帮助、JSON 清单和 OpenAPI/AsyncAPI 规范中。标题翻译、改名或移动会让文本 diff 误报，而单份文档检查无法回答“要求的能力是否在所有载体和版本中完整覆盖”。moon-facet 将不同来源归一化为显式、稳定的能力 ID，再确定性报告缺失、重复、孤立与版本趋势，作为发布 CI 的覆盖门禁。

项目不是单一格式审计脚本：Markdown、JSON、CLI help、OpenAPI 和 AsyncAPI 都只是输入适配器，SARIF 只是输出适配器，独立核心是格式无关的稳定身份与覆盖关系。它与文档质量检查、API 契约语义差异和通用 SARIF 构建工具互补，不替代它们。

## 预期使用场景

1. 比较中英文或多版本手册，确认必需能力在翻译、改版和章节迁移后仍完整覆盖。
2. 将 Markdown、JSON、CLI help、OpenAPI/AsyncAPI 归一化，在 CI 中阻止能力缺失、重复或孤立条目进入发布分支。
3. 为 SDK、CLI、协议实现或课程资料维护跨版本能力基线，输出 JSON、Markdown、SARIF 报告和趋势数据供其他工具消费。

## 核心功能、边界与验证

- MoonBit 原生实现稳定 ID 模型、必需/可选规则、缺失/重复/孤立诊断、确定性排序、稳定退出码、生命周期与多版本趋势；支持 Markdown、JSON、CLI help、OpenAPI/AsyncAPI 和本地跨文件 `$ref`。
- 选择显式 ID 而非标题相似度，代价是作者需要标注身份，收益是翻译、改名和移动不会误报；适配器只抽取能力，不猜测自然语言或 Schema 语义；非法 ID、重复 operationId、循环或缺失 `$ref` 均失败关闭。
- 远程 `$ref` 具备超时、字节上限、TLS 失败归类、显式重定向策略、非公网地址拒绝与解析后地址固定；CLI 提供 `--remote` / `--no-follow`。该能力用于受控规范输入，不宣称解决认证代理或所有宿主网络策略。
- 当前测试 native 103、JavaScript 78、Wasm 94、Wasm-GC 72 项，全部通过；仓库提供一条命令演示、公开语料验证、四目标 CI 和 Mooncakes 发布记录。
- **明确不做**：自然语言语义等价、Schema/参数内部语义兼容性和通用文档质量检查；这些职责交给专用工具，本项目只治理可显式标识的能力覆盖。

## 原创与参考说明

核心模型、比较算法、适配器、远程输入策略和报告链路均由本项目使用 MoonBit 实现；公开语料只用于可复现验证，不复制其实现。第三方依赖、语料来源和许可证见仓库 `PROVENANCE.md`。
