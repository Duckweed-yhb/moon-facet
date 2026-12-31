# 来源与原创性说明

`moon-facet` 当前实现为 MoonBit 原生代码，没有从其他语言项目移植实现，也没有复制第三方 Markdown、reStructuredText 或 AsciiDoc 解析器。项目只实现完成主题覆盖审计所需的 ATX 标题子集、reStructuredText 子集与 AsciiDoc 子集：`=`/`-`/`~`/`^`/`"` 1–5 级的 underline-only 与 overline+underline 标题（标题与装饰线须顶格）、docutils《reStructuredText Markup Specification》§2.4.3 Transitions 定义的过渡块（顶格、4 个及以上同一可打印 ASCII 标点字符、前后各须空行、不得位于节/文档首尾或紧邻另一过渡块）、§2.5.5 Field Lists 定义的顶层字段列表（`:字段名: 值`，字段名可含空格、空字段体允许、字段体可续行缩进含空行后缩进第二段，前后需空行且紧随段落不开启新列表），以及 reStructuredText 版本指令 `versionadded`/`versionchanged`/`deprecated`（`.. 指令名:: 版本 [说明]` + 缩进内容块，作用于下一个标题），以及 AsciiDoc 标题与属性行子集（依据 Asciidoctor 文档 `Section Titles and Levels`、`Attribute Entries`、`Valid user-defined names`：顶格 1–6 个 `=` 后接空格与标题；顶格 `:name: value` / `:name:` 属性行识别后跳过；列表/块/宏按正文处理，不猜语义；不称完整支持 AsciiDoc）；规则来自公开规范，未复制第三方解析器源码。

仓库中的 `examples/manuals` 与 `cases` 是为回归测试编写的合成语料，不代表真实第三方项目。它们用于证明标题翻译、章节移动、主题遗漏和基线过期等行为。`examples/manuals/*.capabilities.json` 同样是合成夹具，不对应任何真实产品清单。

`examples/corpus/` 同样是原创合成语料：假想产品「Fleet Console」的能力清单、中英文手册、两份 OpenAPI 规范与 API 能力清单全部由本项目自行撰写，未复制任何第三方手册、规范文本或产品文档。它用于端到端演示「标题翻译与章节移动不算缺口、删除真实能力必须被发现」；`scripts/check_e2e_corpus.py` 只调用本仓构建出的 CLI，不访问网络。`examples/corpus/rst/` 是原创合成的 reStructuredText 语料（假想产品「Atlas Vault」）：使用 underline-only 与 overline+underline 两种标题形式、`~`/`^`/`"` 层级、段落间过渡块、字段列表与版本指令，演示新增能力、删除能力与章节移动不算缺口；`examples/corpus/adoc/` 是原创合成的 AsciiDoc 语料（同一假想产品「Atlas Vault」），只使用标题与属性行子集；同样未复制任何第三方内容。

`audit/yaml.mbt` 的 YAML 读取器为本项目原创实现，只覆盖能力清单与 OpenAPI / AsyncAPI 所需的子集；**未引入第三方 YAML 解析器**，也未复制其源码，不支持的语法按失败关闭处理。`remote/auth.mbt` 与 `remote/transport.mbt` 的认证头校验、源/目标拆分与三种传输策略同样为原创；代理与 TLS 信任根分别复用工具链自带的 `@http.Proxy::Proxy` 与 `@tls.TrustedRoot`（Apache-2.0，随 MoonBit 工具链分发）。

`scripts/measure_memory.py` 与 `scripts/measure_sizes.py` 是本项目的测量脚本，只用 Python 标准库（`ctypes` 调用 Windows `GetProcessMemoryInfo`），没有第三方依赖；测到的数字写进 README，未能执行的项写「未执行」而不是估算。

后续加入真实公开文档时，必须在本文件记录项目名称、来源链接、具体版本、许可证、使用文件范围及所回放的已知缺口；不明许可证或禁止再分发的内容不得提交仓库。

JSON 能力清单适配器复用工具链自带的 `moonbitlang/core/json`（Apache-2.0，随 MoonBit 工具链分发），仓库内没有复制第三方 JSON 解析器源码；项目只实现主题覆盖审计所需的解析桥接。

`remote/` 包的远程文档抓取复用工具链自带的 `moonbitlang/core/async/http`（Apache-2.0，随 MoonBit 工具链分发），未引入第三方 HTTP 客户端；仓库内没有复制其传输实现。0.3.1 已验证本地与公网 HTTP(S) 探针、有限重定向与流式响应上限；0.4.0 把同一套本地受控证书端点跑齐 native / wasm / js 三后端（js 正向对照受 core `trust` 限制不可执行，按边界记录）。测试证书私钥由脚本临时生成并被忽略，不进入版本库。

远程抓取的兼容入口 `fetch_json` 只应处理维护者信任的 URL；`fetch_json_public` 会在初始请求和每次重定向前拒绝 localhost、含用户信息的 authority，以及常见非公网 IP 字面地址，但它只看 URL 文本。0.4.0 新增的 `fetch_json_pinned` / `fetch_text_pinned` 在此之上做解析后地址固定，闭合 DNS 重绑定窗口。认证头（Bearer / Cookie）现已开放，且只发首个 URL 的同源跳；代理与自定义信任根为 native / wasm 库入口，**经代理时地址由代理决定，重绑定窗口不闭环**，这一点在 README 的能力边界表里逐项标注，不当成「已加固」。CLI 的远程输入由 `--remote` 显式开启，默认不抓取。

地址固定所用的三个 core API 均来自工具链自带包（Apache-2.0，随 MoonBit 工具链分发），仓库内没有复制其实现：

- `moonbitlang/core/async/socket` 的 `Addr::resolve`（解析一次，字面 IP 直接返回不查 DNS）、`IpAddr`（`Ipv4(UInt32)` / `Ipv6(Bytes, scope_id~)`）与 `IpProtocolPreference::FavorV4`；
- `moonbitlang/core/async/http` 的 `Proxy::custom_tunnel`（注入连接工厂）与 `ClientConnection::enter_passthrough_mode`（把内层连接变成裸字节管道）；
- HTTPS 的 TLS 仍由 `@http` 在管道之上按 URL 原主机名建立，本包不自写密码学，也未使用 `NoVerification`。

`remote/pin.mbt` 的原创部分只有两块：对**解析结果**的公网性判定（含 IPv4-mapped / IPv4-compatible 按内嵌 IPv4 判定），以及「解析一次 → 校验 → 连同一个地址」的拨号器编排。js 后端不提供 `@socket` 类型，也不支持 `trust` 参数，因此地址固定在 js 上编译期缺失，这一点在 README 与本文件都按实测记录，不做降级伪装。

README 提及 `md-outline` 仅用于说明普通单文档目录工具与本项目“跨文档稳定身份和覆盖审计”的差异，不包含其代码或数据。

后续加入真实公开文档时，必须在本文件记录项目名称、来源链接、具体版本、许可证、使用文件范围及所回放的已知缺口；不明许可证或禁止再分发的内容不得提交仓库。

## 可选公开评估语料

`doocs/leetcode` 可在仓库外用于双语文件配对覆盖实验。本项目不收录其内容；使用者应从 <https://github.com/doocs/leetcode> 获取、固定被评估的 commit，并遵守该版本所声明的 CC BY-SA 4.0 条款。

`scripts/check_bilingual_corpus_test.py` 在临时目录创建的微型文件均为原创合成夹具，不复制 LeetCode 题面或上游题解。

## 外部 reStructuredText 真实语料（0.8.0，不入库）

- **项目**：Sphinx（`sphinx-doc/sphinx`）
- **来源链接**：<https://github.com/sphinx-doc/sphinx>；固定 tag `v7.4.7`（annotated tag object `73730243d31c7e5fb76a7fe1555f53aa37d6fd4b`），commit `0d912c85fd3ec385432fe707f6a0678425d1e841`（2024-07-20，`Bump to 7.4.7 final`）
- **许可证**：BSD-2-Clause（`LICENSE.rst`，3,135 字节；Copyright (c) 2007-2024 by the Sphinx team）
- **文件范围**：仅 `doc/usage/restructuredtext/basics.rst` 一个文件（20,824 字节，638 行）；只下载到临时目录 `_build/rst-external/`（`.gitignore` 排除），上游内容不提交进仓库；仓库内只保留命令行输出与统计日志 `docs/evidence/2026-12-16-rst-external/`。
- **回放结果与已知缺口**：原始文件不带本仓的 `{#topic-id}` 稳定标注，`markdown ... --format rst` 自比较为 `0/0 topics covered`（退出码 0，按设计不从标题文本推断身份）。在临时目录生成仅补 `{#rst-N}` 标注（保持顶格与装饰线长度规则）的派生副本后，自比较 `21/21 topics covered`（退出码 0）；派生副本作必需清单对原始 `basics.rst` 执行 `inventory` 得 `required=21, covered=0`、`21 项 missing`、退出码 1。上游使用 `~` 的另一级标题（2 处）在 0.8.0 回放时不在 `=`/`-` 子集内（0.8.2 起 `~`/`^`/`"` 已纳入子集，0.8.3 也纳入过渡块、0.8.4 也纳入字段列表、0.8.5 也纳入版本指令、0.8.6 另增 AsciiDoc 标题与属性行子集，但同样未重跑上游回放）；缩进 literal block 里的标题示例按顶格规则忽略。详细命令、退出码与日志见 `docs/evidence/2026-12-16-rst-external/README.md`。

## 外部公开文档案例（0.9.0，不入库）

`scripts/check_external_case.py` 在固定 commit 的两个无关公开开源文档仓库上做「`SUMMARY.md` 声明清单 vs 实际文档」回放；归档只在运行时下载到系统临时目录，**上游内容不提交进仓库**，本仓只保留脚本、统计与原始日志（`docs/evidence/2026-12-31-external-case/`、`docs/EXTERNAL_CASES.md`）：

- **rust-lang/mdBook**：<https://github.com/rust-lang/mdBook>；tag `v0.5.4`，commit `2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d`；许可证 MPL-2.0（`LICENSE`，15,921 字节）；文件范围仅 `guide/src/` 下 Markdown 文档（34 个 `.md`，排除 `SUMMARY.md` 后 34 个实际文档、31 条 `SUMMARY.md` 页面声明）与 `LICENSE`；脚本在临时目录给每个实际文件的首个 ATX 标题追加路径派生的 `{#id}` 标注（不修改上游原文），统计 `required=31 covered=31 missing=0 duplicate=0 orphan=3`、退出码 1。已知限制：派生标注是适配层，不是上游自带；只比较页面级声明与首个标题，不比较子标题或正文语义。
- **rust-lang/book**：<https://github.com/rust-lang/book>；tag `trpl-v0.3.0`，commit `4717cec4ba387b4925cff394d71e3d95fb36476b`；许可证 MIT OR Apache-2.0（`LICENSE-MIT` 1,071 字节 + `LICENSE-APACHE` 10,847 字节）；文件范围仅 `src/` 下 Markdown 文档（111 个实际文档、111 条 `SUMMARY.md` 页面声明）与两份许可证；同样的临时目录派生标注，统计 `required=111 covered=111 missing=0 duplicate=0 orphan=0`、退出码 0。已知限制同上。

两案例均为本仓在外部公开文档上的复现，不代表外部项目采用本工具；归档字节/SHA-256、原样命令与日志见 `docs/evidence/2026-12-31-external-case/01-external-cases.log`。
