# moon-facet 滚动验收 backlog

> 本文件是下一轮继续工作的依据，按它逐项推进，不重新猜口径。

> **2026-12-09 状态校正**：`Duckweed/moon-facet@0.4.0` 已发布，README、`moon.mod` 与注册表版本已经对齐；下文早期轮次中关于“仅发布 0.3.0”“版本分叉阻塞”的叙述保留为历史记录，但不再代表当前状态。`0.3.2` 把 `fetch_json_public` 公网字面地址策略与 RFC 6901 空成员名修复纳入注册表；`0.4.0` 进一步补入解析后地址固定（native / wasm）、显式重定向策略与 CLI `--remote` / `--no-follow` 开关，并把同一套本地受控证书端点跑齐 native / wasm / js。远程 `$ref` 的 DNS 重绑定缺口已在 native / wasm 闭环；js 因宿主运行时掌握 DNS 与 socket，地址固定入口在编译期缺失，按边界记录而非降级。

## 九条来源说明

截至 2026-12-08，未在本地评审规划目录、12 月参赛资料目录、本仓 `docs/` 与根目录找到组委会原始的「12 月验收九条」原文。章程侧可核对的通用底线是《MoonBit 黑客松赛事总纲-2026-11-29.md》§七（MoonBit 为主、仓库公开、能够运行、工作有效、开源合规、AI 可解释，以及月度通知补充的 CI 覆盖检查/构建/测试、至少一个可运行示例、核心路径测试、发布 mooncakes.io、OSI 许可证）。

因此本仓九条口径由两部分合成：

- **用户给定六项**：月报结构、README 可复现、CI 覆盖 check/build/test、至少一个可运行示例、mooncakes 发布状态、许可证；
- **评审三项**（《四项目-代码评审-2026-12-08.md》moon-facet 节）：贡献地图、耗时区间口径、`$ref` 数组下标。

状态取值仅限：`已完成` / `进行中` / `未开始` / `阻塞`（阻塞须写明原因）。

## 九条审计

| 条目 | 现状 | 验收标准 | 证据来源 | 判定 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 月报结构 | 章程/总纲未要求独立月报文档；仓库原先无月报文件，本轮补 `docs/REPORT-2026-12.md`，`CONTRIBUTION.md` 四段（基线—新增—验证—边界）可复用为月度闭环载体 | 赛事交付留有可复用的月度闭环材料，数字均基于实测、不编造 | 总纲 §七；`CONTRIBUTION.md`；`docs/REPORT-2026-12.md` | 部分满足 | 已完成 |
| README 可复现 | 源码构建命令与 `moon add Duckweed/moon-facet@0.4.0` 安装命令可复现；README、`moon.mod` 与当前注册表版本一致 | README 安装与运行命令照抄可跑；版本与能力口径不夸大 | `README.md` 安装段；`moon.mod`；`CHANGELOG.md`；`scripts/check_release.py` | 满足 | 已完成 |
| CI 覆盖 check/build/test | `.github/workflows/ci.yml` 的 `target-matrix` 在 native/js/wasm/wasm-gc 四目标上分别跑 `fmt --check`、`check --deny-warn`、`build`、`test`；`demo` 作业跑示例与三个 Python 验收脚本；本轮 README 写清实际覆盖范围 | CI 覆盖检查、构建与测试流程，文档不虚标「CI 全绿」 | `.github/workflows/ci.yml` 第 14–39 行；`README.md` 验证段 | 满足 | 已完成 |
| 至少一个可运行示例 | `examples/demo` 与双手册 CLI 本机跑通；本轮在 README 首屏补一条命令演示，输出缺失 `rollback`、退出码 1 | 至少一个可运行示例，命令与输出摘要可复现 | `examples/demo/main.mbt`；`examples/manuals/source.md`、`target.md`；`README.md` 快速演示段 | 满足 | 已完成 |
| mooncakes 发布状态 | `Duckweed/moon-facet@0.4.0` 已发布并为 Latest；当前 README 与包版本声明一致 | 项目已发布到 mooncakes.io；已发布内容与 README 能力声明对齐 | `moon view Duckweed/moon-facet@0.4.0`；`README.md` 发布状态段 | 满足 | 已完成 |
| 许可证 | `LICENSE` 为 MIT，`moon.mod` 的 `license = "MIT"` 一致；`PROVENANCE.md` 列明第三方来源与 `moonbitlang/core/json`（Apache-2.0）边界 | 使用 OSI 认可许可证，移植/参考来源与许可证可追溯 | `LICENSE`；`moon.mod` 第 11 行；`PROVENANCE.md` | 满足 | 已完成 |
| 贡献地图 | `CONTRIBUTION.md` 统一「赛前基线 → 本期新增 → 验证命令与实测数字 → 未覆盖边界」四段，数字为本机实测 | 评委能一页读完本期新增、验证方式与边界 | `CONTRIBUTION.md` | 满足 | 已完成 |
| 耗时区间口径 | README 与语料文档给区间并标注冷热态、是否含构建；本轮复测 native CLI 自比较冷跑 7.19 s（含增量构建）、热态 3.62 / 3.80 / 3.77 s；对外区间热态约 3.6–8.6 s、冷跑约 7.2–9.8 s，随负载与缓存浮动 | 解析耗时给区间不给单点，标注测量条件，冷热态与后端不混列 | `README.md` 耗时段；`参赛资料/公开语料评估-github-rest-versions.md` §解析耗时；本轮本机 `Measure-Command` | 满足 | 已完成 |
| `$ref` JSON Pointer | RFC 6901 数组下标、对象空键和尾随空成员片段均已实现；越界为 `ref-missing`，非法数组段或缺少起始 `/` 为 `ref-invalid`，循环为 `ref-cycle` | 指针行为与文档一致，三类错误码稳定，不静默跳过 | `audit/ref_resolve.mbt`；`audit/audit_test.mbt`；`README.md` 错误码表 | 满足 | 已完成 |

## 当前阻塞

- 版本发布与 README 复现口径已在 0.4.0 闭环，不再阻塞。
- 远程 `$ref` 已提供 `fetch_json_public`（字面策略）与 `fetch_json_pinned`（解析后地址固定，native / wasm）。后者解析一次、校验解析结果、直连同一个已校验 IP，DNS 重绑定窗口已闭合；js 无此入口。敌对输入在 native / wasm 上不再依赖宿主传输层补策略。

## 评审遗留与后续 backlog

| 条目 | 现状 | 验收标准 | 证据来源 | 判定 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 远程 `$ref` 支持 | `remote/` 包实现 `http(s)` 预取：单次审计内按 URL 去重、超时、响应字节上限、非 2xx/非法 JSON/不可达/超限/不支持协议/超跳降级为带 `remote-*` 标签的 `Result`，组合加载器交回同步内核；native/wasm 用进程内最小 HTTP 服务实测抓取与递归预取；公网探针 `examples/remote-probe`（native，2026-12-08）实测：合法证书 HTTPS 200 通过、404 与本地 500 归 `remote-bad-status`、明文 http 200 通过；重定向最小跟随已落地：`301/302/303/307/308` 读 `Location`，相对路径按当前 URL 解析为绝对，仅允许 http/https，最多 3 跳，命中已访问 URL（环）或超跳归 `remote-too-many-redirects`，非 http scheme 归 `remote-unsupported-scheme`，整链共享同一超时预算、每跳仍受分块 `max_bytes` 上限；公网 `http://api.github.com` 实测 1 跳到 `https://api.github.com/` 200；本地受控证书端点上链不受信/自签/主机名不符/过期均被拒绝（详见 TLS 行）；10.32 MiB 资源在分块边读边判改造后复测，native 2026-12-08 命中 1 次 `remote-oversized`、wasm 2026-12-09 连续 2 次命中（2275 / 2789 ms），其余运行先受传输波动影响。CLI 已接 `--remote` / `--no-follow`，默认关闭且零网络访问 | 远程引用可解析并记录来源与许可证；本地 HTTP 通过不等于公网可用，差别须逐项写进文档并标 PASS/FAIL/未测 | `remote/fetch.mbt`、`remote/prefetch.mbt`、`remote/loader.mbt`、`remote/remote_test.mbt`；`cmd/moon-facet/main.mbt`；`examples/remote-probe/main.mbt`；`examples/remote-probe/local-certs/`；`README.md` 公网与本地实测表；`PROVENANCE.md` | 部分满足 | 进行中 |
| 指针数组下标边界 | 非负整数（含 `0`）选中、越界 `ref-missing`、非法段/负数/前导零/`-`/Int32 溢出 `ref-invalid`；正例 `0`、越界、非数字、`-`、前导零、负数 `-1`、溢出、经下标循环引用共 9 条单测。空成员名段已于 2026-12-09 按 RFC 6901 修正：只忽略起始 `/` 产生的首个分隔段，后续空段解析对象空键与尾随空成员，另有 3 条回归；随 `0.3.2` 发布 | 边界不静默跳过，数组路径走同一套循环检测 | `audit/ref_resolve.mbt` `parse_array_index`；`audit/audit_test.mbt` | 满足 | 已完成 |
| 远程引用公网缺口 | 四项验收已全部落地（2026-12-09，0.4.0）：①`pinned_tunnel` 解析一次并直连已校验 IP，重绑定形状对照实验中同一可达本地服务被拒；②`RedirectPolicy::{Follow,NoFollow}` 显式可选，`NoFollow` 下 3xx 记 `remote-bad-status` 且不读 `Location`；③同一套受控证书端点在 native/wasm/js 各跑一次，native 与 wasm 的 A/B 两组齐全，js 负路径 4/4 失败关闭、正向对照因 core `trust` 在 JS 不支持而不可执行；④CLI `--remote` 默认关闭、零网络访问，`--no-follow` 依赖 `--remote`。仍缺认证头与对外 HTTP 代理入口；js 无地址固定入口（编译期缺失） | 宿主解析并固定公网地址；重定向策略显式可选；wasm/js 补受控证书端点；CLI 开关默认不抓取 | `remote/pin.mbt`；`remote/fetch.mbt`；`remote/remote_test.mbt`；`cmd/moon-facet/main.mbt`；`scripts/check_cli.py`；`examples/remote-probe/main.mbt`；`README.md` 三后端复测与地址固定实测表；`PROVENANCE.md` | 已满足（js 边界除外） | 已完成 |
| TLS 证书校验安全边界 | native 与 wasm 本地受控端点均已实测（2026-12-09 三后端复测）：A 组 `fetch_json` 默认 `SystemRoot`，四个端点全部握手失败归 `remote-unreachable`；B 组探针直连 core 用 `CustomPemFile` 信任测试 CA 后，正确证书 200/42 字节通过，自签根、主机名不符（SAN 仅 `localhost` 连 `127.0.0.1`）、过期证书分别被 `TlsError` 拒绝；全程未用 `NoVerification`、未跳过主机名校验。**校正**：本机 wasm 的错误文本为 `SChannel status 0x80090325`，并非此前假设的 OpenSSL 后端。js 四个端点全部 `remote-unreachable`（`JsError: "TypeError: fetch failed"`），负路径已覆盖；但 core 的 `trust` 参数在 JS 后端被标注不支持，正向对照不可执行。`fetch_json` 仍不暴露信任根/自定义 CA 入口 | 验收：负向用例握手失败归 `remote-unreachable`（native/wasm/js 均已验证）；默认不开 `NoVerification`（已核）；链受信前提下主机名与有效期校验生效（native/wasm B 组已隔离验证）；js 宿主策略已记录；**剩余**：包 API 暴露可配置受信根并记录来源 | `core/async/tls` `TrustedRoot`；`remote/fetch.mbt`；`examples/remote-probe/main.mbt`；`examples/remote-probe/local-certs/`；`README.md` 三后端复测表 | 部分满足 | 进行中 |
| 版本分叉 | 0.4.0 已发布，README、`moon.mod` 与注册表版本已对齐；`fetch_json_public` 与 RFC 6901 空成员名修复随 `0.3.2` 进入注册表，地址固定与 CLI 远程开关随 `0.4.0` 进入；后续新增仍须继续放入 `[Unreleased]` | README 安装命令与已发布内容对齐，已发布能力不被未发布条目冒充 | `CHANGELOG.md`；`moon.mod`；`README.md`；`scripts/check_release.py` | 满足 | 已完成 |
| js 后端大文件读取 | 原因已固化一行：`moonbitlang/core/async/fs` 读取 FFI 只条件编译到 native/wasm，js 目标编译报 `Value read_text not found in package fs`；js 仅在内存测试套件跑纯计算内核 | 大文件在 js 可读，或在文档明确标注不可比及根因 | `rest-versions.md` §非 native 后端说明；`README.md` 边界；`CONTRIBUTION.md` 未覆盖边界 | 部分满足 | 未开始 |
| 跨文件规范目录多文件读取入口 | 单文件适配器的 loader 对外部文件返回失败关闭；多文件规范目录的 CLI 读取入口尚未接入 | 多文件规范可由 CLI 一次性加载比较 | `rest-versions.md` §未执行项 | 不满足 | 未开始 |
| schema/参数级差异对比 | 适配器只取 `paths`/操作；响应、参数与 schema 内部结构不参与覆盖判断 | 基于已解析组件结构做 schema/参数级差异对比 | `rest-versions.md` 已知限制 | 不满足 | 未开始 |
| wasm-gc / wasm 14MB 大文件复测 | 共用同一纯计算内核；本轮 wasm 一次性探针已按口径删除、仓库不保留调试入口，wasm/wasm-gc 大文件样本沿用早先测量 | 保留可复用入口后，在 wasm 与 wasm-gc 上复测 14MB 规范并记录计数 | `rest-versions.md` §解析耗时、§非 native 后端说明 | 不满足 | 未开始 |

## 本轮实测与未执行项

- **第二轮本机实测**（2026-12-08）：`moon fmt --check` 通过；`moon check --target native/js/wasm/wasm-gc --deny-warn` 四目标通过；`moon test` 计数 native 84/84、js 72/72、wasm 75/75、wasm-gc 69/69（基线 76/67/67/67；增量：`remote/` 6 条，audit 下标 2 条；`remote/` 不编 wasm-gc）；`remote/` 在 native/wasm 上跑通进程内本地服务抓取与递归预取，覆盖 404、非法 JSON、超限、不可达降级。
- **第三轮公网探针**（native，2026-12-08，`examples/remote-probe`，CI 不跑）：`https://jsonplaceholder.typicode.com/todos/1` 200 OK（83 字节）；`.../todos/999999` 404 记 `remote-bad-status`；`http://api.github.com` 301 不跟随、记 `remote-bad-status`；明文 http 端点 200 OK；10,824,159 字节的 raw.githubusercontent 大文件首轮 15s `remote-timeout`、90s 预算下 `remote-unreachable`，未达 `remote-oversized`。本轮未新增单元测试，四后端计数维持 84/72/75/69。
- **第三轮未执行**：公网超大响应实测到超限；认证头、代理、流式大小上限；wasm/wasm-gc 的 14MB 大文件复测；schema/参数级差异对比；指针空成员名段 RFC 语义；远程预取接入 CLI；升版与 mooncakes 发布（等待维护者决定）。
- **第四轮本地受控 TLS 探针**（native/Windows Schannel，2026-12-08，`examples/remote-probe`，CI 不跑）：证书材料由 `local-certs/make_certs.py`（`cryptography` 51.0.1）生成到 `generated/`（gitignore 排除，私钥不入库），`server.py` 在 `127.0.0.1` 起 4 个 HTTPS 端口与 1 个明文 HTTP 端口。A 组 `fetch_json`（SystemRoot）：18441 CA 签发正确 SAN、18442 自签、18443 SAN 仅 localhost、18444 过期，全部 `remote-unreachable`（链不受信）；18080 `/ok` 200 OK，`/500` 归 `remote-bad-status` HTTP 500。B 组直连 core `CustomPemFile(测试 CA)`：18441 `OK` 200/42 字节；18442 自签根 `TlsError` 不受信；18443 `TlsError` 主机名不匹配；18444 `TlsError` 不在有效期。全程未用 `NoVerification`。本轮未新增单元测试，四后端计数维持 84/72/75/69。
- **第四轮未执行**：wasm（OpenSSL 后端）与 js 未跑同一套本地受控证书端点；`fetch_json` 未暴露自定义根/信任根入口；公网超大响应未实测到 `remote-oversized`；认证头、代理、流式大小上限；指针空成员名段 RFC 语义；wasm/wasm-gc 14MB 复测；schema/参数级对比；CLI 远程开关；升版发布仍为既有 backlog。
- **第五轮流式上限改造**（native，2026-12-08）：core 源码核查结论——连接级流式接口可用：`@http.get_stream` 返回存活 `ClientConnection`，实现 `@io.BinaryReader`，`read() -> Bytes?` 增量读、EOF 为 `None`；高层 `get`/`request_binary` 内部先 `read_all()` 整包收进 `MessageBody(Bytes)`。`fetch_json` 改为走 `get_stream`，用 `@buffer.Buffer` 分块累积，每读完一块核对累计字节，超 `max_bytes` 立即 `defer close()` 连接、剩余体不再读入；超时取消时 `defer` 同样关闭连接。新增 1 条 native/wasm 门控单测：小响应通过、恰在 7 字节阈值通过、42 字节体超 16 字节上限归 `remote-oversized`。公网 10,824,159 字节资源复测 5 次：1 次 `remote-oversized`（4185 ms）；2 次 `remote-unreachable`（`TransportError`，socket 信号量超时）；2 次 `remote-timeout`（30s 预算）。粗采样进程 WorkingSet 峰值 11.2–11.8 MiB（15 ms 轮询、含进程基线，响应体驻留量未隔离测量）。四后端计数 native 85/85、js 72/72、wasm 76/76、wasm-gc 69/69。
- **第五轮未执行**：重定向最小跟随（读 `Location` 1–3 跳防环）成本与改动面记入 backlog，本轮未动 `fetch_json` 签名；响应体驻留内存的精确隔离测量；wasm/js 本地受控证书端点；认证头、代理入口；指针空成员名段 RFC 语义；wasm/wasm-gc 14MB 复测；schema/参数级对比；CLI 远程开关；升版发布仍为既有 backlog。
- **第六轮重定向跟随**（native，2026-12-08）：`fetch_redirecting` 循环逐跳走 `dispatch_hop`，每跳独立连接、`defer close()`；`301/302/303/307/308` 读 `Location`，绝对/协议相对/绝对路径/相对路径四类按当前 URL 手写解析为绝对，仅 http/https，其他 scheme 归 `remote-unsupported-scheme`；跳数上限 3，visited 列表查重，环与超跳同归新标签 `remote-too-many-redirects`；整段链条在同一个 `with_timeout_opt` 内，不在跳间重置计时；每跳仍走分块累积 + `max_bytes` 检查。新增 5 条 native/wasm 门控单测：单跳 302 成功、双跳 302→301 成功、超 3 跳拒绝、环拒绝、`ftp://` 目标归 `remote-unsupported-scheme`。公网 `http://api.github.com` 实测：curl 直查 301 → `https://api.github.com/`，1 跳后最终 200；探针 `fetch_json` 跟随成功，解析后 2262 字符 JSON。四后端计数 native 90/90、js 72/72、wasm 81/81、wasm-gc 69/69（基线 85/72/76/69，native/wasm 各 +5）。
- **第六轮未执行**：重定向「不跟随」可选开关；相对 URL 的 IPv6 主机、用户信息（`user@host`）与 fragment 边界；wasm/js 本地受控证书端点；认证头、代理入口；指针空成员名段 RFC 语义；wasm/wasm-gc 14MB 复测；schema/参数级对比；CLI 远程开关；升版发布仍为既有 backlog。
- **第七轮地址固定 + 显式重定向策略 + CLI 远程开关**（native/wasm/js，2026-12-09，随 `0.4.0` 发布）：
  - **接缝核查**：core `client_connection.mbt` 第 44–96 行确认，带 `proxy~` 时先调 `(proxy.setup)(hostname, port)` 拿 passthrough 连接，**再在其上按原 hostname 叠 TLS**（`@tls.Tls::client_from_pair(..., host=hostname.to_owned(), trust~)`）。因此「解析 → 校验 → 连已校验 IP 字面量 → passthrough」既固定地址，又不破坏 SNI 与证书主机名校验；`enter_passthrough_mode` 只要求 sender 处于 `SendingHeader`，全新连接可直接进入。
  - **实现**：新增 `remote/pin.mbt`（`PrivateAddressError`、`ip_is_public`、`ipv4_word_is_public`、`ipv6_bytes_are_public`、`pinned_tunnel`）；`remote/fetch.mbt` 两个 walker 合并为 `fetch_chain`，新增 `run_fetch` / `parse_body`，`dispatch_hop` 增 `policy` 与 `proxy?`；新增 `RedirectPolicy::{Follow,NoFollow}`、`fetch_json_pinned`、`fetch_text_pinned`、`fetch_text_with_dialer`。CLI 增 `--remote` / `--no-follow`，远程输入格式推断只看 URL 路径后缀，query/fragment 不参与。
  - **js 边界（编译期缺失，非降级）**：core 的 js 后端没有 `@socket` 类型，`ClientConnection` 也没有 `enter_passthrough_mode`，故 `pin.mbt` 全部条目与 `fetch_json_pinned` / `fetch_text_pinned` 加 `#cfg(any(target="native", target="wasm"))`。`PrivateAddressError` 不能门控（`fetch.mbt` 的 catch 模式在 js 上会报「Error 是抽象类型无构造模式」），保留后触发 `unused_constructor`，按 core `async/types/types.mbt` 同款写法用 `#warnings("-unused_constructor")` 抑制。
  - **四后端实测**：`moon fmt --check` 通过；`moon check --target native/js/wasm/wasm-gc --deny-warn` 四目标通过；`moon test` 计数 native 103/103、js 78/78、wasm 94/94、wasm-gc 72/72（基线 96/78/87/72，native 与 wasm 各 +7）。
  - **三后端受控证书复测**：native A 组 4/4 链不受信、B 组 18441 OK 200/42 字节且自签根/主机名不符/过期三项分别拒绝；wasm 与 native 结果一致，且错误文本为 `SChannel status 0x80090325`，**说明本机 wasm 也走 Schannel，纠正此前「wasm=OpenSSL」的假设**；js 四个端点全部 `remote-unreachable`（`JsError: "TypeError: fetch failed"`），B 组正向对照因 core 标注 `trust` 在 JS 后端不支持而不可执行，探针内打印 SKIP。
  - **D 组地址固定实测**（native 与 wasm 结果一致）：`fetch_json_pinned` 打 jsonplaceholder → OK 66 字符；打 `http://api.github.com` → OK 2262 字符（1 跳，两跳各自固定）；`NoFollow` → `remote-bad-status: … HTTP 301 (redirects disabled)`；`https://localhost:18441/ok` → `remote-private-address: localhost`。**D3 重绑定形状对照**：关掉字面门后 `fetch_text_with_dialer("http://localhost:18080/ok", dialer=pinned_tunnel)` → `remote-private-address: localhost resolved to 127.0.0.1`，而同一服务在 A 组 `fetch_json` 下取到 200/37 字符——证明拦的是解析结果而非 URL 文本。
  - **C 组 10.32 MiB**：wasm 两次均 `remote-oversized`（2275 / 2789 ms）；native 本轮 `remote-unreachable`（socket 信号量超时 19455 ms）、js 本轮 `remote-timeout` 30 s，二者为改动前既有的传输层波动（第五轮已记录）。
  - **一个已测量的设计代价**：CLI `--remote` 打 raw.githubusercontent 曾连续 3 次 `remote-timeout`。一次性探针查明 `Addr::resolve(NoPreference)` 返回轮转 AAAA，该域名 4 个 IPv6 中 `2606:50c0:8001::154`、`2606:50c0:8003::154` 6 秒超时不可达，`8000::154` / `8002::154` 与 4 个 A 记录全部连通（84–1108 ms）。固定单地址放弃了 `Tcp::connect_to_host` 的 Happy-Eyeballs 回退。**决策**：`pinned_tunnel` 改用 `protocol=FavorV4`（无 A 记录时仍回落 IPv6），首选地址不可达时结果是超时，不改连未校验地址；该取舍写入代码注释与两份 README。改后 CLI 公网正向 3/3 稳定成功。诊断用探针已删除，仓库不保留一次性入口。
  - **CLI 验收**：默认远程输入 → `remote input is disabled by default; pass --remote to fetch …` exit 2；`--no-follow` 单独给 → `--no-follow requires --remote` exit 2；`--remote` 打 `127.0.0.1` / `localhost` → `remote-private-address` exit 2；`--remote` 打两个 raw.githubusercontent TSV → `required=3, covered=2`，缺 `export`，exit 1，与本地文件结果一致。`scripts/check_cli.py` 增远程门禁验收段（不联网），随 CI `demo` job 执行。
- **第七轮未执行**：认证头（Bearer/Cookie）；`fetch_json` 暴露自定义信任根入口；对外 HTTP 代理入口（core 的 proxy 参数目前只作内部拨号接缝）；js 的地址固定入口与 B 组正向对照（受 core 能力限制）；YAML 规范；响应体驻留内存的精确隔离测量；wasm/wasm-gc 14MB 复测；schema/参数级对比；跨文件规范目录多文件 CLI 读取。

## 第八轮（验收补强，2026-12-11，未发版）

- **端到端语料**：新增 `examples/corpus/`（14 项能力的中英文手册 + 6 项 API 能力的 YAML 规范 + 0.5 版删减版本）与 `scripts/check_e2e_corpus.py`。一条命令四段输出：翻译/移章 14/14 干净、删能力点名 `restore-point`、TSV 对 YAML 6/6 干净、删 operation 点名 `post-backups-param-backup-id-restore`。同一行为另有 native 测试兜底，CI `demo` 作业执行该脚本。
- **YAML 走同一管线**：YAML → `@json.Json` → 与 JSON 同一形状分派；不支持的语法（制表符缩进、锚点/别名、标签、复杂键、多文档、重复键）失败关闭。
- **远程三项**：认证头（Bearer/Cookie，凭据只发同源跳）、自定义信任根、HTTP 代理入口；三者共用一份超时/上限/重定向/错误分类实现。**已知缺口如实标注**：经代理时 DNS 重绑定不闭环、代理自身地址不受本包策略约束；js 无代理与信任根入口；代理与地址固定不可叠加。
- **响应体驻留内存**：新增 `scripts/measure_memory.py`（每配置一个新进程 + OS 峰值），拿到分档数字；README 的旧「粗采样 11.2–11.8 MiB」口径被替换。
- **产物与测试数**：新增 `scripts/measure_sizes.py`；四后端 116 / 85 / 105 / 77；wasm 最大产物 2,134,466 B、wasm-gc 450,699 B。更正「wasm/wasm-gc 产物约 14 MB」的说法：14 MB 是 GitHub REST 规范语料大小。
- **仍为 backlog**：代理与地址固定叠加（结构上不可叠加）、js 的信任根/代理入口（core 不支持）、CLI 的 `--proxy` / `--cacert`（无 CI 可跑的验收）、14MB 规范在 wasm-gc 上的复测、schema/参数级对比、跨文件规范目录多文件 CLI 读取。
