# GPT-6.3-Astra 协同顾问与子代理 (`astra-advisor` v1.3.2)

本插件将本机已登录的 Codex CLI（默认 `gpt-6.3-astra`，亦支持通过 `ASTRA_ADVISOR_MODEL` / `--model auto` 切换到任意模型，直接复用本地 Codex 额度）深度集成到 Antigravity 官方界面中，让主代理在合适时机自动与之协同工作。

## 核心能力

- **8 种协作模式**：
  - `review`：独立审阅与 0–100 五维打分（强制 `read-only`；支持 `--profile code/plan/report/ic-report/paper`、零依赖直读 `.docx`（兼容 Transitional/Strict OOXML、内容控件、有界表格与常用 OMML 数学结构，对不支持公式显式标记 `MATH_PARTIAL/UNPARSED`），区分调用成功 `ok` 与独立质量门禁 `review_passed`，拦截重复键 / 非有限数值与含 `critical` 的通过结论，支持 `critical/major/minor/nit` 级别与 `--fail-on-gate`）；
  - `git-review`：调用原生 `codex exec review` 对 Git 差异做自由格式审查（强制 `read-only`）；
  - `advise` / `unblock`：关键决策前第二视角评审（支持 `--profile` 与 `--structured`）、卡壳时用 `ultra` 档求助具体破局步骤（强制 `read-only`）；
  - `execute` / `fork`：可读写子代理（默认 `workspace-write`，`execute` 支持 `--add-dir`，Git 仓库支持 `--worktree` 严格归属核验，经用户明确授权可加 `--full-access` 脱离沙箱）；
  - `resume`：基于 `thread_id` 连续多轮对话或返工（**默认 `read-only`**，写权限需显式加 `--sandbox workspace-write`、`--inherit-sandbox` 或经授权的 `--full-access`）；
  - `loop`：受控自动“执行 → 可选显式授权宿主验证（`--verify-arg`/`--verify-cmd` + `--allow-host-verify`，最小环境变量白名单，默认仅向复审传递退出码与状态）→ 独立新会话审查（保留文本附件与不可变图片快照）→ 续接返工”闭环（默认最多 2 轮，硬上限 3 轮，支持包装器托管 `--worktree` 与 `--fail-on-gate`）。
- **零额度工具**：`--doctor` 环境自检、`--stats` 独立用户状态目录受锁脱敏累计统计（含审查通过率与 Token 汇总）、`--dry-run` 命令预演。

## 启用与停用

在 Antigravity 的自定义插件页即可一键开启或关闭本插件；关闭后常驻规则与 Skill 同时停用。
