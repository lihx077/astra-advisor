# GPT-6.3-Astra 协同顾问与子代理 (`astra-advisor` v1.3.0)

本插件将本机已登录的 Codex CLI（默认 `gpt-6.3-astra`，亦支持通过 `ASTRA_ADVISOR_MODEL` / `--model auto` 切换到任意模型，直接复用本地 Codex 额度）深度集成到 Antigravity 官方界面中，让主代理在合适时机自动与之协同工作。

## 核心能力

- **8 种协作模式**：
  - `review` / `git-review`：独立审阅与 0–100 五维打分（强制 `read-only`；支持 `--profile code/plan/report/ic-report/paper` 与零依赖直读 `.docx` 设计/实验报告，区分调用成功 `ok` 与质量门禁 `review_passed`，拦截含 `critical` 的通过结论）；
  - `advise` / `unblock`：关键决策前第二视角评审、卡壳时用 `ultra` 档求助具体破局步骤；
  - `execute` / `fork` / `resume`：可读写子代理（默认 `workspace-write`，支持 `--worktree` 隔离并行、`--add-dir` / `--keep-mcp`、经用户明确授权可加 `--full-access` 脱离沙箱，并基于 `thread_id` 支持连续多轮对话）；
  - `loop`：受控自动“执行 → 本地验证 → 独立审查 → 续接返工”闭环（默认最多 2 轮，硬上限 3 轮）。
- **零额度工具**：`--doctor` 环境自检、`--stats` 脱敏用量与平均分统计、`--dry-run` 命令预演。

## 启用与停用

在 Antigravity 的自定义插件页即可一键开启或关闭本插件；关闭后常驻规则与 Skill 同时停用。
