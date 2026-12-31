# 本期贡献与验证（moon-facet）

> 维护与贡献约定见 [CONTRIBUTING.md](./CONTRIBUTING.md)（改了规则、输出或 SARIF 前先看它）。

一页读完：这个项目本期做了什么、怎么验证、边界在哪。数字均为本机实测，随源码更新重记。

## 赛前基线

0.3.0 已发布版具备：`markdown` / `inventory` / `collection` / `diff` 四个子命令、三种退出码（0 干净 / 1 有问题 / 2 用法或输入错误或基线过期）、SARIF 2.1.0 输出、多文档集合覆盖率聚合、基线抑制与过期基线拒绝、版本生命周期与并排趋势；适配器覆盖 OpenAPI 3.0/3.1 与 AsyncAPI 2.x 的可读子集、CLI `--help` 快照、双语语料目录（覆盖率口径见 `README.md` §支持的规范与其边界）；本地 `$ref` 解析支持同文档片段与相对路径跨文件引用。

此后 0.3.1 补入 `remote/` 远程预取层（超时、字节上限、非 2xx / 非法 JSON / 不可达降级、最小重定向跟随、分块边读边判），0.3.2 补入 `fetch_json_public` 公网字面地址策略与 RFC 6901 空成员名语义修复。到 0.3.2 为止，远程侧的防线只看 URL 文本：域名解析到私网地址时照样放行，DNS 重绑定的时间窗仍然开着。

## 本期新增（0.4.0，按公开能力列）

1. **解析后地址固定，闭合 DNS 重绑定窗口**：`pinned_tunnel` 用 `@socket.Addr::resolve` 解析一次，对**解析结果本身**跑公网地址策略，再直连这个已校验的 IP 字面量，不再发生第二次解析——校验过的地址就是连上的地址。被拒的解析结果抛 `PrivateAddressError`，抓取层归 `remote-private-address`，与普通传输失败区分。新增 `fetch_json_pinned` / `fetch_text_pinned` 两个入口。
2. **不牺牲证书校验**：实现走 core 的 `Proxy::custom_tunnel` 接缝，`@http` 在 passthrough 连接之上仍按 URL 原主机名叠 TLS，SNI 与证书主机名校验不变，固定的 IP 只是传输目的地。全程未用 `NoVerification`。
3. **重定向策略显式可选**：新增 `RedirectPolicy::{Follow, NoFollow}` 与 `redirects~` 参数。`NoFollow` 下任何 3xx 直接记 `remote-bad-status`，连 `Location` 都不读；`Follow` 保持既有 3 跳上限、环检测、整链共享超时与分块上限。
4. **传输策略可注入**：`fetch_text_with_dialer(url, dialer~)` 把连接工厂开放给调用方，`pinned_tunnel` 就是随包提供的那个；重绑定形状对照实验正是用它做的。
5. **CLI 远程输入开关，默认零网络访问**：`--remote` 才抓取，默认给 `http(s)` 输入路径直接退出码 2 拒绝；`--no-follow` 只在 `--remote` 下有效。远程输入格式推断只看 URL 路径后缀，query 与 fragment 不参与。`scripts/check_cli.py` 增不联网的远程门禁验收段，随 CI `demo` job 执行。
6. **7 条针对性单测**（native / wasm 门控）：解析后 IPv4/IPv6 公网判定（含 `::ffff:127.0.0.1` 按内嵌 IPv4 判定）、`pinned_tunnel` 对 `localhost` 抛错、同一 URL 下普通拨号器成功而固定拨号器被拒的对照、重定向目标重新判定、`NoFollow` 与 `Follow` 分支。
7. **受控证书端点跑齐三后端**：补齐此前 wasm / js 未跑同一套本地端点的缺口，并纠正一处假设——本机 wasm 的 TLS 错误文本是 `SChannel status 0x80090325`，不是此前文档假设的 OpenSSL 后端。

## 验证命令与实测数字

```
moon fmt --check                       # 无改动
moon check --target <t> --deny-warn    # native/js/wasm/wasm-gc 四目标全通过
moon test --target native              # 103/103（基线 96，+7）
moon test --target js                  # 78/78（地址固定用例不编 js）
moon test --target wasm                # 94/94（基线 87，+7）
moon test --target wasm-gc             # 72/72（不含 remote/ 包）
python scripts/check_cli.py            # exit 0，clean=0 / gap=1 / input & stale-baseline=2，JSON 与 SARIF verified，remote opt-in gate verified
python scripts/check_bilingual_corpus_test.py   # bilingual corpus adapter: ok
python scripts/check_release.py        # release metadata synchronized at 0.4.0
```

（以上是 0.4.0 发版时那一轮的数字，保留作为历史记录；本轮复测的四后端数字见文末「本轮补强」。）

脚本耗时（Windows，本机 2026-12-09，热树）：`check_cli.py` 3.58 s、`check_bilingual_corpus_test.py` 0.67 s、`check_release.py` 0.16 s，三项合计 4.4 s。本轮未重新计时四后端完整测试的墙钟耗时，不沿用早先批次的秒数。

公网与本地端点实测（探针 `examples/remote-probe`，CI 不执行）：

- **地址固定**：jsonplaceholder `OK` 66 字符；`http://api.github.com` `OK` 2262 字符（1 跳，两跳各自固定）；`NoFollow` 归 `remote-bad-status` HTTP 301；`https://localhost:18441/ok` 归 `remote-private-address`。
- **重绑定形状对照**：关掉字面门后，`fetch_text_with_dialer("http://localhost:18080/ok", dialer=pinned_tunnel)` 归 `remote-private-address: localhost resolved to 127.0.0.1`，而同一服务在 `fetch_json` 下取到 200（37 字符）——拦的是解析结果，不是 URL 文本。
- **受控证书**：native 与 wasm 的 A 组 4/4 链不受信、B 组正确证书 200/42 字节且自签根 / 主机名不符 / 过期三项分别被拒；js 四个端点全部失败关闭（`JsError: "TypeError: fetch failed"`），正向对照不可执行。
- **CLI 公网正向**：`--remote` 抓两个 raw.githubusercontent TSV，`required=3, covered=2`（缺 `export`），退出码 1，与本地文件结果一致；连续 3 次稳定成功。

14 MB 规范的解析耗时另有分后端单列表（`参赛资料/公开语料评估-github-rest-versions.md`），数据为 2026-12-08 批次：native 探针 5 次采样 2447—3040 ms，min/median/mean/max 全列；不与上面的门禁耗时口径混列。本轮未复测该项。

## 一处过程说明

固定单地址会放弃 `Tcp::connect_to_host` 的 Happy-Eyeballs 回退，这不是推测而是实测到的代价：CLI `--remote` 曾连续 3 次超时，一次性探针查明该域名 4 个 IPv6 中有 2 个 6 秒不可达、4 个 A 记录全部连通（84–1108 ms）。据此把解析偏好改为 `FavorV4`（无 A 记录时仍回落 IPv6），并明确「首选地址不可达就超时，不改连未校验地址」。该探针按约定删除，仓库不保留一次性调试入口。

## 未覆盖边界

- **js 后端没有地址固定入口**：core 的 js 后端把整次交换交给宿主运行时，`@socket` 在 js 上没有类型，`ClientConnection` 也没有 `enter_passthrough_mode`。因此 `pinned_tunnel` / `fetch_json_pinned` / `fetch_text_pinned` 在 js 上**编译期缺失**，不是降级成只查字面量的假防护。js 的受控证书正向对照同样不可执行：core 把 `trust` 参数标注为 JS 后端不支持，无法注入测试 CA。
- **认证头与代理**：Bearer / Cookie 已在 0.5.0 落地（凭据只发同源跳）；自定义信任根有 `fetch_json_trusted` / `fetch_text_with_transport(trust=…)`；HTTP 代理入口是 `fetch_json_via_proxy` / `fetch_text_with_transport(proxy=…)`。仍未覆盖：CLI 没有 `--proxy` / `--cacert`，经代理时 DNS 重绑定不闭环，代理自身地址不受本包策略约束。
- **传输波动**：公网 10.32 MiB 大响应在 wasm 上连续两次命中 `remote-oversized`（2275 / 2789 ms），native 与 js 本轮分别被 `remote-unreachable`（19455 ms）与 `remote-timeout`（30 s）先截断，属改动前既有波动。响应体驻留内存的隔离测量已由 `scripts/measure_memory.py` 给出（0.5.0，见下）。
- **js 后端的文件 IO**：14 MB 级语料无法在 js 目标读入。固化原因：`moonbitlang/core/async/fs` 的读取 FFI 只条件编译到 native 与 wasm，js 目标编译报 `Value read_text not found in package fs`，规范文件无法从宿主读进内存；不是内存受限或耗时不可接受。js 仅在内存测试套件里跑同一纯计算内核，小样本可比、大文件不可比。
- **语义级一致性**：双语语料适配器只做文件发现与配对，不判断正文语义是否等价；文件名配对不等于内容翻译正确。
- **适配器覆盖面**：只做 OpenAPI / AsyncAPI / `--help` 快照 / 双语目录四类；YAML 与 JSON 走同一形状分派（0.5.0）；参数/字段级由 `--spec-depth schema` 覆盖到顶层字段，但不做类型与必填的等价判断；protobuf、GraphQL SDL 等未接入。OpenAPI / AsyncAPI 只读可读子集，不给全局「支持度」百分比：口径、分子分母与缺口去向见 `README.md` §支持的规范与其边界 与 `docs/规范覆盖缺口.md`；SARIF 只是诊断结果的输出格式，不是符合性认定。
- **测试计数差异**：全部来自该后端编译不到因而不存在的测试项，不是同一用例得到不同结果。逐类：纯计算内核 81 项在四后端同名同序；`remote/` 在 native / wasm 28 项、js 8 项、wasm-gc 0 项（包 `supported_targets = "native+wasm+js"`，js 只保留不开连接的策略与校验用例）；`cmd/moon-facet` 15 项仅在 native（包 `supported_targets = "native"`）。合计 native 124 / js 89 / wasm 109 / wasm-gc 81（2026-12-14 实测），复现方式与表格见 `README.md` §验证。

## 本轮补强（0.5.0 的内容，数字均为本机 2026-12-11 实测）

1. **端到端语料与一条命令复现**（`python scripts/check_e2e_corpus.py`，退出码 0）：14 项能力的中英文手册标题全部翻译、章节顺序与层级不同，比较仍然干净；0.5 版删掉 `restore-point` 后点名报告；中文 TSV 对 YAML 规范 6/6 干净；规范删掉一个 operation 后点名报告。同一行为在 `cmd/moon-facet` 的 native 测试里兜底。
2. **YAML 输入走同一条归一化管线**：YAML → `@json.Json` → 与 JSON 同一个形状分派，未新开旁路；锚点/别名、标签、多文档、重复键等不支持的语法失败关闭。
3. **远程三项**：认证头（Bearer / Cookie，只发同源跳）、自定义信任根、HTTP 代理入口；三者共用一份超时、字节上限、重定向与 `remote-*` 分类实现。安全边界如实写入 README：经代理时 DNS 重绑定不闭环，代理自身地址不受本包策略约束，js 无代理与信任根入口。
4. **响应体驻留内存隔离测量**：接受 16 MiB → 峰值 71.39 MiB（256 KiB/1 MiB/4 MiB 分别为 8.36/11.38/23.39 MiB，基线 8.0–8.6 MiB）；上限 1 MiB 而对端仍要发 64 MiB 时 → 8.86 MiB。
5. **产物与测试数**：native 116 / js 85 / wasm 105 / wasm-gc 77；wasm 最大产物 2,271,448 B（release 621,985 B），wasm-gc 最大 507,351 B（2026-12-12 重测）。README 的产物表由 `python scripts/measure_sizes.py` 生成；仓内不存在约 14 MB 的编译产物，`14 MB` 一律指 GitHub REST 规范语料。

## 第九轮（2026-12-12，对齐与补强；数字为本机实测）

1. **ROADMAP 与代码对齐**：删掉各轮已完成的「未执行」条目，改成当前状态总表 + 历史未执行项归属表，每条带证据与剩余缺口。
2. **参数/字段级能力 `--spec-depth schema`**：操作之上再产出参数、请求体顶层字段、响应与响应顶层字段的能力项，仍以能力 ID 输出；ID 不含类型（类型变化不是能力消失）。`examples/specs/` 夹具 v0.4 → v0.5 在 Schema 深度报 `14/16`，Operations 深度仍是 `3/3`。
3. **多文件规范目录 `--ref-dir`**：目录内 JSON/YAML 一次读入（上限 4096），相对 `$ref` 查表解析，越界引用仍失败关闭。
4. **可复用 14 MB 探针 `examples/spec-probe`**：两版 GitHub REST 归档均 1288 操作 / 10943 与 10939 处引用全解析 / 0 失败；native 1800–1913 ms、wasm 1278–1635 ms。wasm-gc 阻塞于 core 缺宿主 IO（`read_text` 不存在），原因已写入文档。
5. **端到端语料加第 5 段**：JSON 能力清单对 TSV `14/14` 干净。
6. **四后端**：native 120 / js 85 / wasm 105 / wasm-gc 77，全部通过。

未做，并在文档里写明原因：wasm-gc 的 14 MB 复测（core 缺 wasm-gc 宿主 IO）、类型/必填等价判断（会把工具变成 OpenAPI diff）、「代理 + 地址固定」叠加（socket 由代理打开）、CLI 的 `--proxy` / `--cacert`。（wasm-gc 的 14 MB 真实文件复测改为合成同规模文档，出口与边界见第十轮；0.5.0 的注册表发布与 GitHub Release 已于 2026-12-13 由维护者完成。）

未做，并在文档里写明原因：代理与地址固定的叠加（socket 由代理打开，结构上无处落地）、js 后端的代理与信任根入口（core 不支持）、CLI 的 `--proxy` / `--cacert`（仓内没有能在 CI 里跑的对应验收，故不开放）。
## 第十轮（2026-12-13，0.5.0 之后的补强；数字为本机实测）

1. **CI `demo` 失败修复**：`join_relative` 不再丢掉 POSIX 绝对路径的根（`/home/runner/...` 下的 `./schemas/common.json` 以前拼成 `home/...`，Linux 上永不命中）；加三条回归断言。`forward_slashes` 同时合并连续斜杠。`audit/ref_resolve.mbt`、`audit/audit_test.mbt`。
2. **wasm-gc 的 14 MB 出口**：`examples/spec-probe --synthetic <chars>` 用内存生成的同规模文档跑同一管线，`supported_targets` 覆盖 native+wasm+wasm-gc；真实归档在 wasm-gc 仍读不进（core `async/fs`、`async/stdio` 只编 native/wasm），边界写明而不冒充。合成 14,406,342 字符：2555 主题 / 2555 引用全解析 / 0 失败，中位 native 2263 ms、wasm 1474 ms、wasm-gc 486 ms。
3. **真实规范的参数级覆盖**：OAI Petstore 固定 commit `e2a7747`，schema 深度下 expanded 自比 26/26、petstore 自比 23/23、expanded → petstore 12/26（缺 14、孤立 11），操作级 2/4。比例与口径只在 `README.md` §支持的规范与其边界 定义一次，逐条缺口与成因见 `docs/规范覆盖缺口.md`；语料不入库。
4. **SARIF 接 code scanning**：`.github/workflows/code-scanning.yml` + `scripts/check_sarif_report.py`（本机 exit 0，1 条结果 `missing:restore-point`，780 字符）；本仓 2026-12-13 推送实跑 `capability-sarif` 27 s 成功（run `49110813037`），同提交 CI 五个作业全绿（run `49110813018`）。SARIF 只是本库诊断结果的输出格式，能上传 Code Scanning 查看，不是对任何规范的符合性认定。
5. **端到端语料七段**：新增 AsyncAPI 2.6 三版；`python scripts/check_e2e_corpus.py` 退出码 0，第 6、7 段为 4/4 干净与 3/4 点名 `subscribe-orders-settled`。
6. **性能与峰值内存**：`scripts/measure_spec_perf.py`（机器信息 + 5 样本）。两版真实归档 native 1334 / 1336 ms / 107.1 / 106.9 MiB、wasm 972 / 991 ms / 15.7 MiB；合成 native 2263 ms / 68.6 MiB、wasm-gc 486 ms / 16.3 MiB。
7. **四后端**：native 122 / js 87 / wasm 107 / wasm-gc 79，全部通过；`moon fmt --check` 与四目标 `check --deny-warn` 全绿。

## 第十一轮（口径统一；2026-12-13 本机实测）

1. **「支持规范」的边界钉死**：`README.md` / `README_EN.md` 新增「支持的规范与其边界」，把「支持」拆成可读性与覆盖度两层；三份规范（GitHub REST 的 OpenAPI 3.0.3 归档、OAI Petstore 的 OpenAPI 3.0.0 示例、AsyncAPI 2.6.0）用同一模板给出基准来源、语料规模、分子/分母与未覆盖项去向。协议句改为「支持 OpenAPI 3.1 的子集」，覆盖比例只在节内定义一次，其余文档引用本节。
2. **缺口清单**：新增 `docs/规范覆盖缺口.md`，逐条列出 Petstore 的 14 项缺失与 11 项孤立并标注成因（写法不同 15 项、能力本身不同 10 项、适配器不展开 `allOf`）；同时更正此前误记的「孤立 12 项」。
3. **性能语料是替代品**：性能表下新增固定说明——合成 14,406,342 字符由 `--synthetic` 在内存生成，真实 14 MB 归档在 wasm-gc 因 core 缺宿主文件 IO 暂不可读，该限制属上游运行时能力；两者差别只在 IO 读取路径，数值反映解析性能而非文件读取能力。
4. **四后端差异统一解释**：给出 79（内核）/ 28、8、0（`remote/`）/ 15、0（`cmd`）的逐包分解，合计 native 122、wasm 107、js 87、wasm-gc 79，并写明 `moon test --target X --outline` 的复核方式；「四后端一致」只对纯计算内核成立。
5. **SARIF 定位**：README / README_EN / 本文件统一写明它是诊断结果的输出格式与问题定位工具，不构成对任何规范或标准的符合性认定。
6. **版本口径**：`0.5.2`（tag `v0.5.2`）是注册表与 Release 上的版本，与 `main` 同步（`0.5.2` 相对 `0.5.1` 仅文档改动）；`0.5.0`（`dc9019a`）的内容作为历史保留在 `CHANGELOG.md`。

## 第十二轮（2026-12-14，范围封闭）

1. **范围声明**：新增 `docs/COMPLIANCE.md` 作为全仓唯一范围定义处——1.1 规范基线固定到修订号（OpenAPI 3.0.0 / 3.0.3 / 3.1.0、AsyncAPI 2.6.0，官方地址本机 2026-12-14 抓取均 200，字节数一并记下）；1.2 六个能力面的一句话边界（解析 / 改写 / 删除 / 备份与恢复 / CLI / SARIF）；1.3 缺口三分表；1.4 终态定性句。README 与 README_EN 的对应节开头加了指入口。
2. **缺口三分**：25 项（14 缺失 + 11 孤立）逐条归类——永久不做 25（身份模型 15、语料差异 10）、待补（实现缺口）0、待补（证据缺口）0；本库真正的待补项是范围级的，单列在 §1.5（当时为 1 项实现 + 3 项证据；第十三轮把其中两项变成实测并新增两项实现缺口）。
3. **基线更正**：GitHub REST 归档的 `openapi` 字段是 `3.0.3`，此前写作「OpenAPI 3.1」；Petstore 是 `3.0.0`。README 来源列改成修订号，许可证按文件内声明分别标注（MIT / Apache 2.0）。
4. **证据层级**：14 MB 归档当时只有操作级 1288/1288，schema 深度只在 Petstore（26 项里 12 项）测得；14 MB 的 schema 深度在第十三轮补跑。
5. **复现链**：`docs/规范覆盖缺口.md` 补两个 raw 地址（固定 commit）、目标路径、字节数校对与命令，第三人可照文档复现 12/26。
6. **版本口径**：状态表两处从 `0.5.0` 更新到 `0.5.1`（注册表 Latest、tag 与 `main` 同一提交）；未改版本号、未打新 tag、未发布。

## 第十三轮（2026-12-14，实测扩面）

1. **14 MB 归档补跑 schema 深度**：`moon-facet inventory api.github.com.2022-11-28.json api.github.com.2026-03-10.json --spec-depth schema` → `25825/25894`、缺 69、孤立 25、退出码 1；**单样本 1,458.44 s**（24.3 分钟）、**峰值 156.8 MiB**。69 + 25 项全部归因到 2022→2026 的真实 schema 变更（缺失：62 个响应字段 + 2 个响应 + 5 个请求体字段；孤立：18 个 `451` 字段 + 7 个 `202`/`451` 响应），没有一项是解析失败。§1.5 该行由「待补（证据缺口）」改为「已实测」。
2. **第三方 AsyncAPI 2.6**：`asyncapi/spec` v2.6.0（`1824379`）的 `examples/slack-rtm.yml`（21,769 B）读出 2 个操作、退出码 0；同 commit 的 `examples/streetlights-kafka.yml`（5,649 B）因频道名段内 `{streetlightId}` 报 `unbalanced brace`、退出码 2。
3. **第三方 OpenAPI 3.1**：Discord `specs/openapi.json`（`a69cfd5c`，1,208,634 B）停在 `/applications/@me`，OpenAI `openapi.json`（`f74d8bb`，5,467,113 B）停在 `/responses?beta=true`，两者都退出码 2——路径段字符集只允许 `[A-Za-z0-9._-]`，因此**没有取得 3.1 的覆盖数**。
4. **wasm-gc 复核（A3，不改实现）**：`examples/spec-probe` 在真实 14 MB 归档上 native 1,673 ms、wasm 1,300 ms（1288 操作、10943 引用全解析、退出码 0），wasm-gc 退出码 2（`read-error: file mode needs host file IO`）。
5. **口径同步**：`COMPLIANCE.md` §1.1 基线表补第三方语料、§1.2 的解析边界补规模（1,288 操作 → 25,894 项）、§1.5 重写为 8 行（已实测 1、待补 5 = 实现 3 + 证据 2、永久不做 2）；README / README_EN / `docs/规范覆盖缺口.md` / 本文件同步。

## 第十四轮（2026-12-14，0.6.0：收掉 §1.5 的待补项）

1. **路径段字符集（实现缺口 → 关闭）**：`audit/api_spec.mbt` 的 `normalize_segment` 改为可逆百分号编码（`%hh` 小写、`%` → `%25`），`audit/audit.mbt` 的 `is_id_char` 接受 `%`。Discord `specs/openapi.json` 250/250 操作，OpenAI `openapi.json` 425/425 操作，退出码均 0。
2. **AsyncAPI 段内参数（实现缺口 → 关闭）**：频道名里的 `{streetlightId}` 走同一套编码（`%7bstreetlightid%7d`）；`asyncapi/spec` v2.6.0 的 `streetlights-kafka.yml` 读出 4 个操作、退出码 0。
3. **第三方 3.1 的 schema 深度（证据缺口 → 关闭）**：Discord 3,060/3,060（13.97 s、21.9 MiB）、OpenAI 8,059/8,059（110.53 s、63.1 MiB），退出码均 0。
4. **wasm-gc（改列为上游限制）**：`--synthetic 14400000 schema` 三后端计数一致（7,665 项 / 2,555 引用 / 0 失败）；文件模式 wasm-gc 退出码 2，wasm 1,288 操作 / 2,337 ms。宿主注入评估：wasm-gc 无 stdin、Windows 命令行约 32 KB 上限，无可复现方案，本轮不做。
5. **§1.5 收缩与发布**：8 行 → 5 行（待补 0）；四后端 124 / 89 / 109 / 81；升 0.6.0 并随后以 0.6.1 补正 README 测试表；证据在 `docs/evidence/2026-12-14-*/`。

## 0.9.0 文档/证据补强（2026-12-31）

1. **外部公开文档案例**：新增 `scripts/check_external_case.py`、`docs/EXTERNAL_CASES.md` 与 `docs/evidence/2026-12-31-external-case/`（README + 原始日志）。在固定 commit 的无关公开仓库上做「`SUMMARY.md` 声明清单 vs 实际文档」回放：`rust-lang/mdBook` `v0.5.4`（`2ea30c00f00647d2b3f4c0f79b3e0e1eabc0b66d`，MPL-2.0）`required=31 covered=31 missing=0 duplicate=0 orphan=3`、exit 1；`rust-lang/book` `trpl-v0.3.0`（`4717cec4ba387b4925cff394d71e3d95fb36476b`，MIT OR Apache-2.0）`required=111 covered=111 missing=0 duplicate=0 orphan=0`、exit 0。归档只下载到系统临时目录，语料不入库；上游 Markdown 不含 `{#topic-id}`，脚本只在临时副本给每个文件首个 ATX 标题加路径派生标注，不改变上游文件；这是外部公开文档复现案例，不是外部项目采用证据，口径是页面级声明 vs 实际文件首个标题，不比较正文语义。
2. **文档版本一致性检查**：新增 `scripts/check_doc_consistency.py`，只读校验 `moon.mod`、`CHANGELOG.md` 最新版本段、`README.md`/`README_EN.md` 安装锚点、`docs/ACCEPTANCE.md` 首部版本与 `docs/COMPLIANCE.md` 核实时点版本一致；不一致非零退出并打印具体文件与行号；不扫描历史 CHANGELOG，README 历史语境行有显式白名单。已接入 `.github/workflows/ci.yml` 的 `demo` 作业（step `Verify documentation version consistency`，无 `|| true`）。
3. **数字与边界**：四后端测试数与 0.8.13 相同（native 170 / wasm 149 / wasm-gc 121 / js 129）；`check_sarif_report.py` 输出 779 字符、`capability-gaps.sarif` 与既有 17 段 e2e/锁文件判定均未变；`docs/ROADMAP.md` 的声明 vs 实现判定仍为下一轮候选，本轮不做；申报书/参赛材料原文继续冻结不更新。`PROVENANCE.md` 已记录两个外部案例的来源、commit、许可证与限制。
