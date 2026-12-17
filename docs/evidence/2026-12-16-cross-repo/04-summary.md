# 跨仓真实外部基线对照（2026-12-16）

> 外部基线：三个真实仓库，非自造语料；这些仓不在本仓 CI 中，取证时间与版本号在此。
>
> 取证时间：2026-12-16；本仓被测 CLI：`moon-facet` 0.6.3（`ca67302`）。
> 外部仓库版本：`moon-opcua-client` 0.8.0（`d5ff17488afa6203cd8e360f9069ac48aa10cae6`）、`moon-mqtt` 0.7.3（`506f3e096ea8518fb0a52b61c919410a2e088727`）、`moon-power-flow` 0.5.0（`39bd37decb7e740a6524bfa0037e90ef7ae45cc4`）。

## 对比表

| 仓库 | 扫描文件数 | capability 命中 | 缺口类别 | exit 码 |
| --- | --- | --- | --- | --- |
| moon-opcua-client 0.8.0 | 209（Markdown 30，3,165 行） | 30/34（88.2%） | missing 4（CONFORMANCE 标 `Partial` 的行）；orphan 0；duplicate 0 | 1 |
| moon-mqtt 0.7.3 | 248（Markdown 28，3,830 行） | 10/11（90.9%） | missing 1（`待补（M5.3）` 行）；orphan 0；duplicate 0 | 1 |
| moon-power-flow 0.5.0 | 222（Markdown 12，2,775 行） | 13/21（61.9%） | missing 8（`docs/SCOPE.md` §5 的 M1–M8 后续里程碑）；orphan 0；duplicate 0 | 1 |

## 输入口径（真实仓库原文，未修改任何外部仓库）

三个外部仓库都没有 `moon-facet` 原生的 `{#topic-id}` Markdown 标注、TSV 或 JSON 能力清单，且本次不得修改它们。因此由本目录的 `extract.py` 只读扫描仓库目录（排除 `.git` / `_build` / `.mooncakes` / `node_modules` / `target`），再从每个仓库**自己的规范能力表**逐行原样抽出能力标题，生成 `required.tsv` / `actual.tsv`（ID 只是稳定的行标识，title 为原文）：

- `moon-opcua-client`：`CONFORMANCE.md` §4.2–§4.6 与 §5 表格。`required` = 状态为 `Supported` 或 `Partial` 的范围内能力（`Out of scope` 永久非目标排除）；`actual` = 状态为 `Supported` 的行。因此 4 条 `Partial` 记作 missing。
- `moon-mqtt`：`README.md` 「能力概览」表。`required` = `已支持` + `待补` 行（`永久不做` 排除）；`actual` = `已支持` 行。因此 1 条 `待补（M5.3）` 行记作 missing。
- `moon-power-flow`：`docs/SCOPE.md`。`required` = §3「已支持」13 行 + §5「后续里程碑」M1–M8 8 项（§6「永久非目标」排除）；`actual` = §3「已支持」13 行。因此 8 条后续里程碑记作 missing。

抽取与扫描只在 `_build/cross-repo/` 下生成临时输入；外部仓库工作区未被本流程写入（仅只读访问）。产生的三份 CLI 原始输出见 `01-moon-opcua-client.txt`、`02-moon-mqtt.txt`、`03-moon-power-flow.txt`；`--json` / `--sarif` 也在同一批真实输入上验证可解析（无崩溃），未见本工具误报/漏报/崩溃，故不升 0.6.4。

## 实际命令

先在仓库根目录生成真实输入（`extract.py` 只读外部仓库）：

```sh
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "E:\future\yhb\03-竞赛\MoonBit-Hackathon\2026-12\moon-opcua-client" --rule opcua --out _build/cross-repo/moon-opcua-client
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "E:\future\yhb\03-竞赛\MoonBit-Hackathon\2026-10\moon-mqtt" --rule mqtt --out _build/cross-repo/moon-mqtt
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "E:\future\yhb\03-竞赛\MoonBit-Hackathon\2026-11\moon-power-flow" --rule power_flow --out _build/cross-repo/moon-power-flow
```

再对三个真实仓库目录对应的能力清单运行本仓 CLI：

```sh
moon run cmd/moon-facet --target native -- inventory _build/cross-repo/moon-opcua-client/required.tsv _build/cross-repo/moon-opcua-client/actual.tsv
moon run cmd/moon-facet --target native -- inventory _build/cross-repo/moon-mqtt/required.tsv _build/cross-repo/moon-mqtt/actual.tsv
moon run cmd/moon-facet --target native -- inventory _build/cross-repo/moon-power-flow/required.tsv _build/cross-repo/moon-power-flow/actual.tsv
```

三个命令的退出码均为 `1`（如实记录；缺口来自各外部仓库自己文档里的 `Partial` / `待补` / `后续里程碑`，没有为了得到 0 去修改任何外部仓库）。
