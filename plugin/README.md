# GPT-6.3-Astra 双 AI 协同与子代理 (`astra-advisor` v1.4.0)

本插件将本机已登录的 Codex CLI（默认 `gpt-6.3-astra`，亦支持通过 `ASTRA_ADVISOR_MODEL` / `--model auto` 切换到任意模型，直接复用本地 Codex 额度）深度集成到 Antigravity 官方界面中，让主代理在合适时机主动分工协作。

## 核心能力

- **真正用起来的子代理与多轮协作（默认 `high` 档 + 默认会话持久化）**：
  - `execute` / `fork`：直接委派 6.3 写独立模块、脚本、测试、重推理算法或专业文章/报告改写（默认 `workspace-write`，支持 `--profile`、`--add-dir`、`--worktree`，经授权可 `--full-access`）；
  - `resume`：几乎所有常规模式均默认返回 `thread_id`，随时在原上下文多轮追问、微调或让 6.3 直接动手修（默认 `read-only`，写需 `--sandbox workspace-write`）。
- **回归初心的实用把关 vs 严格审计**：
  - `advise` / `review`（默认实用档 `high` + 门禁 `75`）：聚焦**去除明显硬伤、核对需求、提升品质与去 AI 味（改得像真人做的）**；支持 `writing / report / ic-report / paper / plan / code` 专项画像、零依赖直读 `.docx`（含合并表头与常用 OMML 公式）以及 `--review-note` 独立审阅背景通道（防正文被括号和免责注释污染）；
  - `--strict`（`ultra` + 门禁 `85`）：专用于高风险代码或发版前红队审计；
  - `unblock`（`ultra`）：疑难报错与卡壳破局；
  - `git-review` / `loop`：原生 Git diff 审查与受控自动返工闭环（上限 3 轮）。
- **零额度工具**：`--doctor` 环境自检、`--stats` 独立用户状态目录受锁脱敏统计、`--dry-run` 预演。

## 启用与停用

在 Antigravity 的自定义插件页即可一键开启或关闭本插件；关闭后常驻规则与 Skill 同时停用。
