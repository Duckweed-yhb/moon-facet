# 验收终检复跑证据（2026-12-16）

- **版本串**：`0.6.4`；**HEAD**：0.6.4 发布提交（由 `git rev-parse v0.6.4^{}` 确认，tag `v0.6.4`）；`01-gates.log` / `02-release-selfcheck.log` 是 0.6.3（`ca6730…`）基线的记录，`03-gates-0.6.4.log` 是 0.6.4 发布提交上的重跑
- **取证时间**：2026-12-16
- **文件**：
  - `01-gates.log`：本轮验收门禁的命令、退出码与首行输出（含 CI #46 六个作业名与 code scanning #16）
  - `02-release-selfcheck.log`：`python scripts/check_release.py` 带 `GITHUB_TOKEN` 的完整输出（三项全 PASS，exit 0；不含 token）
  - `03-gates-0.6.4.log`：0.6.4 发布提交上重跑的四目标 `check --deny-warn` / `test` 与 `moon fmt --check` 的退出码与实际计数（124 / 89 / 109 / 81，失败 0）
- **token 来源**：仅从环境变量 `GITHUB_TOKEN` 或 `GH_TOKEN` 读取，由人在本机运行时提供；token 不写入任何文件、日志或证据目录。
- **复跑命令**（仓库根目录）：

  ```sh
  moon fmt --check
  moon check --target native --deny-warn
  moon check --target js --deny-warn
  moon check --target wasm --deny-warn
  moon check --target wasm-gc --deny-warn
  moon test --target native
  moon test --target js
  moon test --target wasm
  moon test --target wasm-gc
  # 带 token（PowerShell：$env:GITHUB_TOKEN = "..."）
  python scripts/check_release.py
  # 无 token（把 GITHUB_TOKEN / GH_TOKEN 置空）——必须打印 SKIP no-token
  python scripts/check_release.py
  python scripts/check_sarif_report.py
  python scripts/check_e2e_corpus.py
  ```

- **预期结果**：`moon fmt --check` exit 0；四目标 `check --deny-warn` exit 0；四目标 `test` 为 native 124 / js 89 / wasm 109 / wasm-gc 81；`check_release.py` 带 token 三项 PASS、无 token 打印 `SKIP no-token` 且 exit 0；`check_sarif_report.py` 与 `check_e2e_corpus.py` exit 0。
- **CI 证据**：CI #46（run `49509089425`，head `ca67302`）六个作业全 success：`windows-cli`（13 步）、`target-matrix (native)`、`target-matrix (js)`、`target-matrix (wasm)`、`target-matrix (wasm-gc)`、`demo`（10 步）；code scanning #16（run `49509089426`）`capability-sarif` success。0.6.4 发布提交（仅文档改动）的同 workflow run 见 GitHub Actions 页。
- **环境说明**：`01-gates.log` 与三份 Python 脚本的输出来自执行方沙箱（该环境不允许直接启动 `python` 子进程，脚本记录沿用同一 HEAD 上实际运行的完整结果）；`03-gates-0.6.4.log` 由维护者在本机（Windows 11 / moon 0.1.20261126 / moonc v1.0.0-rc1+3c0520448）于 0.6.4 发布提交上重跑并直接写盘。
