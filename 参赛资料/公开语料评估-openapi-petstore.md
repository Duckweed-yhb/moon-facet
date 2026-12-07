# 公开语料评估：OpenAPI 3.0 Petstore 示例

## 结论

用内置 OpenAPI 3.x 适配器跑了一份体积可控、许可证清晰的公开规范示例，验证适配器在真实 JSON 规范上能稳定映射操作到主题 ID，并通过既有比较内核输出覆盖、缺失、重复统计。语料内容不复制进仓库，只在临时目录下载与运行。

## 固定来源

- 上游仓库：<https://github.com/OAI/learn.openapis.org>
- 固定 commit：`e2a7747e4483544babff9210c1ac98e8ff667fae`（浅克隆 HEAD，完整 SHA）
- 扫描文件：`examples/v3.0/petstore.json`
- 仓库许可证：CC BY 4.0（LICENSE 为 Attribution 4.0 International）
- 规范内声明许可证：文档 `info.license.name` 为 MIT
- 抓取日期：2026-12-07（Asia/Shanghai）
- 文件体积：4,317 字节

## 扫描范围与方法

- 只遍历规范根对象的 `paths`；`servers`、`tags`、`parameters`、`responses`、`components.schemas` 不进入主题清单。
- 动词白名单：`get`/`post`/`put`/`delete`/`patch`/`head`/`options`/`trace`/`subscribe`/`publish`，其余动词失败关闭。
- 主题 ID 规则：`<verb>-<归一化路径>`；路径分段小写，参数段 `{petId}` 记为 `param-petid`。
- 本地同文档 `#/...` `$ref` 由内置解析器解引用；远程 URL 不抓取；不引入第三方规范解析器；不处理 YAML 规范。
- 运行方式：原生 CLI `inventory` 子命令，必需清单与实际清单都指向同一份规范（自比较），再用本地裁剪副本验证缺失路径。

## 2026-12-07 实测统计

自比较（`petstore.json` 对自身）：

- 路径数：2；操作数：3；动词分布：`get` × 2、`post` × 1
- 适配器输出主题数：3；归一化后不同主题 ID：3；归一化冲突：0
- 报告：required 3，covered 3，clean `true`，issues 空；退出码 0
- SARIF 2.1.0：`results` 为空数组；退出码 0
- 3 个操作均带 `summary` 与 `operationId`，无标题回退项
- 2026-12-08 复核：全树 7 处内部 `#/components/...` 引用在 native 与 wasm 后端全部解析成功，无循环、无缺失、无非法；本次固定 commit 实测下载 4,140 字节（上游示例随文档版本可能微调，以固定 commit 实测为准）

映射结果：

| 动词 | 路径 | 主题 ID | 标题（summary） |
| --- | --- | --- | --- |
| GET | `/pets` | `get-pets` | List all pets |
| POST | `/pets` | `post-pets` | Create a pet |
| GET | `/pets/{petId}` | `get-pets-param-petid` | Info for a specific pet |

裁剪副本（本地删除 `POST /pets` 与 `GET /pets/{petId}`，非上游内容）：

- 报告：required 3，covered 1，clean `false`；退出码 1
- 缺失：`post-pets`（Create a pet）、`get-pets-param-petid`（Info for a specific pet）
- 未出现重复主题或孤立主题

## 已知限制

- 适配器只取 `paths`/`channels`；规范中的安全方案、参数约束、响应 schema 不参与覆盖判断。
- 本例响应与 schema 的内部 `#/components/...` 引用已能解引用，但引用目标内部的字段、约束与响应结构仍不进入覆盖判断，不判断目标 schema 是否完整。
- 本份示例未覆盖 `put`/`delete`/`patch` 等动词，也未覆盖跨大小写或下划线参数名的归一化冲突；这些路径由单元测试固定。
- 自比较只能证明解析与映射稳定，不能证明两个真实版本之间的 API 演进情况。
- 统计绑定上述固定 commit；上游后续提交可能改动示例内容，复现必须重新记录 commit、文件路径、命令与时间。

## 复现记录要求

可复现报告至少记录：上游完整 commit SHA、扫描文件相对路径、命令行参数、运行时间、路径数/操作数/主题数/冲突数/退出码，以及所遵循的许可证版本。语料文件与本地裁剪副本均不入库。

## 跨版本趋势：未执行

本次没有跑成同一必需清单在两个以上规范版本上的覆盖率趋势，理由与复现条件见《公开语料评估-doocs-leetcode.md》的“跨版本趋势语料”小节；不能用目录配对数或单份示例的自比较结果冒充版本趋势。
