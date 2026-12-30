# 案例：用 moon-facet 治理三个真实仓库的能力声明

> 取证时间：2026-12-18（本机 Windows，`moon 0.1.20261207`，`moon-facet` 0.8.8）；复跑步骤于 2026-12-19 在 `moon-facet` 0.8.9 下实跑验证；topic ID 与 `CONFORMANCE.md` 行对照于 2026-12-19 在 `moon-facet` 0.8.10 按固定 commit 人工核对；三仓最新 tag 快照于 2026-12-30 在 `moon-facet` 0.8.11 下重跑（旧数字保留为历史）。
> 被治理的三个仓库是真实存在的 MoonBit 项目，不在本仓 CI 中，本流程**只读**，未修改它们的任何文件。

## 问题

三个仓各自用一份文档声明「哪些能力已支持、哪些还没做」：

- `moon-opcua-client`：`CONFORMANCE.md` §4.2–§4.6 与 §5 的表格，逐行标 `Supported` / `Partial` / `Out of scope`；
- `moon-mqtt`：`README.md` 的「能力概览」表，逐行标 `已支持` / `待补（M5.3）` / `永久不做`；
- `moon-power-flow`：`docs/SCOPE.md`，§3「已支持」13 行 + §5「后续里程碑」M1–M8。

人读这三份文档很难回答一个具体问题：**声明为「范围内」的条目里，到底有几项真的做完了？** 版本迭代几轮之后，更是没人能保证表格和代码还一致。这就是 moon-facet 要解决的问题。

## 三步

### 1. 把「声明」抽成两份 TSV

`docs/evidence/2026-12-16-cross-repo/extract.py` 只读扫描仓库目录（跳过 `.git` / `_build` / `.mooncakes` / `node_modules` / `target`），从**各仓自己的规范能力表**逐行原样抽出标题，生成 `required.tsv`（范围内应有的能力）与 `actual.tsv`（声明已完成的），并写下版本与 commit：

```sh
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "<moon-opcua-client 目录>" --rule opcua --out _build/cross-repo/moon-opcua-client
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "<moon-mqtt 目录>" --rule mqtt --out _build/cross-repo/moon-mqtt
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "<moon-power-flow 目录>" --rule power_flow --out _build/cross-repo/moon-power-flow
```

### 2. 跑 `inventory`，拿到缺口而不是一句「大概齐了」

```sh
moon run cmd/moon-facet --target native -- inventory _build/cross-repo/moon-opcua-client/required.tsv _build/cross-repo/moon-opcua-client/actual.tsv
```

### 3. 把结果锁成基线，让漂移变成 CI 红

`inventory` 的一次输出只是快照。要防止「下个版本悄悄把某条能力从 Supported 改成 Partial」，用 `lock` 生成 `facet.lock.json`，之后每次比较都带 `--baseline`，来源或必需标记变了就以退出码 3 报 `baseline-drift`；有 `missing` 以退出码 1 报。

```sh
moon run cmd/moon-facet --target native -- lock _build/cross-repo-repro/moon-opcua-client/required.tsv --out _build/cross-repo-repro/moon-opcua-client/facet.lock.json
moon run cmd/moon-facet --target native -- inventory _build/cross-repo-repro/moon-opcua-client/required.tsv _build/cross-repo-repro/moon-opcua-client/actual.tsv --baseline _build/cross-repo-repro/moon-opcua-client/facet.lock.json
```

## 结果（最新快照：2026-12-30 实跑）

| 仓库 | 版本 / commit | 源文档 | required | actual | 覆盖 | exit |
|---|---|---|---:|---:|---:|---:|
| `moon-opcua-client` | 0.11.0 / `1b23f82` | `CONFORMANCE.md` | 39 | 35 | 35/39（89.7%） | 1 |
| `moon-mqtt` | 0.7.15 / `ce02464` | `README.md` 能力概览 | 19 | 18 | 18/19（94.7%） | 1 |
| `moon-power-flow` | 0.6.11 / `6bc20fd` | `docs/SCOPE.md` | 23 | 15 | 15/23（65.2%） | 1 |

三个退出码都是 1，因为三份文档里确实还有没做完的条目——这不是工具误报，逐条对得上：

- **opcua 的 4 条**（原快照 5 条中的 Republish 已变 `Supported`）：`opcua-4-2-04`（Secure Conversation `C`/`F` 分块重组与 `A` 中止）、`opcua-4-3-07`（入站 SequenceNumber 严格序校验）、`opcua-4-5-15`（BrowseNext 分页）、`opcua-4-6-28`（通知序列号追踪：去重、陈旧、跳跃区间），均为 `CONFORMANCE.md` 自己标 `Partial` 的行。
- **mqtt 的 1 条**仍是「能力概览」里那行 `待补（M5.3）`（`mqtt-19`），内容就是它自己的「没做清单」；数字与 2026-12-18 相同（19/18）。
- **pf 的 8 条**仍是 `docs/SCOPE.md` §5 的 M1–M8 后续里程碑；0.6.11 的 §3「已支持」比 0.6.9 多一行 `pf-3-15`（IEEE 34 全模型，同时进入 required 与 actual，22/14 → 23/15），缺口数仍是 8。

### 历史快照（2026-12-18 实跑，原 commit 保留）

| 仓库 | 版本 / commit | 源文档 | required | actual | 覆盖 | exit |
|---|---|---|---:|---:|---:|---:|
| `moon-opcua-client` | 0.10.12 / `54c33fe` | `CONFORMANCE.md` | 37 | 32 | 32/37（86.5%） | 1 |
| `moon-mqtt` | 0.7.13 / `8150d70` | `README.md` 能力概览 | 19 | 18 | 18/19（94.7%） | 1 |
| `moon-power-flow` | 0.6.9 / `78010a1` | `docs/SCOPE.md` | 22 | 14 | 14/22（63.6%） | 1 |

历史快照当时说明三个退出码都是 1、opcua 5 条 `Partial`（`opcua-4-2-04` / `4-3-07` / `4-5-15` / `4-5-25` / `4-6-27`）、mqtt 1 条、pf 8 条；opcua 的 5 条原行对照见下节，历史快照可用原 commit `54c33fe` / `8150d70` / `78010a1` 与同一套 `extract.py` 规则重跑复现。

### opcua 的 topic ID 从哪来（与 `CONFORMANCE.md` 实际行对照）

`opcua-*` 这类 ID 不是仓库原文里的编号，而是 `docs/evidence/2026-12-16-cross-repo/extract.py` 的 `--rule opcua` 按规则生成的**位置型行标识**：

- 只看 `CONFORMANCE.md` 的 §4.2–§4.6 与 §5；表格行的状态列属于 `Supported` / `Partial` / `Out of scope` / `Planned` 时计数（`Out of scope` 计入序号但**不进入** `required` / `actual`）；
- `row_index` 是跨这些小节按文档顺序累计的全局 1 起序号（不是每小节重新开始）；topic ID 的格式是 `opcua-<小节号点换横线>-<row_index 补两位>`（例如 `opcua-4-5-15` 表示“文档顺序第 15 个计数行，位于 §4.5”，**不是**仓库的 §4.5.15 小节）；
- 行标题只做空白折叠，不改 ID。因此小节号改动、插入/删除行、移动行或调整表格顺序都会改变后续 ID（只改标题文字而不改节号/行序时 ID 不变）。这类位置型 ID 的漂移正是 `lock --baseline facet.lock.json` 要防的：旧 ID 会报 `missing`、新 ID 会报 `added`，不会被静默通过（source / required 元数据变化则按退出码 3 报 `baseline-drift`）。

以下 5 条 opcua 缺口的对照按案例固定 commit `54c33feb50f871ced3e6040b12086a5cf8394474` 的 `CONFORMANCE.md`（`git show 54c33feb:CONFORMANCE.md`）逐行人工核对；行号是该文件内的 1 起行号，外部仓后续新增行或改状态会使行号漂移：

| topic ID | `CONFORMANCE.md` 行（commit `54c33fe`） | 小节 | 行内能力标题（原文） | 状态 |
|---|---:|---|---|---|
| `opcua-4-2-04` | L108 | §4.2 传输与分帧（Part 6） | `Secure Conversation C/F 分块重组与 A 中止` | `Partial` |
| `opcua-4-3-07` | L116 | §4.3 SecureChannel（Part 4 / Part 6） | `入站 SequenceNumber 严格序校验` | `Partial` |
| `opcua-4-5-15` | L134 | §4.5 服务调用（Part 4） | `BrowseNext（TypeId 533/536）分页` | `Partial` |
| `opcua-4-5-25` | L144 | §4.5 服务调用（Part 4） | `Republish（TypeId 832/835）` | `Partial` |
| `opcua-4-6-27` | L151 | §4.6 可靠性与监督（Part 4 客户端侧编排） | `通知序列号追踪：去重、陈旧、跳跃区间` | `Partial` |

五条均已按上述 commit 的原文定位，无“未能定位”项。

#### 0.11.0（`1b23f82`）下的变化（2026-12-30 复核）

提取规则无需修正（仍是 §4.2–§4.6 与 §5、状态列四类计数、跨节全局行序号）；0.11.0 在 §4.5 新增 `TransferSubscriptions`（L149，`opcua-4-5-26`，Supported）、在 §4.6 新增 `断线恢复`（L161，`opcua-4-6-33`，Supported），并使后续位置型 ID 整体偏移。原 5 条 `Partial` 在 0.11.0 的实际情况如下（行号按 `git show 1b23f822:CONFORMANCE.md` 核对）：

| 能力（原文标题） | 原快照 `54c33fe` ID / 行 / 状态 | 0.11.0 `1b23f82` ID / 行 / 状态 | 变化 |
|---|---|---|---|
| Secure Conversation `C`/`F` 分块重组与 `A` 中止 | `opcua-4-2-04` / L108 / `Partial` | `opcua-4-2-04` / L112 / `Partial` | 仍 `Partial`（行号 +4），仍 missing |
| 入站 SequenceNumber 严格序校验 | `opcua-4-3-07` / L116 / `Partial` | `opcua-4-3-07` / L120 / `Partial` | 仍 `Partial`（行号 +4），仍 missing |
| BrowseNext（TypeId 533/536）分页 | `opcua-4-5-15` / L134 / `Partial` | `opcua-4-5-15` / L138 / `Partial` | 仍 `Partial`（行号 +4），仍 missing |
| Republish（TypeId 832/835） | `opcua-4-5-25` / L144 / `Partial` | `opcua-4-5-25` / L148 / `Supported` | **已变 `Supported`**，不再 missing |
| 通知序列号追踪：去重、陈旧、跳跃区间 | `opcua-4-6-27` / L151 / `Partial` | `opcua-4-6-28` / L156 / `Partial` | 仍 `Partial`，但 ID 从 `4-6-27` 漂移为 `4-6-28`（§4.5 新增行使全局行序号 +1）；0.11.0 的 `opcua-4-6-27` 现在指向 L155「退避重连策略：最大次数、指数退避、上限因子、可取消」（`Supported`） |

结论：0.11.0 下 opcua 缺口从 5 条降为 4 条（Republish 已升级为 `Supported`；其余 3 条原位仍为 `Partial`，通知序列号追踪仍为 `Partial` 但位置型 ID 已漂移）。所有状态与行号均按 `1b23f82` 的 `CONFORMANCE.md` 原文逐行核对；未把仍 `Partial` 的写成已覆盖。

反过来看也有意义：`moon-power-flow` 在 0.6.11 的 §3「已支持」新增了 `pf-3-15`（IEEE 34 全模型，required 22→23、actual 14→15），但 §5 的 M1–M8 8 个后续里程碑仍未被写进「已支持」——缺口仍是 8，工具不会自动把里程碑算成已完成。

## 为什么这算「被真实使用」

- 输入是三个独立仓库的**真实文档**，不是为演示编的语料；版本、commit、扫描文件数都记在 `meta.json` 里。
- 命令可复跑，任何人在本机按上面三步或 §如何复跑 都能得到同一张表。
- 三个仓的工作区未被写入：抽取只读，facet 只往 `_build/` 写临时 TSV。
- 缺口的判定来自各仓**自己的标注**，不是本工具猜的语义。

## 局限

- `extract.py` 的三套 `--rule` 是按这三个仓文档的表格结构写的，换一个仓要写新规则；这不是通用语义抽取。
- 只判定「声明 vs 声明」，不判定「声明 vs 代码」。`actual.tsv` 里写了什么，工具就信什么——所以它治理的是**文档一致性**，不是代码覆盖率。
- 三个仓不在本仓 CI 中，这张表是取证快照，不是持续门禁；要持续化，得把 `extract.py` 放进那三个仓自己的 CI。

## 如何复跑

本仓**不提供一键脚本**；复跑只需 `git`、`moon` 与 `python`，外部仓库只读，产物只写本仓 `_build/`。下列步骤已于 2026-12-30 在 `moon-facet` 0.8.11 下按最新 tag 实跑：三仓抽出的 `required` / `actual` 与最新表一致，三条 `inventory` 与三条带 `--baseline` 的 `inventory` 退出码均为 `1`。历史 2026-12-18 快照用旧 commit `54c33fe` / `8150d70` / `78010a1` 执行同一套命令即可复现。

### 1. 把三个外部仓库 checkout 到案例的 commit

在独立克隆或工作副本中检出（不要在别人的工作区里直接切分支），最新快照的 commit 如下（与 `_build/cross-repo-1230/*/meta.json` 记录一致）：

| 仓库 | 版本 | commit |
|---|---|---|
| `moon-opcua-client` | 0.11.0 | `1b23f822a2ceecb1cd4e3c86077ef7fb3a1d7f69` |
| `moon-mqtt` | 0.7.15 | `ce0246492ef02fc8c23aaa6ca53d826e9a76c328` |
| `moon-power-flow` | 0.6.11 | `6bc20fd7a3ba467728f11b65ff893109755d25a4` |

```sh
git -C "<moon-opcua-client 克隆>" checkout 1b23f822a2ceecb1cd4e3c86077ef7fb3a1d7f69
git -C "<moon-mqtt 克隆>" checkout ce0246492ef02fc8c23aaa6ca53d826e9a76c328
git -C "<moon-power-flow 克隆>" checkout 6bc20fd7a3ba467728f11b65ff893109755d25a4
# 确认三处 HEAD 与上表一致
git -C "<moon-opcua-client 克隆>" rev-parse HEAD
git -C "<moon-mqtt 克隆>" rev-parse HEAD
git -C "<moon-power-flow 克隆>" rev-parse HEAD
```

### 2. 用 `extract.py` 生成两份 TSV

在 `moon-facet` 仓库根目录执行（`extract.py` 只读扫描，跳过 `.git` / `_build` / `.mooncakes` / `node_modules` / `target`）：

```sh
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "<moon-opcua-client 克隆>" --rule opcua --out _build/cross-repo-repro/moon-opcua-client
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "<moon-mqtt 克隆>" --rule mqtt --out _build/cross-repo-repro/moon-mqtt
python docs/evidence/2026-12-16-cross-repo/extract.py --repo "<moon-power-flow 克隆>" --rule power_flow --out _build/cross-repo-repro/moon-power-flow
```

每步 stdout 是一行 `meta.json`（含 `version` / `commit` / `required` / `actual`）；最新快照复跑得到 `39/35`、`19/18`、`23/15`（历史快照为 `37/32`、`19/18`、`22/14`）。

### 3. 跑 `inventory` 与 `lock --baseline`，预期退出码 1

```sh
moon run cmd/moon-facet --target native -- inventory _build/cross-repo-repro/moon-opcua-client/required.tsv _build/cross-repo-repro/moon-opcua-client/actual.tsv
moon run cmd/moon-facet --target native -- inventory _build/cross-repo-repro/moon-mqtt/required.tsv _build/cross-repo-repro/moon-mqtt/actual.tsv
moon run cmd/moon-facet --target native -- inventory _build/cross-repo-repro/moon-power-flow/required.tsv _build/cross-repo-repro/moon-power-flow/actual.tsv

moon run cmd/moon-facet --target native -- lock _build/cross-repo-repro/moon-opcua-client/required.tsv --out _build/cross-repo-repro/moon-opcua-client/facet.lock.json
moon run cmd/moon-facet --target native -- inventory _build/cross-repo-repro/moon-opcua-client/required.tsv _build/cross-repo-repro/moon-opcua-client/actual.tsv --baseline _build/cross-repo-repro/moon-opcua-client/facet.lock.json
```

（后两条的 `--out` / `--baseline` 路径换成 `moon-mqtt`、`moon-power-flow` 即可；三个仓的 `lock` 退出码都是 `0`，最新快照分别写出 `39` / `19` / `23` 个 topic 的 `facet.lock.json`。）

**预期退出码是 `1`，有缺口才是正常结果**：最新快照的三条 `inventory` 分别输出 `35/39 topics covered`、`18/19 topics covered`、`15/23 topics covered` 并列出 missing；三条带 `--baseline facet.lock.json` 的 `inventory` 分别输出 `missing (4)`、`missing (1)`、`missing (8)` 且 `baseline-drift (0)`，退出码同样为 `1`。不要为了得到 `0` 去修改任何外部仓库的文档。

## 复跑所需的取证记录

最新快照（2026-12-30）三次 `inventory` 的原始 stdout 与元数据放在 `_build/cross-repo-1230/`，历史快照（2026-12-18）在 `_build/cross-repo-1218/` 与 `_build/cross-repo-repro/`（均本地生成，不入库）；2026-12-16 那轮的入库版本在 `docs/evidence/2026-12-16-cross-repo/`，含 `01`–`03` 原始输出、`04-summary.md` 对比表与 `extract.py`。
