# GPT-6.3-Astra 协同顾问与子代理 (`astra-advisor`)

本插件将本机已登录的 Codex CLI（默认 `gpt-6.3-astra`，亦支持通过环境变量 `ASTRA_ADVISOR_MODEL` / `--model auto` 切换到用户配置的任意模型，直接消耗本地 Codex 额度）接入 Antigravity，让主代理在合适时机自动与之协同工作。

## 能力与默认策略

- **常规协作（默认 `xhigh`，可通过 `ASTRA_ADVISOR_EFFORT` 覆盖）**：方案评审、第二视角建议、常规代码/文档审查打分、一般子代理任务委派。
- **严格与破局（默认 `ultra`，可通过 `ASTRA_ADVISOR_STRICT_EFFORT` 覆盖）**：重大交付终审打分、高风险架构决策、主代理遇阻/卡壳时询问具体执行路径。
- **权限边界清晰**：
  - `review` / `advise` / `unblock` / `git-review` 强制 `read-only`（只读看全项目、不误改文件）；
  - `execute` / `fork` 默认 `workspace-write`（Git 仓库支持 `--worktree` 隔离并行分支）；`resume` 默认 `read-only`（需要写入时显式声明 `--sandbox workspace-write` 或 `--inherit-sandbox`）。

## 启用与停用

在 Antigravity 的自定义插件页即可一键开启或关闭本插件；关闭后常驻规则与 Skill 同时停用。
