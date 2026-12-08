# moon-facet 项目申报书

## 项目名称与方向

`moon-facet`：MoonBit 格式无关的能力清单比较与覆盖治理内核，属于语言和开发工具方向。

## 项目简介与通用性

同一产品常同时维护用户手册、管理员手册、多语言手册、API 能力清单和不同版本文档。标题会改名、翻译或移动，文件差异和标题比较无法稳定判断必需能力是否遗漏。moon-facet 使用显式稳定的 topic ID 作为身份，生成可进入 CI 的确定性覆盖报告；核心比较模型不绑定 Markdown，Markdown 标题、TSV manifest、JSON 能力清单只是输入适配器，同一套内核可对接文档、API 清单、交付清单与版本治理。

## 使用场景

1. 检查用户手册与管理员手册是否共同覆盖安全、备份和迁移主题；
2. 检查中英文手册在章节翻译、改名或移动后是否保持主题对应；
3. 检查一份必需能力清单在多个实现、语言或版本之间的覆盖情况；
4. 检查版本升级时是否遗漏回滚、兼容性或迁移说明，并跨版本跟踪新增与已解决缺口。

## 核心功能（已实现，源码与测试覆盖）

- 稳定主题 ID 提取，跨文档比较，缺失/重复/孤立主题检测，严格标注校验；
- 单文档对比较与多文档集合比较：聚合 `covered_in_all` 与 `covered_in_any` 覆盖率，按文档分组报告；
- JSON 能力清单适配器、严格 TSV manifest 解析，以及 OpenAPI 3.x / AsyncAPI 2.x 规范适配器（operation 映射为动词+归一化路径的稳定 ID）；适配器在提取操作标题前解引用本地 `$ref`（同文档指针与相对路径文件），指针数组下标按 RFC 6901 选中元素、越界记 `ref-missing`、非法下标记 `ref-invalid`，循环、缺失、非法引用以 `ref-cycle` / `ref-missing` / `ref-invalid` 稳定错误码失败关闭；坏格式失败关闭；
- 显式基线抑制与过期抑制检测；版本生命周期差异（新增、已解决、仍存在、覆盖率趋势）；多基线并排趋势（首次/最后出现、覆盖次数与逐发布存在曲线），输出文本/JSON/SARIF 2.1.0；
- 文本、JSON 与 SARIF 2.1.0 报告，所有集合输出确定性排序；
- Native CLI 以退出码 0/1/2 区分覆盖完整、发现问题和输入/基线错误；CLI help 快照适配器把命令与 flag 解析为主题；审计内核运行于 Native、JavaScript、Wasm、Wasm-GC；
- 目录适配器可检查 `README.md`/`README_EN.md` 配对，并用 `doocs/leetcode` 固定 commit 的 `solution/` 目录验证 4,138 对真实双语文档；OpenAPI 适配器在 OAI 公开 `petstore.json` 固定 commit 示例上完成自比较与裁剪缺失回放。

## 计划中（尚未实现）

- 远程 URL `$ref` 抓取与跨文件规范目录的 CLI 多文件读取；
- 更多非 Markdown 结构化输入的直接解析。

## 发布状态

- 源码在 GitHub 仓库 `https://github.com/Duckweed-yhb/moon-facet` 可用，包含全部实现与测试。
- 截至 2026-12-07，`0.3.0` 已发布到 Mooncakes 并可被注册表解析（本机 `moon view Duckweed/moon-facet@0.3.0` 返回 Latest: 0.3.0，仅 1 个版本）；`0.2.0` 未发布。注册表 `0.3.0` 对应 CHANGELOG `[0.3.0]` 段，当前 `main` 的 `Unreleased` 能力（OpenAPI/AsyncAPI 适配器、本地 `$ref` 解析与数组下标、help 快照、多基线趋势）尚未发版；本申报书“已实现”指源码落地并有测试覆盖，不等于已发布到 Mooncakes，是否升版发版由维护者决定。

## 原创与开源说明

项目不是通用 Markdown 解析器或目录生成器；核心贡献是跨清单稳定身份、覆盖关系和 CI 诊断。核心代码为 MoonBit 原生实现，目录发现使用可审计的 Python 薄适配器；JSON 解析复用工具链自带的 `moonbitlang/core/json`（Apache-2.0），仓库未复制第三方解析器源码。仓库采用 MIT 许可证。公开语料不复制进仓库，其来源、固定版本、许可证（双语目录语料 CC BY-SA 4.0，OpenAPI 示例仓库 CC BY 4.0、文档内声明 MIT）和使用范围均已记录。

## 仓库

[github.com/Duckweed-yhb/moon-facet](https://github.com/Duckweed-yhb/moon-facet)
