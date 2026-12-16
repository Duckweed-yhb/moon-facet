# 跨版本能力演进证据（2026-12-18）

**三个真实外部仓库的两个 tag 版本对；读的是 git 版本快照，外部仓工作区未被本脚本改动。**

- **取证时间**：2026-12-18
- **本仓版本**：moon-facet `0.7.0`（本地提交，待维护者发布并推 tag/Release）
- **复跑命令**（在 `2026-12/moon-facet` 下）：

```sh
python scripts/check_capability_evolution.py \
  --out docs/evidence/2026-12-18-capability-evolution
```

脚本退出码 `0`：三组默认目标全部完成（其中两组按预期产生能力差异，CLI 的 comparison/diff/trend/SARIF 退出码为 `1`；一组无能力差异，全部退出码 `0`）。脚本只调用 `git -C <repo> show <tag>:<doc>` 与 `git -C <repo> rev-parse <tag>^{commit}` 读取 git 对象，不 checkout、不写入外部仓；每组的旧/新能力清单由快照原文抽取，稳定 ID 为标题的 SHA-1 前 12 位加前缀（`opcua-` / `mqtt-` / `pf-`），排序后写入 `old.json` / `new.json`。

## 命令与产物口径

每组依次运行（cwd 为 `2026-12/moon-facet`，路径见各自 `meta.json`）：

```sh
moon run cmd/moon-facet --target native -- inventory <old.json> <old.json> --json     # baseline.old.json
moon run cmd/moon-facet --target native -- inventory <new.json> <new.json> --json     # baseline.new.json
moon run cmd/moon-facet --target native -- inventory <old.json> <new.json> --json     # comparison.json
moon run cmd/moon-facet --target native -- diff <old.json> <old.json> <new.json> --json  # diff.json
moon run cmd/moon-facet --target native -- trend <old.json> <old.json> <new.json> --json # trend.json
moon run cmd/moon-facet --target native -- inventory <old.json> <new.json> --sarif    # evolution.sarif
```

- `old.json` 是旧 tag 能力清单，`new.json` 是新 tag 能力清单；跨版本比较以旧清单为必需、新清单为目标，因此**新增能力**表现为相对旧基线的 `orphan`，**移除能力**表现为 `missing`，`diff` 另给 `new` / `resolved` / `still_open` 生命周期分类。
- 每组目录包含：`old.json`、`new.json`、`baseline.old.json`、`baseline.new.json`、`comparison.json`、`diff.json`、`trend.json`、`evolution.sarif`、`meta.json`。`meta.json` 记录仓库、文档、抽取规则、两版 tag / commit / version / 能力数 / 快照 SHA-256，以及六条 CLI 命令的完整 argv 与退出码。
- 抽取规则（全部只读对应版本的能力表）：`opcua` 取 `CONFORMANCE.md` §4.2–§4.6 与 §5 中状态为 `Supported` / `Partial` 的表行（`Out of scope` 排除）；`mqtt5_coverage` 取 `docs/MQTT5_COVERAGE.md` 表格中状态以 `已支持` / `部分支持` 开头的行（`未支持` 排除）；`power_flow_scope` 取 `docs/SCOPE.md` §3「已支持」编号表行。

## 结果总表

| 仓库 | 能力文档 | 旧 tag / commit / 版本 | 旧版能力数 | 新 tag / commit / 版本 | 新版能力数 | baseline.old | baseline.new | comparison | diff | trend | SARIF |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| moon-opcua-client | `CONFORMANCE.md` | `v0.8.0` / `a2d88a7534039b1da0bd8caaec11b2be28a47bd1` / `0.8.0` | 34 | `v0.9.0` / `8f393f95ec11d5886e077debbc697beecd1fdc1a` / `0.9.0` | 35 | exit 0 | exit 0 | exit 1 | exit 1 | exit 1 | exit 1 |
| moon-mqtt | `docs/MQTT5_COVERAGE.md` | `v0.7.3` / `506f3e096ea8518fb0a52b61c919410a2e088727` / `0.7.3` | 5 | `v0.7.4` / `ee18572c548afd74251560a85f66d8fa0694b4d4` / `0.7.4` | 6 | exit 0 | exit 0 | exit 1 | exit 1 | exit 1 | exit 1 |
| moon-power-flow | `docs/SCOPE.md` | `v0.5.0` / `ea9ad10170dc25b7f7b54c12f977beea3f695b9d` / `0.5.0` | 13 | `v0.6.0` / `49391261903d440db7323f7b250036fe27a4a5a3` / `0.6.0` | 13 | exit 0 | exit 0 | exit 0 | exit 0 | exit 0 | exit 0 |

## 1. moon-opcua-client：`v0.8.0` → `v0.9.0`

- 能力数 `34 → 35`；新增 1 项：`CreateMonitoredItems DataChangeFilter（MonitoringFilter id 724，绝对/百分比死区）`（topic `opcua-83aa1d6deca1`，旧文档无此行，新文档 §4.5 状态 `Partial`）。
- `comparison.json`：`required=34, covered=34, clean=false`，1 条 `orphan`。
- `diff.json`：`previous 34/34 -> current 34/34`，`covered_delta=0`，`open=true`，1 条 `{state:"new", kind:"orphan"}`。
- `trend.json`：`required=34`，两次发布 34 项旧能力 `present=[true,true]`，`clean=false`（新版 release 携带 1 条 orphan）；新增的第 35 项不在旧必需清单内，按 trend 口径不单列条目。
- `evolution.sarif`：SARIF 2.1.0，1 条结果 `ruleId=orphan`、`properties.topic_id=opcua-83aa1d6deca1`。
- 快照 SHA-256：旧 `6865763914d1adc6a9cfafc2a796533623fef50a51c5688d5746d72f098577eb`，新 `976e77cf9f5bd7469401a9fe06a873ec1d22c4acb1c9e9713ec6800e0c5e9d50`。

## 2. moon-mqtt：`v0.7.3` → `v0.7.4`

- 能力数 `5 → 6`；新增 1 项：`Subscription Options（No Local / Retain As Published / Retain Handling）`（topic `mqtt-49bd8e70466b`）；该行在 `v0.7.3` 状态为 `未支持`，`v0.7.4` 变为 `已支持（0.7.4，M5.3 第二段）`。
- `comparison.json`：`required=5, covered=5, clean=false`，1 条 `orphan`。
- `diff.json`：`previous 5/5 -> current 5/5`，`covered_delta=0`，`open=true`，1 条 `{state:"new", kind:"orphan"}`。
- `trend.json`：`required=5`，两次发布 5 项旧能力 `present=[true,true]`，`clean=false`。
- `evolution.sarif`：SARIF 2.1.0，1 条结果 `ruleId=orphan`、`properties.topic_id=mqtt-49bd8e70466b`。
- 快照 SHA-256：旧 `c3dcf9abd64347e7deb4be4fa9b1643fc650fccaf538bc7eccc485aa2e3be351`，新 `e3c4fbb10875c49b029d3cc5b72d3668a962d7284cb9a2b2c45e638337041c47`。

## 3. moon-power-flow：`v0.5.0` → `v0.6.0`（该版本对无能力差异）

- 能力数 `13 → 13`；**该版本对无能力差异**：`comparison.json` 为 `required=13, covered=13, clean=true, issues=[]`，`diff.json` 为 `previous 13/13 -> current 13/13, covered_delta=0, open=false, entries=[]`，`trend.json` 为两次发布均 13/13、所有条目 `present=[true,true]`，`evolution.sarif` 的 `results` 为空，四条命令退出码均 `0`。没有构造差异。
- 两版并排（`old.json` 与 `new.json` 条目逐项相同，顺序按 topic ID）：

| topic ID | 能力（原文标题） | v0.5.0 | v0.6.0 |
| --- | --- | --- | --- |
| `pf-4d392087b108` | 批量负荷曲线 / 节点级快照 / 风险摘要 | 有 | 有 |
| `pf-50ba29e5412a` | 三算例同输入同解对照（IEEE 33 / CIGRE MV / Kerber） | 有 | 有 |
| `pf-5403daa751da` | 三角（线电压）负荷 | 有 | 有 |
| `pf-5865991698f1` | 调压器 LDC 控制律（PT/CT 折算、R+jX 补偿、分相独立闭环、控制拍延时 / 最小间隔 / 双向） | 有 | 有 |
| `pf-5ee084e52634` | 变压器变比 / 相移 / 跨电压基准（`ZoneBase`、`TxNameplate`、逐绕组 %R 求和） | 有 | 有 |
| `pf-6aad25e90622` | 固定档位调压器支路（星形 / 三角两组剖面） | 有 | 有 |
| `pf-6cf46d3d072b` | 对称分量 / VUF / 越限与风险汇总指标 | 有 | 有 |
| `pf-9f4a0a9a49cd` | 三相不平衡前推回代求解（3×3 相间互阻抗、逐相状态、缺相传播） | 有 | 有 |
| `pf-a90daadb5550` | 网络模型与结果 JSON/CSV 编解码（含 `y_shunt` / `s_delta` / 逐相变比 / provenance） | 有 | 有 |
| `pf-bd166d69fa6e` | 逐支路逐相 N-1 开相筛查 | 有 | 有 |
| `pf-d6c50c3803e0` | 规模与内存基准（不是性能承诺） | 有 | 有 |
| `pf-dba82e281dae` | 节点并联电容（三相对地导纳） | 有 | 有 |
| `pf-e55aac839797` | 线路对地电容（pi 半充电并入两端母线） | 有 | 有 |

- 快照 SHA-256：旧 `b792ddc2a3cf1677e178089258ce01eeb1333fd9b59a0d6729f6102ea7303f77`，新 `4100e077bfe3e43092388b72e751779dbbced6edce0b2e105151cea0bb202a47`。

## 边界与说明

- 本证据只读外部仓库的 git 版本快照（`git show <tag>:<path>`）；取证时仅用 `git rev-parse` 校验 tag 指向的 commit 与脚本默认表一致，未对任何外部仓执行 checkout 或写入。
- 跨版本能力演进按稳定 ID 集合与 `moon-facet` 的生命周期/趋势内核判定；不判断能力语义等价或版本号大小，也不对正文语义做推断。
- 本仓在这三组真实版本对上未发现误报、漏报、崩溃或 JSON 字段不一致；`scripts/check_capability_evolution.py` 在外部仓库路径不存在时打印 `SKIP` 并退出码 `0`。
