# 证据：wasm-gc 的解析路径与真实文件读取限制（0.6.0）

## 事实

`moonbitlang/core/async/fs` 与 `moonbitlang/core/async/stdio` 在 core 的 `moon.pkg` 里把实现与 import 限定在 `native` / `wasm`，`wasm-gc` 目标没有宿主文件 IO。因此 `examples/spec-probe <file>` 在 wasm-gc 上退出码 2：`read-error: file mode needs host file IO, which wasm-gc does not have (core async/fs is gated to native / wasm); use --synthetic <chars> instead of …`。这是上游运行时的能力缺口，不是本库的缺陷；本库没有自建 IO 假装能读。

## 用同一条解析路径取证（`--synthetic`，不碰宿主 IO）

`synthetic` 模式在内存里生成 14,400,000 字符（读取后 14,406,342 字节）的等价文档，跑的是与文件模式相同的「JSON 解析 → `$ref` 全树遍历 → 操作映射」（加 `schema` 参数时再展开到参数/请求体/响应字段）。三个后端的计数逐项相同：

| 后端 | 命令 | 退出码 | bytes | topics | refs | refsResolved | refFailures | ms | 日志 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| native | `spec-probe --synthetic 14400000 schema` | 0 | 14,406,342 | 7,665 | 2,555 | 2,555 | 0 | 32,869 | [`spec-probe-synthetic-native.log`](./spec-probe-synthetic-native.log) |
| wasm | 同上 `--target wasm` | 0 | 14,406,342 | 7,665 | 2,555 | 2,555 | 0 | 28,820 | [`spec-probe-synthetic-wasm.log`](./spec-probe-synthetic-wasm.log) |
| wasm-gc | 同上 `--target wasm-gc` | 0 | 14,406,342 | 7,665 | 2,555 | 2,555 | 0 | 8,031 | [`spec-probe-synthetic-wasm-gc.log`](./spec-probe-synthetic-wasm-gc.log) |

## 真实 14 MB 归档（文件模式）

| 后端 | 命令 | 退出码 | 结果 | 日志 |
| --- | --- | --- | --- | --- |
| native | `spec-probe _build/spec-corpus/api.github.com.2022-11-28.json` | 0 | 1,288 操作、10,943 引用全解析、1,869 ms | [`spec-probe-file-native.log`](./spec-probe-file-native.log) |
| wasm | 同上 `--target wasm` | 0 | 1,288 操作、10,943 引用全解析、2,337 ms | [`spec-probe-file-wasm.log`](./spec-probe-file-wasm.log) |
| wasm-gc | 同上 `--target wasm-gc` | **2** | `read-error: file mode needs host file IO, which wasm-gc does not have …` | [`spec-probe-file-wasm-gc.log`](./spec-probe-file-wasm-gc.log) |

所以：**wasm-gc 的解析路径可跑且与 native / wasm 同结果；真实文件读取在 wasm-gc 不可用，原因是 core 未提供宿主文件 IO。**

## 宿主注入方案的评估结论（本轮不做）

要让 wasm-gc 目标读到真实归档，只有两条路：

1. **改 core**：给 `async/fs` / `async/stdio` 补 wasm-gc 的宿主 IO 绑定。属上游改动，不在本仓范围。
2. **宿主把内容传进来**：本库的纯计算入口 `parse_api_spec_inventory(text)` 本身编译到 wasm-gc，宿主（例如 JS 嵌入方）可以把文档字符串传给这份 wasm-gc 模块。但仓内现有的 `moonrun` 运行方式没有能传 14 MB 字符串的入口：wasm-gc 上没有 stdin，命令行参数在 Windows 上总长上限约 32 KB，远小于 14 MB。

评估结论：在当前工具链下没有**可复现**的宿主注入路径，所以本轮不做、不写假入口；等 core 支持 wasm-gc 宿主 IO 或提供能在 wasm-gc 上运行的 stdin/文件宿主接口后再解锁。该限制记在 `docs/COMPLIANCE.md` §1.5，类别是「上游限制，非本库缺陷」。
