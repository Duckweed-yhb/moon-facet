# moon-facet 项目申报书

- **项目名称**：moon-facet——多来源能力清单治理内核
- **项目方向**：开发者工具——CI 中的多来源能力清单治理
- **参赛者**：余泓彬（GitHub：Duckweed-yhb；Mooncakes：Duckweed）
- **GitHub**：<https://github.com/Duckweed-yhb/moon-facet>
- **许可证与发布**：MIT；`Duckweed/moon-facet@0.3.2` 已于 2026-12-09 发布到 Mooncakes，注册表最新版与仓库 `main` 一致，本文所列能力均已进入发布包。

## 项目简介与通用价值

moon-facet 用显式、稳定的主题 ID 建立多份手册、接口规范和能力清单之间的对应关系。标题改名、翻译或章节移动不会误报；必需能力缺失、重复定义、目标侧孤立条目和版本趋势则会被确定性发现。它提供可嵌入的 MoonBit 纯计算内核和 CLI，适用于多语言文档、产品版本说明、OpenAPI/AsyncAPI 目录及内部能力基线，不是只处理一种格式或一种场景的专用审计脚本。

现有 MoonBit 生态已有文档质量检查（`MoonDocCheck`/`moondockit`）、API 契约语义校验与差异（`Han-Wentao/mooncontract`、`moonapi_check`/`oas-auth-diff`）和 SARIF 构建（`Derk2006/sarifkit`）；本项目不替代这些工具（2026-12-09 用 `moon search` 逐个核实）。它们各自侧重文档质量、契约语义差异或报告格式，比较维度与本项目不同：moon-facet 的独立能力是先把多种来源归一化为同一组稳定能力 ID，再判断跨语言、跨载体、跨版本的“要求的能力是否都被覆盖”，报告层才按需输出 SARIF。

## 预期使用场景

1. 比较中英文或多版本技术手册，确认必需能力在翻译、改版和章节迁移后仍完整覆盖。
2. 将 Markdown、JSON、OpenAPI、AsyncAPI 等来源归一化为统一 TopicSpec，在 CI 中阻止能力缺失、重复或孤立条目进入发布分支。
3. 为 SDK、CLI、协议实现或课程资料维护跨版本能力基线，输出机器可读报告和趋势变化供其他工具消费。

## 核心功能、验证与边界

- 稳定主题 ID、必需/可选规则、重复/缺失/孤立诊断、确定性排序、退出码、JSON/Markdown/SARIF 输出和多基线趋势比较。
- 支持 Markdown、JSON、OpenAPI、AsyncAPI 适配，以及本地跨文件 `$ref`；适配器只负责抽取，核心比较逻辑保持格式无关。
- 实现路径与取舍：跨文档对应关系常见做法是标题相似度或文本 diff，本项目要求作者显式标注稳定 topic ID，代价是多一步人工标注，换来的是改名、翻译、章节移动都不误报的确定性判定——覆盖门禁一旦靠模糊匹配，误报会直接让人关掉它。第二个取舍是适配器只做抽取、不做语义判断，Schema 语义等价、自然语言等价一律排除，宁可少报也不猜。第三个是失败关闭：非法 ID、重复 operationId、`$ref` 循环或缺失都直接报错退出，不静默跳过，因为静默跳过会让“全覆盖”变成假象。
- 四目标严格检查、构建和测试均通过：native 96、JavaScript 78、Wasm 87、Wasm-GC 72；最新公开 CI：<https://github.com/Duckweed-yhb/moon-facet/actions/runs/48294636013>（提交 `b4ed385`，即 `v0.3.2` 发布提交，2026-12-09 核实）。
- 远程 HTTP(S) `$ref` 已具备超时、大小限制、重定向和 TLS 失败降级，并提供拒绝常见非公网字面地址的 `fetch_json_public`；DNS 重绑定仍需宿主传输层闭环，因此该功能仍不属于本次初审核心终点。Schema 内部语义差异、认证代理和自然语言语义等价也不在本阶段申报范围。

## 原创与参考说明

核心模型、比较算法、适配器和报告链路由本项目使用 MoonBit 实现。公开语料仅用于可复现验证，不复制其实现；第三方 MoonBit 依赖及许可证边界见仓库 `PROVENANCE.md`。