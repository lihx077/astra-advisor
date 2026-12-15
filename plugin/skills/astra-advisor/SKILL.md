---
name: astra-advisor
description: >-
  Invoke local Codex CLI (gpt-6.3-astra or user-configured Codex model) as an
  independent reviewer, scorer, second-opinion advisor, unblocking troubleshooter,
  or delegable read/write subagent. Use whenever performing pre-delivery
  code/plan/doc review & scoring, seeking critique before major decisions,
  asking how to execute when stuck, or delegating bounded coding/refactoring/testing
  work to Codex CLI.
---

# GPT-6.3-Astra 协同顾问与子代理使用指南

本 Skill 通过内置包装脚本 [ask_astra.py](./scripts/ask_astra.py) 稳定调用本机已登录的 Codex CLI（默认模型 `gpt-6.3-astra`，亦支持 `--model auto` 或环境变量覆盖，直接消耗本地 Codex 额度），自带实时 `stderr` 进度流、本地 JSON Schema 强校验、敏感文件拦截、跨机器动态 MCP 隔离、Git Worktree 路径追踪、进程树强杀与原子写入保护。

脚本路径（跨平台）：
- **Windows (PowerShell)**: `python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py"`
- **macOS / Linux**: `python3 "$HOME/.gemini/config/plugins/astra-advisor/skills/astra-advisor/scripts/ask_astra.py"`

## 环境自检（零额度消耗）

```powershell
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" --doctor
```

## 7 种模式与强制权限边界

| 模式 (`--mode`) | 用途 | 默认推理强度 | 沙箱策略 | 默认输出 | 会话持久化 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `review` | 代码/方案/**设计报告/实验报告/论文**审阅与 0–100 五维评分 | `xhigh`（`--strict` 升 `ultra`） | **强制 `read-only`** | 强校验 JSON 评分报告（禁止 `critical`+`approve`） | 否（加 `--persist` 可保留 `thread_id` 连续追问） |
| `advise` | 提出意见、架构权衡、第二视角 | `xhigh`（`--strict` 升 `ultra`） | **强制 `read-only`** | 中文建议（`--structured` 可 JSON） | 否（`--persist` 可保留） |
| `unblock` | 卡壳破局、根因诊断、询问怎么执行 | **`ultra`** | **强制 `read-only`** | 强校验执行步骤 JSON | 否（`--persist` 可保留） |
| `git-review` | 原生 `codex exec review` 审 Git diff/commit | `xhigh`（`--strict` 升 `ultra`） | **强制 `read-only`** | 原生自由格式审查结论 | 否（`--persist` 可保留） |
| `execute` | **可执行子代理**：直接改代码/写测试/跑验证 | `xhigh`（`--strict` 升 `ultra`） | 默认 **`workspace-write`** | 改动与验证汇报 | **是**（强制校验返回 `thread_id`） |
| `fork` | 从已有 `thread_id` 分叉新子代理（支持 `--worktree`） | `xhigh`（`--strict` 升 `ultra`） | 默认 **`workspace-write`** | 分叉改动汇报 + `worktree_path` | **是**（校验新旧 `thread_id` 不同） |
| `resume` | 多轮续接既有 `thread_id` 继续追问或返工 | `xhigh`（`--strict` 升 `ultra`） | **默认 `read-only`**（写入需显式 `--sandbox workspace-write` 或 `--inherit-sandbox`） | 续接回复 | 是（UUID 续接严格核对 `thread_id`） |

## 常用调用范式

> **异步等待提示**：`xhigh` / `ultra` 深度推理通常运行 1–8 分钟。调用 `run_command` 时请设置 `WaitMsBeforeAsync=5000` 并配合 `NotificationTimeoutSeconds=600`（仅作状态唤醒，脚本自身硬超时由 `--timeout` 控制，默认 1800s，超时通过 Job Object / 进程组强杀整个后代进程树并返回退出码 `124`）。

### 1. 审查并打分（代码 / 方案 / 设计报告；常规 `xhigh` / 重大终审加 `--strict` 升 `ultra`）

```powershell
# 如希望审阅后接着追问多轮讨论，可加 --persist 保留 thread_id
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode review --strict --persist `
  --cd "<项目目录>" `
  --context-file "<代码或设计报告路径>" `
  --out "review_report.json" `
  --prompt "请严格审阅这份代码/设计报告并按 0-100 打分，逐条指出漏洞、论证不足之处并给出具体修改意见。"
```

### 2. 方案评审 / 提出意见

```powershell
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode advise `
  --cd "<项目目录>" `
  --prompt-file "<方案说明.md>"
```

### 3. 卡壳求助：问协同伙伴怎么执行（自动使用严格档 `ultra`）

```powershell
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode unblock `
  --cd "<项目目录>" `
  --prompt-file "<脱敏后的报错与现状.md>"
```

### 4. 把 Codex 当成可执行子代理直接干活

```powershell
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode execute `
  --cd "<项目目录>" `
  --prompt "请为 src/parser.py 补充完整的 unittest 单元测试并运行验证，不要修改业务接口签名。"
```

### 5. 多轮续聊（`resume`）或带 Worktree 分叉（`fork`）

```powershell
# 续接写任务返工（必须显式声明 --sandbox workspace-write 或 --inherit-sandbox）
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode resume --sandbox workspace-write `
  --session-id "<上一步返回的 thread_id>" `
  --cd "<项目目录>" `
  --prompt "请补充空输入与非法 UTF-8 用例并重跑测试。"

# 从已有线程分叉到独立 Git worktree
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode fork --worktree `
  --session-id "<已有 thread_id>" `
  --cd "<Git项目目录>" `
  --prompt "在独立 worktree 中尝试方案 B 的重构并跑通测试。"
```

### 6. Git 差异一键审查（注意原生约束）

`codex-cli` 中 `--uncommitted` / `--base` / `--commit` 彼此互斥，且不能与 `--prompt`/`--context-file` 同传（若需自定义审查说明请改用 `--mode review`）：

```powershell
python "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py" `
  --mode git-review --strict --uncommitted `
  --cd "<Git项目目录>"
```

## 安全边界、脱离沙箱与多轮连续对话

- **包装器边界 vs 子进程沙箱**：`--context-file`、`--prompt-file`、`--image`、`--schema` 与 `--out` 默认位于 `--cd` 内，拒绝 `--out` 指向符号链接或敏感文件；确需读写外部路径时显式传 `--allow-external-paths`。
- **脱离沙箱全权限**：在 `execute` / `fork` / `resume` 模式下，**经用户明确授权后**可传 `--full-access`（`danger-full-access`）脱离沙箱运行，或传 `--add-dir` / `--keep-mcp` 扩展目录与本机 MCP 能力。
- **连续多轮对话**：`execute` / `fork` 默认持久化并返回 `thread_id`；`review` / `advise` / `unblock` 加 `--persist` 同样返回可续接的 `thread_id`。之后可反复调用 `--mode resume --session-id <thread_id>` 连续多轮对话，或用 `--mode fork --session-id <thread_id>` 分叉平行方案。
- **环境变量自定义**：
  - `ASTRA_ADVISOR_MODEL`：默认 `gpt-6.3-astra`（设为 `auto` 则继承 `~/.codex/config.toml` 默认模型）
  - `ASTRA_ADVISOR_EFFORT`：常规档位，默认 `xhigh`（设为 `auto` 继承配置）
  - `ASTRA_ADVISOR_STRICT_EFFORT`：严格/破局档位，默认 `ultra`
  - `ASTRA_ADVISOR_TIMEOUT`：硬超时秒数，默认 `1800`
