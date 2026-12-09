# moon-facet

[English](./README_EN.md)

格式无关的稳定身份能力清单比较与覆盖治理内核。它通过显式、稳定的 topic ID 比较多份清单：标题改名、翻译或移动不会误报，而必需能力缺失、重复定义、目标侧孤立能力与基线过期会被确定性发现。核心模型不绑定 Markdown，Markdown 标题只是第一个输入适配器；同一套比较内核可用于文档手册、API 能力清单、版本交付清单与 CI 治理。

## 解决什么真实问题

同一项产品能力可能同时出现在中文手册、英文手册、CLI `--help`、OpenAPI/AsyncAPI 规范和版本交付清单中。标题文本会因翻译、改名或章节移动而变化，普通文本比较会误报；只检查单份文档质量又无法回答“要求的能力是否在所有目标中被完整覆盖”。moon-facet 先把不同来源映射成统一、稳定的能力 ID，再确定性报告缺失、重复、孤立和版本趋势，适合作为发布 CI 的能力覆盖门禁。

本项目属于**开发者工具——CI 中的多来源能力清单治理**。它不替代 `MoonDocCheck`/`moondockit` 的文档质量检查，不替代 `moonapi_check`/`oas-auth-diff` 的 OpenAPI 契约语义比较，也不替代 `sarifkit` 的通用 SARIF 构建能力；OpenAPI、Markdown 和 SARIF 在本项目中分别只是输入或输出适配器，独立核心是跨来源稳定身份与覆盖治理。

## 快速演示（一条命令）

仓库自带两份合成手册：`source.md` 声明了 `upgrade` / `backup` / `rollback` / `verify` 四个主题，`target.md` 少了 `rollback`。一条命令即可看出目标手册少声明了哪一项能力：

```sh
moon run cmd/moon-facet --target native -- markdown examples/manuals/source.md examples/manuals/target.md
```

本机实测输出（退出码 `1` 表示发现缺口）：

```text
examples/manuals/source.md -> examples/manuals/target.md: 3/4 topics covered
- missing topic rollback (Roll back a failed migration)
```

这个示例同时覆盖两种关键行为：`backup` 和 `account-security` 即使翻译、改名或移动章节，只要稳定 ID 不变就不会误报；真正删除 `rollback` 后仍会确定性报告缺失，而不是依赖模糊文本相似度猜测。

## 已实现能力

### 稳定主题身份

在 Markdown 标题末尾标注主题 ID：

```markdown
# Account security {#account-security}
## Backup {#backup}
```

另一份手册可以改名、翻译或移动位置，只要保留相同 ID 就视为已覆盖：

```markdown
## 备份与恢复 {#backup}
# 账户安全设置 {#account-security}
```

普通标题不会被猜测为主题 ID，工具不用标题相似度冒充确定性对应关系。

### 输入适配器

- **Markdown**：解析 ATX 标题中的 `{#topic-id}` 标注，严格模式拒绝格式错误的标注。
- **TSV manifest**：每行 `id<TAB>title`，便于任意语言生成；忽略空行与 `#` 注释，拒绝空字段、非法 ID 与列数错误。
- **JSON 能力清单**：解析 `{"capabilities":[{"id":"...","title":"..."}]}`，非法 JSON、缺字段、类型错误与非法 ID 失败关闭。
- **OpenAPI 3.x / AsyncAPI 2.x**：从 `paths` 或 `channels` 提取每个操作，映射为稳定 topic ID（动词 + 归一化路径，参数段 `{user_id}` 记为 `param-user-id`，全小写、连字符连接）；标题取 `summary`，其次 `operationId`，其次 `verb path`。提取前先对路径项与操作节点做本地 `$ref` 解引用：支持同文档 `#/components/...`、`#/paths/...`、`#/definitions/...` 与相对路径跨文件引用（`./common.json#/...`、`../common/schemas.json#/...`，文件由调用方提供的加载器读取）；`http(s)://` 绝对引用不做相对路径拼接，整段 URL 交给注入的加载器（`remote/` 包按预取文档 + 失败降级的方式提供）。非法 JSON、缺 `paths`/`channels`、重复 `operationId`、非法路径模板、非对象节点、未知动词与失败的 `$ref` 解析全部失败关闭；不引入第三方规范解析器。

### `$ref` 解析错误码

| 错误码 | 含义 | 触发条件 |
| --- | --- | --- |
| `ref-cycle` | 引用链回到已访问目标，存在循环引用 | 沿 `$ref` 解析时命中当前解析栈中的同一文档片段，返回错误而不是无限递归 |
| `ref-missing` | 引用目标不存在，或加载器读不到被引用文件 | JSON Pointer 段在对象上缺键、数组下标越界（如 `#/tags/9`），或跨文件/远程加载返回读取失败；远程失败在消息内带 `remote-unreachable` / `remote-timeout` / `remote-bad-status` / `remote-oversized` / `remote-bad-json` / `remote-unsupported-scheme` / `remote-too-many-redirects` / `remote-private-address` 明细标签，稳定错误码仍是 `ref-missing` |
| `ref-invalid` | 引用或指针格式非法 | `$ref` 不是字符串、指针停在标量上，或数组段不是合法下标（非数字、负数 `-1`、前导零 `01`、追加标记 `-`） |

数组下标按 RFC 6901 处理：非负整数（含 `0`）选中该元素，越界记 `ref-missing`，非数字段/负数/前导零/`-`/溢出 Int32 的超长下标记 `ref-invalid`，不静默跳过。对象空键和尾随空成员片段按 RFC 6901 保留；非空 fragment 未以 `/` 起始时记 `ref-invalid`。

### 远程 `$ref`（`remote/` 包）

`remote/` 为解析器提供可选的 `http(s)` 文档预取：扫描规范字面 `$ref` 中的远程 URL，同一 URL 在一次审计内只抓一次；每篇文档带超时、响应字节上限、非 2xx、非法 JSON 与不可达降级，失败返回带 `remote-*` 明细标签的 `Result` 而不是静默跳过；预取结果通过组合加载器交回同步解析内核。响应体按 chunk 分块累积，每读完一块就核对累计字节，超限立即关闭连接、不再读取剩余体，驻留内存不超过 `max_bytes` 加一个在途 chunk。重定向对 `301/302/303/307/308` 且带 `Location` 的响应做最小跟随：相对路径按当前 URL 解析为绝对，只允许 `http`/`https`，最多跟随 3 跳，重复访问同一 URL（环）直接中止；整段链条共用同一个超时预算，不在跳间重置计时，每跳响应体仍受 `max_bytes` 分块上限约束。超限/超跳/环分别记 `remote-oversized` / `remote-too-many-redirects`。传输只复用工具链自带的 `moonbitlang/core/async/http`（Apache-2.0），未引入第三方 HTTP 库；该包编译到 native / wasm / js，不含 wasm-gc。

对不完全可信的输入应优先调用 `fetch_json_pinned`（native / wasm）。它在 `fetch_json_public` 的字面策略之上再加一层**解析后地址固定**：用 `@socket.Addr::resolve` 解析一次，把解析结果本身对照公网地址策略复核，然后直接连这个已校验的 IP 字面量，不再发生第二次解析——校验过的地址就是连上的地址，DNS 重绑定的时间窗因此关闭。被拒的解析结果记 `remote-private-address`，与普通传输失败区分。HTTPS 的 SNI 与证书主机名仍按 URL 里的原主机名校验，固定下来的 IP 只是传输目的地。

`fetch_json_public` 只看 URL **文本**：它在初始 URL 和每次重定向前拒绝 `localhost`、含用户信息的 authority，以及 IPv4 回环/私网/链路本地/CGNAT/文档段/基准测试段/未指定/组播范围和 IPv6 `::`/`::1` 字面地址，返回 `remote-private-address`。这是 fail-fast 基线，一个解析到私网的域名仍能通过它。

重定向策略是显式参数 `redirects~ : RedirectPolicy`：`Follow`（默认，最多 3 跳）或 `NoFollow`（任何 3xx 直接记 `remote-bad-status`，连 `Location` 都不读）。需要在传输层注入自己的地址策略时，用 `fetch_text_with_dialer(url, dialer~)`；`pinned_tunnel` 就是随包提供的那个拨号器。`fetch_text_pinned` 是 `fetch_json_pinned` 的原文体版本，供 Markdown / TSV 这类非 JSON 文档使用。

**js 后端没有地址固定入口**：core 的 js 后端把整次交换交给宿主运行时，DNS 与 socket 都不在包内，`@socket` 在 js 上也没有类型。因此 `pinned_tunnel` / `fetch_json_pinned` / `fetch_text_pinned` 在 js 上**不导出**（编译期即缺失），而不是降级成只查字面量的假防护。

**固定单一地址的代价**：`Tcp::connect_to_host` 原本会做 Happy-Eyeballs 并行回退，固定一个地址就没有回退了。这里刻意不重试——重试别的地址正是要避免的行为。本机实测 `raw.githubusercontent.com` 的 4 个 AAAA 中有 2 个（`2606:50c0:8001::154`、`2606:50c0:8003::154`）6 秒超时不可达，4 个 A 全部连通（84–1108 ms），因此解析时用 `FavorV4`（无 A 记录时仍回落到 IPv6）。首选地址本身不可达时，结果是超时，不是改连未校验的地址。

**实测范围**：本机在 native / wasm 上用进程内最小 HTTP 服务托管两份互链小 JSON Schema 跑通真实抓取与递归预取，并覆盖 404、非法 JSON、超限响应与不可达降级；js 仅跑纯单元用例。公网探针在 `examples/remote-probe`（`moon run examples/remote-probe --target native|wasm|js`，访问公网与本机回环，CI 不执行），下列公网结果为 2026-12-08 native 本机实测，受控证书端点与地址固定结果见后文 2026-12-09 三后端复测。本地受控 TLS 材料由 `examples/remote-probe/local-certs/` 下的 Python 脚本生成（`cryptography` 51.0.1，本机无 openssl CLI），私钥不入库。

#### 公网远程实测结果（native，2026-12-08）

| 端点 | 场景 | 公开资源大小 | 我方归类 | 结论 |
| --- | --- | --- | --- | --- |
| `https://jsonplaceholder.typicode.com/todos/1` | 合法证书 HTTPS + 200 JSON | 83 字节（Content-Length），解析后 66 字符 | `OK` | **通过**：TLS 握手成功，系统根证书链通过 |
| `https://jsonplaceholder.typicode.com/todos/999999` | 404 | 空体 | `remote-bad-status` HTTP 404 | **通过**：非 2xx 归类正确 |
| `http://api.github.com` | 301 跳转 `https://api.github.com/`，1 跳后最终 200 | 跟随后 2262 字符 JSON | `OK` | **通过**：读取 `Location` 并二次请求，跟随 1 跳后解析最终 200 JSON |
| `http://jsonplaceholder.typicode.com/todos/1` | 明文 HTTP + 200 JSON | 83 字节 | `OK` | **通过**：http scheme 直连 |
| `https://raw.githubusercontent.com/github/rest-api-description/main/descriptions/ghes-3.16/ghes-3.16.json` | 约 10.32 MiB 大响应 | 10,824,159 字节（本机 GET 实测 779 ms 下完） | 边读边判改造后复测 5 次：1 次 `remote-oversized`（4185 ms，命中 1 MiB 上限即中止）；2 次 `remote-unreachable`（`TransportError`，socket 信号量超时）；2 次 `remote-timeout`（30s 预算） | **超限分支已在公网大响应上实测到 `remote-oversized`**；其余几次是本机到 raw.githubusercontent 的传输波动先于超限触发，不是整包读入内存 |

#### 本地受控证书实测（native / Windows Schannel，2026-12-08）

本地 `127.0.0.1` 受控端点分两组。A 组走 `remote.fetch_json`（包内默认 `SystemRoot`）；B 组探针直连 core 客户端，用 `CustomPemFile` 显式信任测试 CA，把「链受信之后主机名与有效期是否仍校验」单独隔离出来。两组都没有使用 `NoVerification`，也没有跳过主机名校验。

**A 组：`fetch_json`，默认系统根校验**

| 本地端点 | 证书场景 | 我方归类 | 结论 |
| --- | --- | --- | --- |
| `https://127.0.0.1:18441/ok` | 测试 CA 签发，SAN 含 `127.0.0.1`/`localhost`，有效期正常 | `remote-unreachable`：链由不受信机构签发 | **拒绝**：私有根不在系统根，链校验生效 |
| `https://127.0.0.1:18442/ok` | 自签名自用，SAN 含 `127.0.0.1`，有效期正常 | `remote-unreachable`：链由不受信机构签发 | **拒绝**：自签根不受信 |
| `https://127.0.0.1:18443/ok` | 测试 CA 签发，SAN 只有 `localhost`（不含 IP） | `remote-unreachable`：链由不受信机构签发 | **拒绝**；链阶段先于主机名检查报错，主机名不符在 B 组隔离验证 |
| `https://127.0.0.1:18444/ok` | 测试 CA 签发，SAN 含 `127.0.0.1`，有效期已过 | `remote-unreachable`：链由不受信机构签发 | **拒绝**；链阶段先于有效期报错，过期在 B 组隔离验证 |
| `http://127.0.0.1:18080/ok` | 明文 HTTP 200 | `OK`（解析后 37 字符） | **通过** |
| `http://127.0.0.1:18080/500` | 本地合成 500 | `remote-bad-status` HTTP 500 | **通过**：500 与 404 同走 non-2xx 分支，归类正确 |

**B 组：直连 core，`CustomPemFile` 信任测试 CA**

| 本地端点 | 证书场景 | 结果 | 结论 |
| --- | --- | --- | --- |
| `https://127.0.0.1:18441/ok` | 测试 CA 签发，SAN 含 `127.0.0.1`，有效期正常 | `OK`，HTTP 200，42 字节 | **通过**：链受信且 SAN 匹配，握手成功 |
| `https://127.0.0.1:18442/ok` | 自签名自用，非测试 CA | `TlsError`：链终止于不受信根 | **拒绝**：自签根不是已信任的测试 CA |
| `https://127.0.0.1:18443/ok` | SAN 只有 `localhost`，按 `127.0.0.1` 连接 | `TlsError`：证书 CN 名与传入值不匹配 | **拒绝**：链受信前提下主机名校验生效 |
| `https://127.0.0.1:18444/ok` | 有效期已过 | `TlsError`：证书不在有效期内 | **拒绝**：链受信前提下有效期校验生效 |

> B 组错误是 core 抛出的原始 `TlsError`；包内 `fetch_json` 把连接/TLS 失败统一包成 `remote-unreachable`（见 A 组）。`fetch_json` 本身不暴露信任根或自定义 CA 入口，B 组是探针直连 core 的取证，不代表包 API 已支持自定义根。

#### 三后端复测（2026-12-09，本机 Windows）

同一套本地受控端点在 native / wasm / js 上各跑一次，补齐此前「wasm/js 未跑受控证书端点」的缺口。

| 组 | native | wasm | js |
| --- | --- | --- | --- |
| A 组 4 个 HTTPS 受控端点（18441–18444） | 4/4 `remote-unreachable`（Schannel 链不受信） | 4/4 `remote-unreachable`（错误文本为 `SChannel status 0x80090325`） | 4/4 `remote-unreachable`（`JsError: "TypeError: fetch failed"`） |
| A 组明文 18080 `/ok` `/500` | 200 / `remote-bad-status` | 200 / `remote-bad-status` | 200 / `remote-bad-status` |
| B 组 `CustomPemFile` 正向（18441） | `OK` 200，42 字节 | `OK` 200，42 字节 | **不可执行**：core 的 `trust` 参数在 JS 后端被标注不支持 |
| B 组自签根 / 主机名不符 / 过期 | 3/3 `TlsError` 分别拒绝 | 3/3 `TlsError` 分别拒绝 | 同上，不可执行 |
| C 组公网 10.32 MiB 大响应 | 本轮 `remote-unreachable`（socket 信号量超时，19455 ms） | **`remote-oversized`，2275 ms**（两次复测均命中） | 本轮 `remote-timeout`（30 s 预算） |

wasm 的错误文本显示本机 wasm 后端同样走 Schannel，而不是此前文档假设的 OpenSSL；这里只记录实测到的错误来源，不对后端实现下更强的断言。js 的负路径已经跑到（四个端点全部失败关闭），缺的是**正向对照**——包内无法注入测试 CA，这是宿主运行时的边界，不是本包可修的缺口。

#### 地址固定与重定向开关实测（2026-12-09，native 与 wasm 结果一致）

| 场景 | 调用 | 结果 | 结论 |
| --- | --- | --- | --- |
| 公网 HTTPS 正向 | `fetch_json_pinned("https://jsonplaceholder.typicode.com/todos/1")` | `OK`，解析后 66 字符 | **通过**：解析→校验→固定→按原主机名做 TLS，整条链在真实公网成立 |
| 公网重定向正向 | `fetch_json_pinned("http://api.github.com")` | `OK`，2262 字符 | **通过**：1 跳到 `https://api.github.com/`，两跳各自解析并固定 |
| 不跟随开关 | 同上，`redirects=NoFollow` | `remote-bad-status: … HTTP 301 (redirects disabled)` | **通过**：显式拒绝被牵到第二个源 |
| 名字门 | `fetch_json_pinned("https://localhost:18441/ok")` | `remote-private-address: localhost` | **拒绝**：字面/名字策略先于建连 |
| **重绑定形状对照** | `fetch_text_with_dialer("http://localhost:18080/ok", dialer=pinned_tunnel)`，关掉字面门 | `remote-private-address: localhost resolved to 127.0.0.1` | **拒绝**：同一个真实可达的本地服务，A 组 `fetch_json` 取到 200（37 字符），这里只剩解析后策略，仍被拒。这就是重绑定防线本身 |
| CLI 公网正向 | `moon-facet inventory <两个 raw.githubusercontent TSV URL> --remote --json` | 3/3 次稳定：`required=3, covered=2`，缺 `export`，退出码 1 | **通过**：与本地文件审计结果一致 |
| CLI 默认不抓取 | 同上但不加 `--remote` | `remote input is disabled by default; pass --remote to fetch …`，退出码 2 | **通过**：默认零网络访问 |

单元测试另覆盖：解析后地址策略的 IPv4/IPv6 判定（含 `::ffff:127.0.0.1` 这类映射地址按内嵌 IPv4 判定）、`pinned_tunnel` 对 `localhost` 抛 `PrivateAddressError`、同一 URL 下普通拨号器成功而固定拨号器被拒的对照、重定向目标被重新判定、`NoFollow` 与 `Follow` 的分支。

#### 能力边界逐项核对

| 能力 | 状态 | 依据 |
| --- | --- | --- |
| 合法证书 TLS 握手 | 通过（native / wasm） | 上表第 1 条与三后端复测 B 组；js 委托宿主 fetch |
| 无效证书拒绝（自签/过期/域名不符） | native / wasm 已实测拒绝；js 负路径已实测、正向对照不可执行 | 三后端复测表：native 与 wasm 的 A/B 两组链不受信、主机名不符、过期均失败；js 四个端点全部 `remote-unreachable`，但 core 的 `trust` 在 JS 后端不支持，无法注入测试 CA 做正向对照；全程未传 `NoVerification`；`fetch_json` 未暴露自定义根入口 |
| DNS 重绑定 / 解析后地址固定 | **通过（native / wasm）** | `pinned_tunnel` 解析一次并连已校验的 IP；重绑定形状对照实验中同一可达服务被拒；js 无此入口（编译期缺失） |
| 重定向策略显式可选 | **通过** | `RedirectPolicy::{Follow, NoFollow}`；`NoFollow` 下 3xx 直接记 `remote-bad-status` 且不读 `Location`；公网与本地各一组用例 |
| 重定向跟随 | 通过（最小实现，3 跳上限 + 环检测） | 跟随 `301/302/303/307/308` 的 `Location`，相对路径按当前 URL 解析，仅允许 http/https；超 3 跳或命中已访问 URL 记 `remote-too-many-redirects`，非 http scheme 记 `remote-unsupported-scheme`；整链共用一个超时预算，每跳仍受 `max_bytes` 分块上限；本地用例覆盖单跳 302、双跳 302→301、超跳、环、`ftp://` 目标；公网 `http://api.github.com` 实测 1 跳到 200 |
| 404 归类 | 通过 | 上表第 2 条 |
| 500 归类 | 通过（本地合成端点） | 上表 A 组末行：`http://127.0.0.1:18080/500` 记 `remote-bad-status` HTTP 500；与 404 同走 non-2xx 分支 |
| 超大响应归类 | 通过（本地用例 + 公网大响应多次命中） | 本地小上限用例覆盖小响应/恰在阈值/超阈值中止；公网 10.32 MiB 资源 2026-12-08 native 命中 1 次，2026-12-09 wasm 两次复测均命中 `remote-oversized`（2275 / 2789 ms）；native 与 js 本轮先受传输波动影响 |
| 大响应内存上限 | **成立（分块边读边判）** | 用 `get_stream` 拿到存活连接后按 chunk 增量读，每块后核对累计字节，超限立即 `close()` 连接、剩余体不再读入；接受部分 ≤ `max_bytes`，外加一个在途 chunk。粗采样进程 WorkingSet 峰值约 11.2–11.8 MiB（15 ms 轮询、含进程基线，未拆出响应体驻留量） |
| 认证头（Bearer/Cookie） | 未实现、未测 | `fetch_json` 未暴露请求头入口 |
| 代理 | 内部已用作拨号接缝，对外未暴露 | `fetch_text_with_dialer` 通过 core 的 `Proxy::custom_tunnel` 注入连接工厂，这是地址固定的实现接缝，不是 HTTP 代理入口；`fetch_json` 仍未透传代理参数；js 后端代理本就不支持 |
| 超时 | 通过（含公网） | 上表第 5 条首轮触发 `remote-timeout` |

CLI 已接入远程输入开关，**默认关闭、默认零网络访问**：`http(s)` 输入路径不加 `--remote` 时直接以退出码 2 拒绝；加了 `--remote` 才走 `fetch_text_pinned`（字面策略 + 解析后地址固定）。`--no-follow` 只在 `--remote` 下有效，单独给出会报错，作用是不跟随重定向。远程输入的格式推断按 URL 路径后缀进行，查询串与 fragment 不参与推断。YAML 规范仍不处理。

```bash
# 默认：拒绝远程输入，不联网
moon-facet inventory https://example.com/required.json ./actual.json
# remote input is disabled by default; pass --remote to fetch …   (exit 2)

# 显式开启：两个公网文档都经解析后地址固定抓取
moon-facet inventory \
  https://raw.githubusercontent.com/Duckweed-yhb/moon-facet/main/examples/manuals/required.topics.tsv \
  https://raw.githubusercontent.com/Duckweed-yhb/moon-facet/main/examples/manuals/delivered.topics.tsv \
  --remote --json

# 开启远程但拒绝被重定向牵引
moon-facet inventory <url> <url> --remote --no-follow
```
- **CLI help 快照**：解析捕获的 `--help` 文本。命令主题 ID 为 `cmd-<command>`，flag 主题 ID 为 `<command>-<flag>`；命令与 flag 名小写、`_` 转 `-`；`<占位符>`、全大写占位词与 `...` 忽略；`--flag|--alt` 按 `|` 展开为多个 flag。空命令名、重复命令、同一命令重复 flag、非法 flag 名、无法识别的裸 token、整份快照无命令全部失败关闭。
- 库 API 可直接传入 `TopicSpec` 数组，对接其他结构化清单。

### 比较与治理

- 单文档对比较：缺失、重复、孤立主题诊断；
- 多文档集合：一份必需清单对多个实现/语言/版本目标，聚合 `covered_in_all` 与 `covered_in_any` 覆盖率，按文档分组报告；
- 基线抑制：人工确认的差异可抑制，原始完整报告保留；不再对应任何问题的条目属于过期抑制，以退出码 2 拒绝；
- 版本生命周期：两次审计之间分类为新增、已解决、仍存在问题，输出覆盖率趋势；仅已解决改进不失败门禁；
- 多基线并排趋势：对多次历史审计记录按主题统计首次出现、最后出现、覆盖次数与逐发布存在曲线，条目按 topic ID 确定性排序，输出文本、JSON 与 SARIF 2.1.0；趋势 SARIF 同时携带 missing、duplicate、orphan 三类结果，按 topic ID 升序、发布下标升序稳定排序；
- 报告格式：文本、JSON、SARIF 2.1.0；所有集合输出按类别、topic ID、所属分组确定性排序。

## 安装

从源码构建：

```sh
git clone https://github.com/Duckweed-yhb/moon-facet
cd moon-facet
moon test
```

作为依赖接入 MoonBit 项目：

```sh
moon add Duckweed/moon-facet@0.4.0
```

**版本口径（2026-12-09 发版时核实）**：注册表已发布 `0.3.0`（2026-12-07）、`0.3.1`、`0.3.2` 与 `0.4.0`（均 2026-12-09，Latest `0.4.0`）。`0.4.0` 在 `0.3.2` 基础上补入解析后地址固定（`pinned_tunnel` / `fetch_json_pinned` / `fetch_text_pinned` / `fetch_text_with_dialer` / `ip_is_public`）、显式重定向策略 `RedirectPolicy` 与 CLI 的 `--remote` / `--no-follow` 开关；`0.3.2` 补入 `fetch_json_public` 公网字面地址策略与 RFC 6901 空成员名语义修复；`0.3.1` 已包含 OpenAPI 3.x / AsyncAPI 2.x 适配器、本地 `$ref` 解析与数组下标、CLI help 快照、多基线并排趋势与 `remote/` 远程预取。发版时点的 `main` HEAD 与该版本一致。README 中“已实现”仍指源码中已落地并有测试覆盖；后续新增能力会先进 `CHANGELOG` 的 `Unreleased` 段，再随下一次发版进入注册表。

## CLI 用法

```sh
# 两份 Markdown 手册
moon run cmd/moon-facet --target native -- markdown source.md target.md
moon run cmd/moon-facet --target native -- markdown source.md target.md --json
moon run cmd/moon-facet --target native -- markdown source.md target.md --sarif
moon run cmd/moon-facet --target native -- markdown source.md target.md --baseline accepted.txt

# 两份清单（.tsv 走 TSV 解析；.json 按形状自动识别能力清单或 OpenAPI/AsyncAPI 规范）
moon run cmd/moon-facet --target native -- inventory required.tsv actual.tsv
moon run cmd/moon-facet --target native -- inventory required.json delivered.json --json
moon run cmd/moon-facet --target native -- inventory required.openapi.json delivered.openapi.json --json

# 一份必需清单对多个目标（实现/语言/版本/手册）
moon run cmd/moon-facet --target native -- collection required.tsv zh.tsv en.tsv --sarif

# 两次发布之间的生命周期差异
moon run cmd/moon-facet --target native -- diff required.tsv prev.tsv curr.tsv --json

# 多次发布的并排覆盖趋势
moon run cmd/moon-facet --target native -- trend required.tsv v1.tsv v2.tsv v3.tsv --json
moon run cmd/moon-facet --target native -- trend required.tsv v1.tsv v2.tsv --sarif

# 两份 CLI help 快照（命令与 flag 能力清单）
moon run cmd/moon-facet --target native -- help-snapshot required.txt actual.txt --json
```

旧版双文件形式仍保留：不带子命令时按扩展名自动探测 Markdown/清单，`--inventory` 显式指定清单。

构建后的独立程序使用稳定退出码：

- `0`：覆盖完整，或生命周期差异中仅有已解决改进；
- `1`：发现审计问题，或生命周期中存在新增/仍存在问题；
- `2`：参数、文件读取、清单格式、主题标注错误，或基线过期。

`scripts/check_cli.py` 会在独立进程中验证三种退出码、JSON 字段、SARIF 规则与确定性排序。

端到端耗时口径（本机 2026-12-08，Windows，含 `moon build` 在内，不混列冷热态）：三个验收脚本在已构建的树上合计 4.9 s（`check_cli.py` 3.8 s / `check_bilingual_corpus_test.py` 0.9 s / `check_release.py` 0.2 s）；`moon clean` 后的首次 `check_cli.py` 为 5.8 s；`moon fmt --check` + `check --target all` + `test --target all` 在热树上 10.7 s，紧随冷构建之后跑完整套测试为 18.5 s。14 MB 规范的 native CLI 自比较墙钟：热态约 3.6–8.6 s、冷跑（含增量构建）约 7.2–9.8 s，随机器负载与页缓存浮动。数字只作量级参考，不混列冷热态与后端；14 MB 规范的分后端样本单列在语料评估文档。

## CI 集成

- SARIF 2.1.0 可直接进入代码扫描面板；每条结果携带 ruleId、topicId、工件位置与问题类别。
- JSON 报告包含来源/目标文档、必需与已覆盖数量、逐条问题及其所属文档。
- 集合与生命周期输出适合在版本流水线中跟踪跨版本覆盖率趋势。
- 错误输入失败关闭：格式错误的清单不会返回 `clean`。

## 真实语料验证

对于采用 `README.md` / `README_EN.md` 约定的大型公开仓库，可先审计目录级双语文件覆盖：

```sh
python scripts/check_bilingual_corpus.py path/to/corpus --require-pairs 100 --json
python scripts/check_bilingual_corpus_test.py
```

该适配器只负责文件发现，不把文件名配对冒充正文语义一致。`doocs/leetcode` 的固定 commit、许可证边界、复现统计与已知限制见 [`参赛资料/公开语料评估-doocs-leetcode.md`](./参赛资料/公开语料评估-doocs-leetcode.md)。

OpenAPI 适配器已在 OAI 公开示例 `petstore.json`（固定 commit、CC BY 4.0 / 文档内声明 MIT）上跑过自比较与裁剪缺失回放，统计、映射 ID 与限制见 [`参赛资料/公开语料评估-openapi-petstore.md`](./参赛资料/公开语料评估-openapi-petstore.md)。语料内容不复制进仓库。

跨版本趋势已在 `github/rest-api-description` 两份日期归档规范（2022-11-28 与 2026-03-10，固定 commit、MIT）上接入 `trend` 流程实测：1288 个操作双向比较与两版本并排趋势均干净，操作面零漂移；本地 `$ref` 解析在两份规范上全树清点成功（10943 / 10939 处，无循环、无缺失）。固定 commit、复现命令、统计、解析耗时与后端限制见 [`参赛资料/公开语料评估-github-rest-versions.md`](./参赛资料/公开语料评估-github-rest-versions.md)。

```sh
# 以 2022 归档为必需清单，两份归档为发布点（语料下载到临时目录，不入库）
moon run cmd/moon-facet --target native -- trend v2022.json v2022.json v2026.json --json
```

## 发布状态

- **源码可用**：GitHub 仓库 `https://github.com/Duckweed-yhb/moon-facet` 包含全部实现与测试。
- **Mooncakes 发布**：`0.4.0` 于 2026-12-09 发布到 Mooncakes，注册表现有四个版本：`0.3.0`（2026-12-07）、`0.3.1`、`0.3.2` 与 `0.4.0`（均 2026-12-09，Latest `0.4.0`）。`0.4.0` 对应 CHANGELOG `[0.4.0]` 段，在 `0.3.2` 之上补入解析后地址固定、显式重定向策略与 CLI 远程开关；可用 `moon add Duckweed/moon-facet@0.4.0` 安装。

## 验证

```sh
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all
```

当前 Native 共有 103 项测试；js 78 项、wasm 94 项、wasm-gc 72 项（2026-12-09 本地四目标复测，全部通过）。四个后端使用相同的纯计算审计内核，Native 额外验证文件 CLI 与进程验收；`remote/` 包仅编译到 native / wasm / js，其本地 HTTP 服务抓取用例在 native / wasm 上运行，地址固定相关用例同样只在 native / wasm 上编译。

CI（`.github/workflows/ci.yml`）实际覆盖：`target-matrix` 作业在 native / js / wasm / wasm-gc 四个目标上分别跑 `moon fmt --check`、`moon check --target <target> --deny-warn`、`moon build --target <target>`、`moon test --target <target>`；`demo` 作业跑 `moon run examples/demo --target native`，并依次执行 `check_cli.py`、`check_bilingual_corpus_test.py`、`check_release.py` 三个 Python 验收脚本。CI 不访问公网：`remote/` 的抓取用例只打进程内本地服务，`examples/remote-probe` 探针（公网与本地受控证书端点）不由 CI 运行；js/wasm-gc 的 14 MB 大文件读取仍未覆盖（见“当前边界”）。

## 包结构

| 包 | 职责 |
|---|---|
| `audit/` | 稳定主题身份、跨文档/集合比较、基线、生命周期差异、报告渲染与同步 `$ref` 解析内核 |
| `remote/` | 可选的 `http(s)` `$ref` 预取：超时、字节上限、失败降级、单次审计内按 URL 缓存，并组合出解析器加载器（native / wasm / js） |
| `cases/` | 可复现的双语迁移手册遗漏回放 |
| `parse/` | Markdown ATX 标题和章节正文长度解析 |
| `model/` | 共享节点池、层级图和跨视图对齐模型 |
| `metric/` | 正文长度、占比、子节点数和深度 |
| `render/` | ASCII 层级树 |
| `examples/demo` | 单文档结构分析与双手册覆盖审计演示 |

## 适用场景

1. 用户手册与管理员手册必须共同覆盖安全、备份和迁移主题；
2. 多语言手册章节改名或移动后仍需保持主题对应；
3. API/产品能力清单在多个实现、语言或版本之间保持覆盖；
4. 新版本文档必须覆盖上一版本规定的迁移说明，跨版本跟踪新增与已解决缺口。

## 当前边界

- 内置解析器覆盖 Markdown ATX 标题标注、TSV manifest、JSON 能力清单、OpenAPI 3.x / AsyncAPI 2.x 与 CLI help 快照；本地同文档与相对路径 `$ref` 已解析，循环引用与缺失目标以稳定错误码失败关闭；`remote/` 包支持进程内本地 HTTP 实测过的 `http(s)` 预取，公网合法证书握手与 404/500 归类已在探针中实测，native 与 wasm 上链不受信、主机名不符、过期证书均被拒绝，js 四个受控端点全部失败关闭但正向对照不可执行（core 的 `trust` 在 JS 后端不支持）；重定向按最小实现跟随（3 跳上限、环检测、整链共享超时与分块上限）并可显式关闭；native / wasm 提供解析后地址固定以闭合 DNS 重绑定窗口，js 无此入口；认证头未接入，core 的 proxy 参数只用作内部拨号接缝、未作为 HTTP 代理入口暴露；响应体分块边读边判 `max_bytes`、超限即断连，`fetch_json` 未暴露自定义根入口；CLI 已接入 `--remote` / `--no-follow`，默认不抓取。跨版本趋势已在 GitHub REST 归档规范上实测（操作面零漂移）；schema/参数级差异仍只覆盖适配器取到的操作面，响应与参数内部结构不参与覆盖判断，YAML 规范不处理（见语料评估文档）。
- **js 后端文件 IO**：`moonbitlang/core/async/fs` 的读取 FFI 只条件编译到 native 与 wasm，js 目标编译报 `Value read_text not found in package fs`，14 MB 级规范无法从宿主读入；js 仅在内存测试套件中跑同一纯计算内核，小样本可比、大文件不可比（不是内存受限或耗时不可接受）。
- 不判断正文内容是否正确或充分，不验证翻译质量；
- 不使用大模型或模糊语义匹配；
- 大型语料的目录级文件配对由独立 Python 薄适配器完成；
- 公开语料不内置进仓库；复现实验必须固定上游 commit 并记录许可证；
- 不宣称能够验证正文语义正确性。

与普通目录生成器的区别是：`moon-facet` 的核心产物不是单文档目录，而是多个清单之间可进入 CI 的稳定覆盖关系、缺口与版本趋势报告。

## 许可证

MIT。
