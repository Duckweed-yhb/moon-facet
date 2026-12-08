# moon-facet 滚动验收 backlog

> 本文件是下一轮继续工作的依据，按它逐项推进，不重新猜口径。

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
| README 可复现 | 源码构建命令 `git clone` + `moon test` 本机照抄可跑；`moon add Duckweed/moon-facet@0.3.0` 拿到的是已发布快照，与 `main` 的 `Unreleased` 能力分叉；本轮在安装段补写准确分叉口径 | README 安装与运行命令照抄可跑；版本与能力口径不夸大 | `README.md` 安装段；`moon.mod`；`CHANGELOG.md` `[Unreleased]` | 部分满足 | 进行中 |
| CI 覆盖 check/build/test | `.github/workflows/ci.yml` 的 `target-matrix` 在 native/js/wasm/wasm-gc 四目标上分别跑 `fmt --check`、`check --deny-warn`、`build`、`test`；`demo` 作业跑示例与三个 Python 验收脚本；本轮 README 写清实际覆盖范围 | CI 覆盖检查、构建与测试流程，文档不虚标「CI 全绿」 | `.github/workflows/ci.yml` 第 14–39 行；`README.md` 验证段 | 满足 | 已完成 |
| 至少一个可运行示例 | `examples/demo` 与双手册 CLI 本机跑通；本轮在 README 首屏补一条命令演示，输出缺失 `rollback`、退出码 1 | 至少一个可运行示例，命令与输出摘要可复现 | `examples/demo/main.mbt`；`examples/manuals/source.md`、`target.md`；`README.md` 快速演示段 | 满足 | 已完成 |
| mooncakes 发布状态 | 本机 `moon view Duckweed/moon-facet@0.3.0` 实测：0.3.0 于 2026-12-07 发布，Latest 0.3.0，仅 1 个版本，取证时 8 次下载；`main` 的 `Unreleased` 能力尚未发版 | 项目已发布到 mooncakes.io；已发布内容与 README 能力声明对齐 | `moon view` 本机输出（2026-12-08）；`README.md` 发布状态段 | 部分满足 | 阻塞 |
| 许可证 | `LICENSE` 为 MIT，`moon.mod` 的 `license = "MIT"` 一致；`PROVENANCE.md` 列明第三方来源与 `moonbitlang/core/json`（Apache-2.0）边界 | 使用 OSI 认可许可证，移植/参考来源与许可证可追溯 | `LICENSE`；`moon.mod` 第 11 行；`PROVENANCE.md` | 满足 | 已完成 |
| 贡献地图 | `CONTRIBUTION.md` 统一「赛前基线 → 本期新增 → 验证命令与实测数字 → 未覆盖边界」四段，数字为本机实测 | 评委能一页读完本期新增、验证方式与边界 | `CONTRIBUTION.md` | 满足 | 已完成 |
| 耗时区间口径 | README 与语料文档给区间并标注冷热态、是否含构建；本轮复测 native CLI 自比较冷跑 7.19 s（含增量构建）、热态 3.62 / 3.80 / 3.77 s；对外区间热态约 3.6–8.6 s、冷跑约 7.2–9.8 s，随负载与缓存浮动 | 解析耗时给区间不给单点，标注测量条件，冷热态与后端不混列 | `README.md` 耗时段；`参赛资料/公开语料评估-github-rest-versions.md` §解析耗时；本轮本机 `Measure-Command` | 满足 | 已完成 |
| `$ref` 数组下标 | 代码已实现 RFC 6901 下标选择：非负整数（含 `0`）选中元素，越界 `ref-missing`，非数字/负数/前导零/`-`/溢出 Int32 记 `ref-invalid`，配 9 条单测；空字符串成员名段当前按段跳过（已知限制，见 backlog） | 数组下标行为与文档一致，三类错误码稳定，不静默跳过 | `audit/ref_resolve.mbt`；`audit/audit_test.mbt`；`README.md` 错误码表；已更正的申报书/项目定位/语料文档 | 部分满足 | 进行中 |

## 阻塞原因

- **mooncakes 发布状态（阻塞）**：注册表仅 `0.3.0` 一版，`main` 的 `Unreleased` 能力（OpenAPI/AsyncAPI 适配器、本地 `$ref` 解析与数组下标、help 快照、多基线趋势）未发布。是否升版、发哪个版本由维护者拍板；本轮按约束不改版本号、不 publish、不建 tag，文档口径只做收敛。
- **README 可复现（进行中，受上一条阻塞）**：源码命令可复现已满足；安装命令对齐已发布内容这一项，要等发版后才能闭环。

## 评审遗留与后续 backlog

| 条目 | 现状 | 验收标准 | 证据来源 | 判定 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 远程 `$ref` 支持 | `remote/` 包实现 `http(s)` 预取：单次审计内按 URL 去重、超时、响应字节上限、非 2xx/非法 JSON/不可达/超限/不支持协议/超跳降级为带 `remote-*` 标签的 `Result`，组合加载器交回同步内核；native/wasm 用进程内最小 HTTP 服务实测抓取与递归预取；公网探针 `examples/remote-probe`（native，2026-12-08）实测：合法证书 HTTPS 200 通过、404 与本地 500 归 `remote-bad-status`、明文 http 200 通过；重定向最小跟随已落地：`301/302/303/307/308` 读 `Location`，相对路径按当前 URL 解析为绝对，仅允许 http/https，最多 3 跳，命中已访问 URL（环）或超跳归 `remote-too-many-redirects`，非 http scheme 归 `remote-unsupported-scheme`，整链共享同一超时预算、每跳仍受分块 `max_bytes` 上限；公网 `http://api.github.com` 实测 1 跳到 `https://api.github.com/` 200；本地受控证书端点上链不受信/自签/主机名不符/过期均被拒绝（详见 TLS 行）；10.32 MiB 资源在分块边读边判改造后复测，1 次命中 `remote-oversized`，其余运行先受传输波动影响。CLI 未接远程开关 | 远程引用可解析并记录来源与许可证；本地 HTTP 通过不等于公网可用，差别须逐项写进文档并标 PASS/FAIL/未测 | `remote/fetch.mbt`、`remote/prefetch.mbt`、`remote/loader.mbt`、`remote/remote_test.mbt`；`examples/remote-probe/main.mbt`；`examples/remote-probe/local-certs/`；`README.md` 公网与本地实测表；`PROVENANCE.md` | 部分满足 | 进行中 |
| 指针数组下标边界 | 非负整数（含 `0`）选中、越界 `ref-missing`、非法段/负数/前导零/`-`/Int32 溢出 `ref-invalid`；正例 `0`、越界、非数字、`-`、前导零、负数 `-1`、溢出、经下标循环引用共 9 条单测；空字符串成员名段按段跳过（未按 RFC 解析空成员名） | 边界不静默跳过，数组路径走同一套循环检测 | `audit/ref_resolve.mbt` `parse_array_index`；`audit/audit_test.mbt` | 部分满足 | 进行中 |
| 指针空字符串段与公网远程缺口 | 空成员名段当前跳过（未按 RFC 解析空成员名）；重定向最小跟随已落地（3 跳上限、环检测、相对路径手写解析），但未提供「不跟随」可选开关，相对 URL 解析未覆盖 IPv6 主机与带认证信息的 URI；认证头、代理未接入；500 已在本地合成端点实测归 `remote-bad-status`；无效证书拒绝已在 native 实测，wasm/js 未跑本地受控端点。响应体分块边读边判上限已落地（见远程 `$ref` 行），公网大响应已实测到一次 `remote-oversized` | RFC 6901 空段语义对齐；重定向策略显式可选；请求头/代理入口明确；wasm/js 补同一套受控证书端点；公网引用有分项实测口径；CLI 可选开关默认不抓取 | `audit/ref_resolve.mbt` `walk_pointer`；`remote/fetch.mbt`；`README.md` 能力边界表 | 部分满足 | 进行中 |
| TLS 证书校验安全边界 | native（Windows Schannel）本地受控端点已实测：A 组 `fetch_json` 默认 `SystemRoot`，私有 CA 签发与自签证书均握手失败归 `remote-unreachable`；B 组探针直连 core 用 `CustomPemFile` 信任测试 CA 后，正确证书 200 通过，自签根、主机名不符（SAN 仅 `localhost` 连 `127.0.0.1`）、过期证书分别被 `TlsError` 拒绝；全程未用 `NoVerification`、未跳过主机名校验。`fetch_json` 仍不暴露信任根/自定义 CA 入口；wasm（OpenSSL 后端）与 js 未跑同一套本地受控端点，js 委托宿主运行时 | 验收：负向用例握手失败归 `remote-unreachable`（已在 native 验证）；默认不开 `NoVerification`（已核）；链受信前提下主机名与有效期校验生效（B 组已隔离验证）；后续补 wasm OpenSSL 负路径与 js 宿主策略记录；包 API 暴露可配置受信根并记录来源 | `core/async/tls` `TrustedRoot`；`remote/fetch.mbt`；`examples/remote-probe/main.mbt`；`examples/remote-probe/local-certs/`；`README.md` 本地证书实测表 | 部分满足 | 进行中 |
| 版本分叉 | 源码版本号与注册表同为 `0.3.0`，但内容已分叉；CHANGELOG `[Unreleased]` 压着一批未发公开面 | README 安装命令与已发布内容对齐，已发布能力不被 `Unreleased` 条目冒充 | 跨仓评审《四项目-代码评审-2026-12-08.md》§跨仓共同问题 1；`CHANGELOG.md` | 部分满足 | 阻塞 |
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
