# 跨仓真实外部基线证据（2026-12-17）

**外部基线：三个真实仓库，非自造语料；这些仓不在本仓 CI 中，取证时间与版本号在此。**

- **取证时间**：2026-12-17
- **本仓版本**：moon-facet 0.6.3（`ca67302`）
- **外部仓库与版本**：
  - `E:\future\yhb\03-竞赛\MoonBit-Hackathon\2026-12\moon-opcua-client`：`0.8.0`，commit `d5ff17488afa6203cd8e360f9069ac48aa10cae6`
  - `E:\future\yhb\03-竞赛\MoonBit-Hackathon\2026-10\moon-mqtt`：`0.7.3`，commit `506f3e096ea8518fb0a52b61c919410a2e088727`
  - `E:\future\yhb\03-竞赛\MoonBit-Hackathon\2026-11\moon-power-flow`：`0.5.0`，commit `39bd37decb7e740a6524bfa0037e90ef7ae45cc4`
- **用途**：补季度「生态增量」里的「外部基线」证据，验证本仓 CLI 对三个真实 MoonBit 仓库文档中的能力清单运行 `inventory` 的结果；不用于本仓 CI，也未修改任何外部仓库文件。
- **产物**：
  - `extract.py`：只读扫描外部仓库目录并从其规范能力表逐行抽取真实能力标题，生成两份 TSV 输入（含扫描文件数、Markdown 数、行数、版本与 commit 元数据）。
  - `01-moon-opcua-client.txt`、`02-moon-mqtt.txt`、`03-moon-power-flow.txt`：三次 `moon-facet inventory` 的原样 stdout（退出码均为 1）。
  - `04-summary.md`：对比表（仓库 / 扫描文件数 / capability 命中 / 缺口类别 / exit 码）与完整命令。
- **扫描文件数口径**：`extract.py` 遍历仓库目录（排除 `.git`、`_build`、`.mooncakes`、`node_modules`、`target`）统计全部文件与 `.md` 文件；能力标题只从各仓规范能力表按原文抽取，ID 为行标识，不是手写能力条目。
- **复跑**：见 `04-summary.md`「实际命令」；需要 Windows 上可用的 `python` 与 `moon`。本仓 CI 不运行这里的外部仓库命令。
