# 本期贡献与验证（moon-facet）

一页读完：这个项目本期做了什么、怎么验证、边界在哪。数字均为本机实测，随源码更新重记。

## 赛前基线

0.3.0 已发布版具备：`markdown` / `inventory` / `collection` / `diff` 四个子命令、三种退出码（0 干净 / 1 有问题 / 2 用法或输入错误或基线过期）、SARIF 2.1.0 输出、多文档集合覆盖率聚合、基线抑制与过期基线拒绝、版本生命周期与并排趋势；适配器覆盖 OpenAPI 3.x、AsyncAPI 2.x、CLI `--help` 快照、双语语料目录；本地 `$ref` 解析支持同文档片段与相对路径跨文件引用。这一层已经"能审"，但 `$ref` 只走到对象：指针一旦要进数组就整体报非法，真实规范里数组下标是常态。

## 本期新增（按公开能力列）

1. **`$ref` 指针支持数组下标（RFC 6901）**：非负整数段选中该元素；越界记 `ref-missing`；非数字段、前导零 `01`、追加标记 `-`、溢出 Int32 的超长下标记 `ref-invalid`。边界不静默跳过，错误码沿用既有的稳定三码，调用方无需新分支。
2. **7 条针对性单测**：正例选中、越界、非数字、`-`、前导零、溢出、经数组下标的循环引用——最后一条保证数组路径也走同一套循环检测，不会因为换了节点类型就绕开。
3. **端到端耗时口径改成区间**：README 现在给的是"已构建树上合计 4.9 s / 冷仓首次 5.8 s / 热树门禁 10.7 s / 冷构建后完整测试 18.5 s"，并明确标注含不含构建、冷热态分开，不再用一个孤立的秒数代表全部。
4. **文档与错误码表同步**：中英文 README 的错误码表把"数组下标不支持"改成实际行为，新增一句 RFC 6901 的判定说明。

## 验证命令与实测数字

```
moon fmt --check                       # 无改动
moon check --target all                # native/js/wasm/wasm-gc 全通过
moon test --target all                 # native 76/76，js/wasm/wasm-gc 各 67/67
python scripts/check_cli.py            # exit 0，clean=0 / gap=1 / input & stale-baseline=2，JSON 与 SARIF verified
python scripts/check_bilingual_corpus_test.py   # bilingual corpus adapter: ok
python scripts/check_release.py        # release metadata synchronized at 0.3.0
```

耗时（Windows，本机 2026-12-08）：`check_cli.py` 3.8 s（热树）/ 5.8 s（`moon clean` 后首次）、`check_bilingual_corpus_test.py` 0.9 s、`check_release.py` 0.2 s；热树门禁 10.7 s，冷构建后完整四后端测试 18.5 s。

14 MB 规范的解析耗时另有分后端单列表（`参赛资料/公开语料评估-github-rest-versions.md`）：native 探针 5 次采样 2447—3040 ms，min/median/mean/max 全列；本轮复测 native CLI 自比较冷跑 7.19 s（含增量构建）、热态 3.62 / 3.80 / 3.77 s，连同早先批次给出热态 3.6–8.6 s、冷跑 7.2–9.8 s 的浮动区间，均不与上面的端到端口径混列。

## 一处过程说明

数组下标的真实曝光量不是靠猜：本期先写了一个临时探针 `cmd/ref-probe` 逐份规范清点引用，确认统计口径后按探针自己声明的约定删除，未进入提交；仓库里不保留一次性调试入口。

## 未覆盖边界

- **远程引用**：`http(s)://` 的 `$ref` 不抓取；YAML 规范不处理，只做 JSON。
- **js 后端的文件 IO**：14 MB 级语料无法在 js 目标读入。固化原因：`moonbitlang/core/async/fs` 的读取 FFI 只条件编译到 native 与 wasm，js 目标编译报 `Value read_text not found in package fs`（并伴 `unused_try` 警告），规范文件无法从宿主读进内存；不是内存受限或耗时不可接受。js 仅在内存测试套件里跑同一纯计算内核，小样本可比、大文件不可比。
- **语义级一致性**：双语语料适配器只做文件发现与配对，不判断正文语义是否等价；文件名配对不等于内容翻译正确。
- **适配器覆盖面**：只做 OpenAPI / AsyncAPI / `--help` 快照 / 双语目录四类，其他规格体系（如 protobuf、GraphQL SDL）未接入。
- **测试计数差异**：native 76 vs 其余 67 的差额来自文件 CLI 与进程验收用例，纯计算内核在四后端一致。
