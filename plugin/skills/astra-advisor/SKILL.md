---
name: astra-advisor
description: >-
  Collaborate with local Codex CLI (gpt-6.3-astra or user-configured Codex model)
  as a multi-turn delegable subagent (execute/resume/fork), practical peer editor
  & reviewer (code/plans/articles/design & IC reports, direct .docx reading,
  anti-AI-isms, out-of-band --review-note), unblocking troubleshooter, or bounded
  review-fix loop.
---

# GPT-6.3-Astra 双 AI 分工协同与子代理指南（v1.4.1）

本 Skill 通过零第三方依赖脚本 [ask_astra.py](./scripts/ask_astra.py) 直接调用本机已登录的 Codex CLI（默认模型 `gpt-6.3-astra`，亦支持 `--model auto` 或环境变量覆盖，直接复用本地 Codex 额度）。

**v1.4.1 协同原则**：让 6.3 成为**并肩干活、可连续多轮对话的高水平搭档**——日常默认 **`high`** 档响应快且省额度，常规模式默认持久化 `thread_id` 随时 `resume` 续聊；把关坚持**“抓大放小、绝不放水”**（既深挖硬伤、证据链、结构主线、盲区反例与去 AI 味，又保留作者亮点并给出具体改写示范，不吹毛求疵、不敷衍放水）；派活交接写清目标、已知上下文与禁动边界，外部背景走 `--review-note`，绝不污染正文。

脚本路径（跨平台）：
- **Windows (PowerShell)**: `python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py"`
- **macOS / Linux**: `python3 "$HOME/.gemini/config/plugins/astra-advisor/skills/astra-advisor/scripts/ask_astra.py"`

## 零额度诊断与统计

```powershell
# 环境与 CLI 能力自检
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" --doctor

# 查看累计调用次数、通过率、平均分与 Token 消耗（独立状态目录，不含代码或路径）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" --stats
```

## 8 种模式与默认策略

| 模式 (`--mode`) | 用途 | 默认推理强度 | 沙箱策略 | 默认输出与门禁 | 会话持久化 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `execute` | **可执行子代理**：独立写模块/脚本/测试、长文起草或专业润色（支持 `--profile` 与 `--add-dir`） | `high`（`--strict` 升 `ultra`） | 默认 **`workspace-write`** | 改动与验证汇报 | **默认是**（返回 `thread_id`） |
| `resume` | **多轮连续协作**：基于任意 `thread_id` 追问讨论、微调或继续返工 | `high`（`--strict` 升 `ultra`） | **默认 `read-only`**（写需 `--sandbox workspace-write` / `--inherit-sandbox`） | 续接回复 | **默认是**（UUID 严格核对） |
| `fork` | 从已有 `thread_id` 分叉独立尝试另一方案（支持 `--worktree`） | `high`（`--strict` 升 `ultra`） | 默认 **`workspace-write`** | 分叉改动汇报 + 经核验 `worktree_path` | **默认是**（校验新旧 ID 不同） |
| `advise` | 创作润色、去 AI 味建议、架构权衡与第二视角（支持 `--profile`、`--review-note`） | `high`（`--strict` 升 `ultra`） | **强制 `read-only`** | 直接实用建议（`--structured` 可 JSON） | **默认是**（`--ephemeral` 可关闭） |
| `review` | 代码/方案/**文章/设计报告/IC 实验报告/论文**把关与 0–100 评分（支持 `--profile`、`.docx`、`--review-note`） | `high`（`--strict` 升 `ultra`） | **强制 `read-only`** | 强校验 JSON + `review_passed`（默认门禁 `75`，`--strict` `85`；可选 `--fail-on-gate`） | **默认是**（`--ephemeral` 可关闭） |
| `unblock` | 卡壳破局、疑难根因诊断、询问怎么执行 | **`ultra`** | **强制 `read-only`** | 强校验执行步骤 JSON | **默认是**（可接 `resume` 直接修） |
| `git-review` | 原生 `codex exec review` 审 Git diff/commit | `high`（`--strict` 升 `ultra`） | **强制 `read-only`** | 原生自由格式审查结论 | 否（加 `--persist` 可保留） |
| `loop` | 受控自动闭环：执行 → 可选宿主验证（`--verify-arg`/`--verify-cmd` + `--allow-host-verify`）→ 独立审查 → 续接返工 | `high`（`--strict` / `--review-effort`） | 默认 **`workspace-write`**（审查阶段强制 `read-only`） | 每轮明细 + `loop_passed` + `final_score`（上限 3 轮，支持 `--worktree`） | **强制持久化**（禁止 `--ephemeral`） |

## 常用调用范式

> **异步等待提示**：`high` 档通常几十秒至 2 分钟，`xhigh`/`ultra` 通常 2–8 分钟。调用 `run_command` 时请设置 `WaitMsBeforeAsync=5000` 并配合 `NotificationTimeoutSeconds=600`（硬超时由 `--timeout` 控制，默认 1800s）。

### 1. 委派子代理干活 + 多轮连续配合（`execute` → `resume`）

```powershell
# 派 6.3 当子代理编写模块/测试或深度改写文章（支持 --profile code|writing|report|ic-report|paper）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode execute --profile code --cd "<项目目录>" `
  --prompt "实现 parser 模块的边界处理并补充单元测试，跑通后汇报改动与结果。"

# 拿到返回的 thread_id，继续多轮讨论或让它接着微调（写文件加 --sandbox workspace-write）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode resume --sandbox workspace-write --session-id "<thread_id>" --cd "<项目目录>" `
  --prompt "把报错信息改得更简洁，再补两个空输入用例并重跑测试。"
```

### 2. 文章 / 设计报告 / IC 实验报告实用把关与去 AI 味（`review` / `advise`）

```powershell
# --profile 可选: auto | code | plan | writing | report | ic-report | paper
# 默认实用把关档（high + 门禁 75）：重硬伤排查、需求契合与像真人写的一样自然流畅；
# 外部背景/未传图片/模板约定一律通过 --review-note 告知审阅员，绝不写进正文！
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode review --profile ic-report `
  --cd "<项目目录>" `
  --context-file "docs/sram_lab_report.docx" `
  --review-note "图 2/图 3 为外部仿真波形截图，纯文本看不到请勿据此扣分。" `
  --review-note "公式 (1) 按课程模板省略推导，重点帮我查单位/量级硬伤和去掉生硬 AI 味。" `
  --out "review_report.json" `
  --prompt "请按 IC 实验报告标准务实审阅，指出明显错误、未满足要求之处以及怎么改更像真人工程师写的高质量报告。"

# 文章创作轻量润色与去 AI 味（用 advise 更直接，无打分压力，同样返回 thread_id 可续聊）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode advise --profile writing --cd "<项目目录>" `
  --context-file "draft.md" `
  --prompt "帮我看看这篇文章哪里有明显硬伤或 AI 味太重，给出更自然像真人高手写的改法。"
```

### 3. 高风险代码严格终审 & 难题破局（`--strict` / `unblock`）

```powershell
# 高风险代码或发版前终审（--strict 自动升 ultra + 门禁 85）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode review --strict --profile code --fail-on-gate --cd "<项目目录>" `
  --prompt "请对当前认证与权限模块做严格安全与边界审计。"

# 卡壳破局（自动 ultra，且默认保留 thread_id，拿到方案后可直接 resume --sandbox workspace-write 让它修）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode unblock --cd "<项目目录>" `
  --context-file "error_context.txt" --prompt "请结合附件中的脱敏报错日志诊断根因并给出可执行修复步骤。"
```

### 4. 受控自动闭环（`loop`，按需使用）

```powershell
# 注意：宿主验证在当前用户权限下脱离 Codex 沙箱运行，仅在可信仓库传 --allow-host-verify。
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode loop --max-rounds 2 --fail-on-gate `
  --verify-arg python --verify-arg=-m --verify-arg unittest --verify-arg discover --verify-arg=-s --verify-arg tests `
  --allow-host-verify `
  --cd "<项目目录>" `
  --prompt "实现并完善 parser 模块的边界处理和单元测试。"
```

## 安全边界、退出码与环境变量

- **包装器边界**：`--context-file`、`--prompt-file`、`--review-note-file`、`--image`、`--schema`、`--out` 默认限制在 `--cd` 内且拒绝 `--out` 指向符号链接或敏感文件；跨目录需显式传 `--allow-external-paths`。`loop --worktree` 基于仓库当前 `HEAD` 创建独立 detached worktree 并映射 `--cd` 相对子目录。
- **宿主验证权限**：`--verify-cmd` / `--verify-arg` 需显式传 `--allow-host-verify`，以当前用户文件系统权限在宿主机运行（默认 `shell=False`、拒绝 Windows `.bat`/`.cmd`、最小环境变量白名单，可用 `--verify-env KEY` 按需放行；默认仅将退出码与耗时传给独立审查员，需传脱敏日志再加 `--verify-pass-output`）。
- **脱离沙箱全权限**：在 `execute` / `fork` / `resume` / `loop` 下，**仅在用户明确授权时**才传 `--full-access`（`danger-full-access`）。
- **退出码约定**：`0` 正常完成、`1` 运行或校验失败、`2` 参数/边界拒绝、`3` `--fail-on-gate` 质量门禁未通过（此时 JSON 中 `ok: true` 且 `review_passed`/`loop_passed: false`）、`124` 超时终止、`127` 未找到可执行文件。
- **环境变量自定义**：
  - `ASTRA_ADVISOR_MODEL`（默认 `gpt-6.3-astra`，设 `auto` 继承 `~/.codex/config.toml`）
  - `ASTRA_ADVISOR_EFFORT`（默认 **`high`**，兼顾速度、质量与多轮额度）
  - `ASTRA_ADVISOR_STRICT_EFFORT`（默认 `ultra`）
  - `ASTRA_ADVISOR_TIMEOUT`（默认 `1800`）
  - `ASTRA_ADVISOR_STATS_FILE`（可选，自定义用量统计账本路径；默认位于独立用户状态目录 `%LOCALAPPDATA%\astra-advisor\usage_stats.jsonl` 或 `~/.local/state/astra-advisor/usage_stats.jsonl`，传 `--no-stats` 可跳过单次记录）
