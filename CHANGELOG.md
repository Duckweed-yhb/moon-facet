# Changelog

本项目遵循 Keep a Changelog 与语义化版本。

## [Unreleased]

- 新增 OpenAPI 3.x / AsyncAPI 2.x 能力清单适配器：每个 operation 映射为稳定 topic ID（动词 + 归一化路径，参数段 `{user_id}` 记为 `param-user-id`），复用核心 `TopicSpec` 与比较内核；非法 JSON、缺 `paths`/`channels`、重复 `operationId`、非法路径模板、非对象节点与未知动词全部失败关闭。
- 新增多基线并排趋势视图：对多次历史审计记录按主题统计首次出现、最后出现、覆盖次数与逐发布存在曲线，条目按 topic ID 确定性排序，输出文本、JSON 与 SARIF 2.1.0；SARIF 记录各发布的 missing、duplicate、orphan 三类问题，按 topic ID 升序、发布下标升序确定性排序，干净趋势 `results` 为空；严格拒绝空必需清单、空发布集、重复发布标签与非法规格。
- 新增 CLI help 快照适配器：解析捕获的 `--help` 文本，命令主题 `cmd-<command>`、flag 主题 `<command>-<flag>`（小写、`_` 转 `-`），复用核心 `TopicSpec` 与比较内核；空命令、重复命令、重复 flag、非法 flag 名、无法识别裸 token 与无命令快照全部失败关闭；CLI 提供 `help-snapshot` 子命令，退出码沿用 0/1/2。
- OpenAPI 适配器在 OAI 公开示例 `petstore.json`（固定 commit `e2a7747e4483544babff9210c1ac98e8ff667fae`，CC BY 4.0）上完成自比较与裁剪缺失回放，统计与限制记入参赛资料语料评估文档；语料不入库。
- 跨版本真实语料趋势：在 `github/rest-api-description` 两份日期归档规范（固定 commit `b92256ce46b5b43d8b43e016c9a8158167a23b0a`，MIT）上接入 `trend` 流程实测，1288 个操作双向比较与两版本趋势均干净、操作面零漂移；统计、复现命令与 `$ref` 限制记入参赛资料语料评估文档，语料不入库。
- OpenAPI 归一化兼容根路径 `/`，映射为 `<verb>-root`。
- 新增本地 `$ref` 解析：支持同文档 `#/...` JSON Pointer 与相对路径跨文件引用（`./`、`../`，文件由调用方提供的加载器读取）；循环引用、缺失目标、非法引用分别以 `ref-cycle` / `ref-missing` / `ref-invalid` 稳定错误码失败关闭，不无限递归；OpenAPI 适配器在提取 `operationId`/`summary` 前先解引用路径项与操作节点。14MB GitHub REST 两份归档规范全树清点 10943 / 10939 处引用全部解析成功，无循环、无缺失；wasm 复测一致，js 后端无宿主文件绑定，仅在内存测试中跑小样本。

## [0.3.0] - 2026-12-07

- CLI 重构为显式 `markdown` / `inventory` / `collection` / `diff` 子命令，旧版双文件形式按扩展名自动探测；拒绝重复选项、互斥输出格式、未知参数与缺失选项值。
- 新增 SARIF 2.1.0 机器可读报告：每条结果携带 ruleId、topicId、工件位置与问题类别，结果按类别、topic ID、所属分组确定性排序。
- 新增多文档集合比较：一份必需清单对多个实现/语言/版本目标，聚合 `covered_in_all` 与 `covered_in_any` 覆盖率，按文档分组报告问题；严格拒绝空必需清单、空目标集与重复目标名。
- 新增 JSON 能力清单适配器（`{"capabilities":[{"id":"...","title":"..."}]}`），复用核心 `TopicSpec` 模型；非法 JSON、缺字段、类型错误与非法 ID 全部失败关闭。
- 新增版本生命周期差异：两次审计之间分类为新增、已解决、仍存在问题，输出覆盖率趋势与过期抑制清单；仅已解决改进不失败门禁。
- 问题 JSON 对象补充所属文档字段；基线抑制保留原始完整报告，过期抑制以退出码 2 拒绝。
- 四后端测试矩阵（native、js、wasm、wasm-gc）与独立进程 CLI 验收覆盖退出码 0/1/2、JSON、SARIF、集合与生命周期输出。

## [0.2.0] - 2026-12-06

- 从单文档目录原型升级为跨文档主题覆盖审计内核；
- 支持显式稳定主题 ID、改名/翻译/移动容忍，以及缺失、重复和孤立主题诊断；
- 新增严格标注校验、文本和 JSON 报告；
- 新增显式基线与过期抑制检测；
- 新增 Native 文件 CLI 和稳定的 0/1/2 退出码；
- 新增四后端测试矩阵、独立进程 CLI 验收和双语迁移遗漏回放。

## [0.1.0] - 2026-11-09

- 初始节点池、层级图、Markdown 标题解析、度量和 ASCII 树原型。
