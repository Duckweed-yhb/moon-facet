# 来源与原创性说明

`moon-facet` 当前实现为 MoonBit 原生代码，没有从其他语言项目移植实现，也没有复制第三方 Markdown 解析器。项目只实现完成主题覆盖审计所需的 ATX 标题子集。

仓库中的 `examples/manuals` 与 `cases` 是为回归测试编写的合成语料，不代表真实第三方项目。它们用于证明标题翻译、章节移动、主题遗漏和基线过期等行为。`examples/manuals/*.capabilities.json` 同样是合成夹具，不对应任何真实产品清单。

JSON 能力清单适配器复用工具链自带的 `moonbitlang/core/json`（Apache-2.0，随 MoonBit 工具链分发），仓库内没有复制第三方 JSON 解析器源码；项目只实现主题覆盖审计所需的解析桥接。

`remote/` 包的远程文档抓取复用工具链自带的 `moonbitlang/core/async/http`（Apache-2.0，随 MoonBit 工具链分发），未引入第三方 HTTP 客户端；仓库内没有复制其传输实现。远程抓取只在进程内本地服务测试中实测，公网 TLS、重定向、认证与大响应分流不在当前实现内。

README 提及 `md-outline` 仅用于说明普通单文档目录工具与本项目“跨文档稳定身份和覆盖审计”的差异，不包含其代码或数据。

后续加入真实公开文档时，必须在本文件记录项目名称、来源链接、具体版本、许可证、使用文件范围及所回放的已知缺口；不明许可证或禁止再分发的内容不得提交仓库。

## 可选公开评估语料

`doocs/leetcode` 可在仓库外用于双语文件配对覆盖实验。本项目不收录其内容；使用者应从 <https://github.com/doocs/leetcode> 获取、固定被评估的 commit，并遵守该版本所声明的 CC BY-SA 4.0 条款。

`scripts/check_bilingual_corpus_test.py` 在临时目录创建的微型文件均为原创合成夹具，不复制 LeetCode 题面或上游题解。
