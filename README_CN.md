<div align="center">

# astra-advisor

**Google Antigravity × 本机 OpenAI Codex CLI 自动协同插件 (v1.4.1)**

[![CI](https://github.com/lihx077/astra-advisor/actions/workflows/ci.yml/badge.svg)](https://github.com/lihx077/astra-advisor/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/lihx077/astra-advisor?display_name=tag)](https://github.com/lihx077/astra-advisor/releases)
[![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-brightgreen)](#前置条件与已测兼容性)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[English](README.md) | **简体中文**

</div>

---

让 **Google Antigravity** 与你本机已登录的 **OpenAI Codex CLI**（默认 `gpt-6.3-astra`，亦支持任意 Codex 模型）在 Antigravity 原生界面中自动协同工作——把你闲置的 Codex 额度变成**独立审查员、打分专家、IC/工程报告审阅官、破局顾问和可执行子代理**。

> **实战自举验证**：本插件自身经过 **3 轮 `gpt-6.3-astra (ultra)` 严格自我审计**（评分从 `60 → 73 → 76`，`critical` 缺陷清零），修掉了 30+ 个安全、进程树、Word OMML 公式与安装事务边界问题，内置 **38 项离线回归测试**，Ubuntu & Windows × Python `3.10`–`3.14` **8/8 CI 全绿**。

---

## 核心特性

- **真正用起来的子代理分工与多轮连续协作（v1.4.0 核心升级）**：日常默认使用 **`high`** 档（速度快、省额度、质量稳），且 `execute` / `review` / `advise` / `unblock` / `fork` / `resume` 默认持久化返回 `thread_id`——主代理会主动把独立模块、重推理推导、文章润色派给 6.3 当子代理执行，并直接用 `resume` 在原会话连续多轮微调。
- **高水准实用把关 vs 严格审计分档**：默认 `review` / `advise` 坚持**“抓大放小、绝不放水”**（门禁 `75`），覆盖**硬伤与证据链、结构主线与信息密度、深度洞察与盲区反例、受众契合与去 AI 味**，要求保留原文亮点并给出具体改写示范，支持 `--profile writing|report|ic-report|paper|plan|code`（绝不拿代码安全审计标准硬量文章）；仅在高风险代码或发版终审时加 `--strict` 切到 `ultra` + 门禁 `85`。
- **防正文污染 + 独立审阅背景通道（`--review-note` / `--review-note-file`）**：彻底解决“模型为了刷高审阅分而在文章/报告/代码里塞多余括号解释或审阅备注、且改完不删”的痛点。外部图片、模板要求、刻意省略等背景细节通过 `--review-note` 单独传给审阅员，同时在规则、审阅 Prompt 与返工 Prompt 三处硬性禁止污染正文。
- **零第三方中转，直接消耗本机 Codex 额度**：通过 `codex exec` 直接复用你本机 `codex login` 的登录态，无需额外 API Key，也无需安装第三方套壳客户端。
- **自动触发 + 全局一键开关**：以 Antigravity 全局插件（`rules/AGENTS.md` + `SKILL.md` + 零第三方依赖 Python 包装脚本）形式安装，打开任意项目自动生效，可在插件页随时一键启停。
- **8 种协作模式与严格质量门禁**：
  - `review`：独立审阅代码、技术方案、**设计报告、IC/硬件实验报告或学术论文**，输出 0–100 五维度打分与修改意见；**强制 `read-only`** + 本地 JSON Schema 强校验（递归拒绝重复键、`NaN`/`Infinity` 与超界整数）；区分调用成功（`ok`）与独立质量门禁（`review_passed` + 可配 `--min-score` + 可选 `--fail-on-gate` 退出码 `3`，支持 `critical/major/minor/nit` 级别，存在 `critical` 缺陷时禁止 `approve` 与 `approve_with_minor_fixes`）；支持 `--profile code|plan|report|ic-report|paper` 与**零依赖直读 `.docx`（兼容 Transitional/Strict OOXML、内容控件 `w:sdt`、`<w:gridSpan>` 合并表头有界流式表格及常用 Word OMML 数学结构，含分式平方括号配对、根式、定界符、求和/积分与矩阵）**；加 `--persist` 保留 `thread_id` 方便多轮追问。
  - `git-review`：调用原生 `codex exec review` 对 Git 差异做自由格式审查，**强制 `read-only`**。
  - `advise`：关键架构决策与重构前的第二视角批判意见，**强制 `read-only`**（支持 `--profile` 与 `--structured`）。
  - `unblock`：主代理连续卡壳或遇到疑难报错时自动求助“怎么执行 / 如何破局”，**强制 `read-only`** + 默认严格档（`ultra`）。
  - `execute` / `fork`：把 Codex 当成可读写子代理直接派活，默认 **`workspace-write`**（`execute` 支持 `--add-dir`，Git 仓库支持 `--worktree` 严格归属核验，强制校验 `thread_id`；经用户明确授权也可加 `--full-access` 脱离沙箱运行，或加 `--keep-mcp` 保留桌面 MCP）。
  - `resume`：基于 `thread_id` 连续进行多轮对话、追问或返工，**默认 `read-only`**（需要写权限或全权限时显式传 `--sandbox workspace-write`、`--inherit-sandbox` 或 `--full-access`）。
  - `loop`：受控自动 **执行 → 可选显式授权宿主验证（`--verify-arg`/`--verify-cmd` + `--allow-host-verify`，最小环境变量白名单，默认仅将退出码/状态传给复审）→ 独立新会话审查（保留文本附件与不可变图片 SHA-256 快照，每阶段重检 MCP 隔离）→ 续接返工** 闭环（默认最多 2 轮，硬上限 3 轮，支持基于 detached `HEAD` 映射相对子目录的包装器托管 `--worktree` 与 `--fail-on-gate`）。
- **零额度诊断与用量统计**：
  - `--doctor`：零额度自检 Python、Codex 版本与登录态、CLI 子命令能力、配置文件与 Schema；
  - `--stats`：零额度流式汇总累计调用次数、成功率、审查通过率（`review_pass_rate_pct`）、平均分、闭环次数、总耗时与 Token 用量（本地账本存放在独立用户状态目录、跨进程文件锁保护、严格字段级白名单与防溢出解析，升级时经受锁脱敏合并旧账本）。
- **面向长耗时深度推理与跨机器安全**：
  - 可信 PATH 可执行文件解析：排除当前目录、相对 PATH 与实际工作区子目录，`taskkill.exe` 优先通过 Windows `GetSystemDirectoryW` API 定位；
  - 支持 `xhigh` / `ultra` 深度思考，实时流式输出 `[astra]` 进度到 `stderr`；统一监控 `stdout`/`stderr` 管道与超时，通过 Windows Job Object + `taskkill /F /T` / POSIX 进程组清理子进程并返回退出码 `124`；
  - 每阶段动态探测用户级与项目级 `.codex/config.toml` 中已存在的 MCP 服务器按需隔离；
  - 统一校验所有文件入口的敏感路径与 `--cd` 边界，附件与闭环反馈均采用随机 Nonce 被动数据边界封装，诊断日志递归脱敏，安装/卸载脚本在独占锁内校验源码仓非重叠与 `.astra-advisor-managed` 归属、按发布清单复制并支持规则备份回滚。

---

## 前置条件与已测兼容性

- **Google Antigravity**（支持全局插件目录 `~/.gemini/config/plugins/`）
- **Python 3.10+**（推荐 **3.11+** 以启用内置 `tomllib` 完整 MCP 配置解析；零第三方依赖）
- **OpenAI Codex CLI**（已在本机 Windows 11 + Python 3.14.7 + **`codex-cli 0.177.4`** 实测通过全部核心模式与 `ultra` 档审查；使用前需登录）：
  ```bash
  npm install -g @openai/codex
  codex login
  codex login status
  ```

---

## 一键安装、升级与卸载

### Windows (PowerShell)

```powershell
git clone https://github.com/lihx077/astra-advisor.git
cd astra-advisor
.\install.ps1
```

### macOS / Linux

```bash
git clone https://github.com/lihx077/astra-advisor.git
cd astra-advisor
chmod +x install.sh uninstall.sh
./install.sh
```

- **安全升级**：重复运行安装脚本即可升级；若修改过 `rules/AGENTS.md`，会自动备份旧规则（加 `-PreserveRules` 或 `PRESERVE_RULES=1` 直接保留自定义规则；升级早期无标记版本加 `-MigrateLegacy` 或 `MIGRATE_LEGACY=1`）。
- **安全卸载**：Windows 运行 `.\uninstall.ps1`，macOS / Linux 运行 `./uninstall.sh`。

---

## 自定义默认模型与推理强度

优先级：**命令行参数 (`--model` / `--effort` / `--strict`) > 环境变量 > 插件默认值**。

| 环境变量 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `ASTRA_ADVISOR_MODEL` | `gpt-6.3-astra` | 设为 `auto` 则自动继承 `~/.codex/config.toml` 默认模型 |
| `ASTRA_ADVISOR_EFFORT` | `high` | 日常协作推理强度（`auto`/`none`/`low`/`medium`/`high`/`xhigh`/`ultra`/`max`） |
| `ASTRA_ADVISOR_STRICT_EFFORT` | `ultra` | `--strict` 终审与 `unblock` 破局档位 |
| `ASTRA_ADVISOR_TIMEOUT` | `1800` | 单次调用硬超时（秒） |
| `ASTRA_ADVISOR_STATS_FILE` | 独立用户状态目录 `usage_stats.jsonl` | 可选，默认 `%LOCALAPPDATA%\astra-advisor\usage_stats.jsonl`（Win）或 `~/.local/state/astra-advisor/usage_stats.jsonl`（macOS/Linux） |

---

## 常用命令行示例

### Windows (PowerShell)

```powershell
$ASTRA = "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py"

# 1) 零额度环境自检 & 累计用量统计
python $ASTRA --doctor
python $ASTRA --stats

# 2) 严格审阅设计/IC 实验报告（支持直接传 .docx，加 --persist 方便后续追问）
python $ASTRA --mode review --strict --persist --profile ic-report --min-score 85 --fail-on-gate `
  --cd . --context-file docs/design_report.docx --out review_report.json `
  --prompt "请严格审阅这份 IC 实验报告的公式推导、物理单位与仿真结论一致性并打分。"

# 3) 受控自动“执行 → 授权验证 → 独立审查 → 返工”闭环（推荐用 --verify-arg 传结构化 argv）
python $ASTRA --mode loop --max-rounds 2 --min-score 85 --fail-on-gate `
  --verify-arg python --verify-arg=-m --verify-arg unittest --verify-arg discover --verify-arg=-s --verify-arg tests `
  --allow-host-verify --cd . --prompt "完善 parser 模块并补全边界单元测试。"

# 4) 委派子代理到独立 Git worktree
python $ASTRA --mode execute --worktree --cd . --prompt "补充边界单元测试并运行验证。"

# 5) 多轮续接同一线程返工
python $ASTRA --mode resume --sandbox workspace-write --session-id "<thread_id>" --cd . `
  --prompt "补充异常输入用例并重跑测试。"
```

### macOS / Linux

```bash
ASTRA="$HOME/.gemini/config/plugins/astra-advisor/skills/astra-advisor/scripts/ask_astra.py"

python3 "$ASTRA" --doctor
python3 "$ASTRA" --stats
python3 "$ASTRA" --mode review --strict --profile report --cd . --context-file docs/design_report.docx \
  --out review_report.json --prompt "请严格审阅这份设计报告并按 0-100 打分。"
```

---

## 本地运行离线回归测试

```bash
python plugin/skills/astra-advisor/scripts/test_ask_astra.py
```

---

## License

[MIT](LICENSE)
