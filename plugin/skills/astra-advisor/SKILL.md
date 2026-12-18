---
name: astra-advisor
description: >-
  Invoke local Codex CLI (gpt-6.3-astra or user-configured Codex model) as an
  independent reviewer (code/plans/design & IC reports, including direct .docx
  reading), scorer, second-opinion advisor, unblocking troubleshooter, delegable
  multi-turn subagent, or bounded review-fix loop. Use whenever performing
  pre-delivery review & scoring, seeking critique before major decisions, asking
  how to execute when stuck, or delegating bounded coding/refactoring/testing work.
---

# GPT-6.3-Astra 协同顾问与子代理使用指南（v1.3.4）

本 Skill 通过内置包装脚本 [ask_astra.py](./scripts/ask_astra.py) 稳定调用本机已登录的 Codex CLI（默认模型 `gpt-6.3-astra`，亦支持 `--model auto` 或环境变量覆盖，直接消耗本地 Codex 额度），自带实时 `stderr` 进度流、独立质量门禁（区分 `ok` 与 `review_passed`，递归拒绝重复键与非有限 JSON 数值，可选 `--fail-on-gate` 返回码 `3`）、专项评审模板（`--profile`）、**独立审阅背景通道（`--review-note` / `--review-note-file`）与防正文污染约束**、零依赖 `.docx` 直读（支持 Transitional/Strict OOXML、内容控件、`<w:gridSpan>` 合并表头有界表格与常用 OMML 数学结构）、独立用户状态目录受锁脱敏统计（`--stats`）、可信 PATH 可执行路径解析、敏感文件拦截、每阶段动态 MCP 隔离、包装器托管 Worktree（基于 detached `HEAD` 并映射子目录）、进程树超时清理与原子写入保护。

脚本路径（跨平台）：
- **Windows (PowerShell)**: `python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py"`
- **macOS / Linux**: `python3 "$HOME/.gemini/config/plugins/astra-advisor/skills/astra-advisor/scripts/ask_astra.py"`

## 零额度诊断与统计

```powershell
# 环境与 CLI 能力自检
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" --doctor

# 查看累计调用次数、通过率、平均分与 Token 消耗（仅含脱敏统计，不含代码或路径）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" --stats
```

## 8 种模式与强制权限边界

| 模式 (`--mode`) | 用途 | 默认推理强度 | 沙箱策略 | 默认输出与门禁 | 会话持久化 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `review` | 代码/方案/**设计报告/IC 实验报告/论文**审阅与 0–100 五维打分（支持 `--profile`、`.docx`、可选 `--fail-on-gate`） | `xhigh`（`--strict` 升 `ultra`） | **强制 `read-only`** | 强校验 JSON（拒重复键）+ `review_passed` 门禁 | 否（加 `--persist` 可续聊） |
| `advise` | 提出意见、架构权衡、第二视角（支持 `--profile`） | `xhigh`（`--strict` 升 `ultra`） | **强制 `read-only`** | 中文建议（`--structured` 可 JSON） | 否（`--persist` 可保留） |
| `unblock` | 卡壳破局、根因诊断、询问怎么执行 | **`ultra`** | **强制 `read-only`** | 强校验执行步骤 JSON | 否（`--persist` 可保留） |
| `git-review` | 原生 `codex exec review` 审 Git diff/commit | `xhigh`（`--strict` 升 `ultra`） | **强制 `read-only`** | 原生自由格式审查结论 | 否（`--persist` 可保留） |
| `execute` | **可执行子代理**：直接改代码/写测试/跑验证（支持 `--add-dir`） | `xhigh`（`--strict` 升 `ultra`） | 默认 **`workspace-write`** | 改动与验证汇报 | **是**（强校验 `thread_id`） |
| `fork` | 从已有 `thread_id` 分叉新子代理（支持 `--worktree`） | `xhigh`（`--strict` 升 `ultra`） | 默认 **`workspace-write`** | 分叉改动汇报 + 经核验 `worktree_path` | **是**（校验新旧 `thread_id` 不同） |
| `resume` | 多轮续接既有 `thread_id` 连续追问或返工 | `xhigh`（`--strict` 升 `ultra`） | **默认 `read-only`**（写需 `--sandbox workspace-write` / `--inherit-sandbox`） | 续接回复 | 是（UUID 严格核对 `thread_id`） |
| `loop` | **受控自动闭环**：执行 → 可选宿主验证（`--verify-cmd --allow-host-verify`）→ 独立审查 → 续接返工 | `xhigh`（`--strict` / `--review-effort`） | 默认 **`workspace-write`**（审查阶段强制 `read-only`） | 每轮明细 + `loop_passed` + `final_score`（上限 3 轮，支持 `--worktree` 与 `--fail-on-gate`） | **强制持久化**（禁止 `--ephemeral`） |

## 常用调用范式

> **异步等待提示**：`xhigh` / `ultra` 深度推理通常运行 1–8 分钟。调用 `run_command` 时请设置 `WaitMsBeforeAsync=5000` 并配合 `NotificationTimeoutSeconds=600`（状态唤醒；硬超时由 `--timeout` 控制，默认 1800s）。

### 1. 审阅设计报告 / IC 实验报告（支持零依赖直读 `.docx` + `--review-note` 传入审阅背景）

```powershell
# --profile 可选: auto | code | plan | report | ic-report | paper
# --review-note（可重复）或 --review-note-file 用于单独告知审阅员外部前提/限制，避免把免责括号写进正文
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode review --strict --persist --profile ic-report --min-score 85 `
  --cd "<项目目录>" `
  --context-file "docs/sram_lab_report.docx" `
  --review-note "图 2/图 3 为外部仿真波形截图，纯文本看不到请勿据此扣分，也不要要求在正文加括号说明。" `
  --review-note "公式 (1) 按课程模板直接引用标准结论，刻意省略推导过程。" `
  --out "review_report.json" `
  --prompt "请按 IC 实验报告标准严格审阅这份文档，核对公式推导、物理量单位、仿真参数与结论一致性并打分。"
```

### 2. 受控自动“执行 → 授权验证 → 独立审查 → 返工”闭环（`loop`）

```powershell
# 注意：宿主验证在当前用户权限下脱离 Codex 沙箱运行，仅在可信仓库传 --allow-host-verify。
# 推荐用可重复的 --verify-arg 直接传 argv（或 --verify-cmd 配合原生解析，默认最小环境变量白名单、不向远程审查员回传原始输出；需传出再加 --verify-pass-output）。
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode loop --max-rounds 2 --min-score 85 --fail-on-gate `
  --verify-arg python --verify-arg=-m --verify-arg unittest --verify-arg discover --verify-arg=-s --verify-arg tests `
  --allow-host-verify `
  --cd "<项目目录>" `
  --prompt "实现并完善 parser 模块的边界处理和单元测试。"
```

### 3. 方案评审 / 卡壳求助（文档与日志通过 `--context-file` 被动封装）

```powershell
# 方案建议（原始文档放 --context-file 保留防注入封装）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode advise --profile plan --cd "<项目目录>" `
  --context-file "design.md" --prompt "请评估该设计方案的架构权衡与潜在风险。"

# 卡壳破局（自动 ultra）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode unblock --cd "<项目目录>" `
  --context-file "error_context.txt" --prompt "请结合附件中的脱敏报错日志给出具体破局执行步骤。"
```

### 4. 子代理执行、多轮续接与 Worktree 分叉

```powershell
# 委派执行
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode execute --cd "<项目目录>" --prompt "补充单元测试并运行验证。"

# 多轮续接返工（写入需显式声明 --sandbox workspace-write）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode resume --sandbox workspace-write --session-id "<thread_id>" --cd "<项目目录>" `
  --prompt "补充空输入与异常用例并重跑测试。"

# 分叉到独立 Git worktree
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode fork --worktree --session-id "<thread_id>" --cd "<Git项目目录>" `
  --prompt "尝试方案 B 的重构并跑通测试。"
```

## 安全边界、退出码与环境变量

- **包装器边界**：`--context-file`、`--prompt-file`、`--image`、`--schema`、`--out` 默认限制在 `--cd` 内且拒绝 `--out` 指向符号链接或敏感文件；跨目录需显式传 `--allow-external-paths`。`loop --worktree` 基于仓库当前 `HEAD` 创建独立 detached worktree 并映射 `--cd` 相对子目录（原工作区未提交文件不会自动进入该 worktree）。
- **宿主验证权限**：`--verify-cmd` / `--verify-arg` 需显式传 `--allow-host-verify`，以当前用户文件系统权限在宿主机运行（默认 `shell=False`、拒绝 Windows `.bat`/`.cmd`、仅继承最小必要环境变量白名单，可用 `--verify-env KEY` 按需放行；默认仅将退出码与耗时传给独立审查员，需传脱敏日志再加 `--verify-pass-output`）。
- **脱离沙箱全权限**：在 `execute` / `fork` / `resume` / `loop` 下，**仅在用户明确授权时**才传 `--full-access`（`danger-full-access`）。
- **退出码约定**：`0` 正常完成、`1` 运行或校验失败、`2` 参数/边界拒绝、`3` `--fail-on-gate` 质量门禁未通过（此时 JSON 中 `ok: true` 且 `review_passed`/`loop_passed: false`）、`124` 超时终止、`127` 未找到可执行文件。
- **环境变量自定义**：
  - `ASTRA_ADVISOR_MODEL`（默认 `gpt-6.3-astra`，设 `auto` 继承 `~/.codex/config.toml`）
  - `ASTRA_ADVISOR_EFFORT`（默认 `xhigh`）
  - `ASTRA_ADVISOR_STRICT_EFFORT`（默认 `ultra`）
  - `ASTRA_ADVISOR_TIMEOUT`（默认 `1800`）
  - `ASTRA_ADVISOR_STATS_FILE`（可选，自定义用量统计账本路径；默认位于独立用户状态目录 `%LOCALAPPDATA%\astra-advisor\usage_stats.jsonl` 或 `~/.local/state/astra-advisor/usage_stats.jsonl`，升级时经受锁脱敏合并旧账本；传 `--no-stats` 可跳过单次记录）
