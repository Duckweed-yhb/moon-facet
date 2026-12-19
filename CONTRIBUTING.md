# 维护与贡献约定

本仓是 `Duckweed/moon-facet`。完整门禁命令见 `README.md` §验证；本期贡献与验证摘要见 `CONTRIBUTION.md`。

## 改了规则或输出之后

- 先在仓库根目录运行：

  ```sh
  python scripts/check_sarif_report.py
  ```

  它会按 code scanning 的同一条命令重新生成并校验仓库根的 `capability-gaps.sarif`（本机当前结果：exit 0、1 条结果 `missing:restore-point`、779 字符）。把重新生成的 `capability-gaps.sarif` 与代码改动**一并提交**。
- CI 会重新生成并用 `git diff --exit-code -- capability-gaps.sarif` 断言不漂移：`.github/workflows/ci.yml` 的 `demo` / `windows-cli` 作业与 `.github/workflows/code-scanning.yml` 都会检查；漂移即红，**不许加 `|| true`** 绕过。
- 若 SARIF 因环境差异不稳定（路径分隔符、换行、时间戳、结果顺序等），先修稳定性——固定 schema 版本、POSIX 路径、LF 换行、确定性排序——再重新生成并提交样例，不要放宽断言。
- 提交前至少跑：`moon fmt --check`、`moon check --target all --deny-warn`、`moon test --target native|wasm|wasm-gc|js`、`python scripts/check_cli.py`、`python scripts/check_sarif_report.py`、`python scripts/check_e2e_corpus.py`。
