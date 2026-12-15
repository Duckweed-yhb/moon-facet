# 发布三点自检证据（2026-12-16）

- **命令**：`python scripts/check_release.py`
- **版本串**：`0.6.2`（修复 `scripts/check_release.py` 后首次真跑通的版本；0.6.3 发版后按同一命令复跑）
- **结果**：三项全 `PASS`，退出码 `0`
- **完整输出**：[`01-check-release.log`](./01-check-release.log)
- **token 来源**：仅从环境变量 `GITHUB_TOKEN` 或 `GH_TOKEN` 读取，由人在本机运行时提供；脚本不读取文件中的 token，不把 token 写入日志、证据目录或任何文件，也不打印 token。

## 修复内容

`scripts/check_release.py` 把两个仓库名拆开：

- `MOONCAKES_REPO = "Duckweed/moon-facet"`：给 `moon view Duckweed/moon-facet` 的 `Latest` 检查使用；
- `GH_REPO = "Duckweed-yhb/moon-facet"`：给 GitHub Releases API `GET https://api.github.com/repos/<GH_REPO>/releases/tags/v<version>` 使用。

失败信息会带上实际请求 URL 与 HTTP 状态码，并区分 `401`（token 无效或未授权）与 `404`（仓库/路径或 Release 不存在）。无 token 时仍打印 `SKIP no-token` 并跳过 GitHub Release 项，其余两项照跑，不会静默通过。

## 复跑步骤

1. 在仓库根目录设置 token 环境变量（示例，不要把值写进仓库或证据文件）：

   ```powershell
   $env:GITHUB_TOKEN = "<your-token>"
   ```

2. 运行：

   ```sh
   python scripts/check_release.py
   ```

3. 期望看到三项 `PASS`：

   ```text
   PASS tag v0.6.2 annotated at HEAD 015fdd845ecb
   PASS GitHub Release v0.6.2 body length 938 (> 200)
   PASS registry Latest 0.6.2
   release metadata synchronized at 0.6.2
   release check passed at 0.6.2: tag / GitHub Release / registry consistent
   ```

   退出码为 `0`。

4. 无 token 时运行会打印：

   ```text
   SKIP no-token: GitHub Release check skipped (set GITHUB_TOKEN or GH_TOKEN)
   ```

   其余 tag 与 registry 两项照跑；只有这三项对应的检查全部没有失败时才退出 `0`。
