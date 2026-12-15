# astra-advisor — Antigravity × Codex CLI 自动协同插件 (v1.3.1)

让 **Google Antigravity** 与你本机已登录的 **OpenAI Codex CLI**（默认 `gpt-6.3-astra`，亦支持任意 Codex 模型）在 Antigravity 原生界面中自动协同工作——把你闲置的 Codex 额度变成**独立审查员、打分专家、IC/工程报告审阅官、破局顾问和可执行子代理**。

---

## 核心特性

- **零第三方中转，直接消耗本机 Codex 额度**：通过 `codex exec` 直接复用你本机 `codex login` 的登录态，无需额外 API Key，也无需安装第三方套壳客户端。
- **自动触发 + 全局一键开关**：以 Antigravity 全局插件（`rules/AGENTS.md` + `SKILL.md` + 零第三方依赖 Python 包装脚本）形式安装，打开任意项目自动生效，可在插件页随时一键启停。
- **8 种协作模式与严格质量门禁**：
  - `review`：独立审阅代码、技术方案、**设计报告、IC/硬件实验报告或学术论文**，输出 0–100 五维度打分与修改意见；**强制 `read-only`** + 本地 JSON Schema 强校验（递归拒绝重复 JSON 键）；区分调用成功（`ok`）与独立质量门禁（`review_passed` + 可配 `--min-score` + 可选 `--fail-on-gate` 退出码 `3`，存在 `critical` 缺陷时禁止 `approve` 与 `approve_with_minor_fixes`）；支持 `--profile code|plan|report|ic-report|paper` 与**零依赖直读 `.docx`（兼容 Transitional/Strict OOXML、内容控件 `w:sdt`、表格及 Word OMML 数学公式）**；加 `--persist` 保留 `thread_id` 方便多轮追问。
  - `git-review`：调用原生 `codex exec review` 对 Git 差异做自由格式审查，**强制 `read-only`**。
  - `advise`：关键架构决策与重构前的第二视角批判意见，**强制 `read-only`**（支持 `--profile` 与 `--structured`）。
  - `unblock`：主代理连续卡壳或遇到疑难报错时自动求助“怎么执行 / 如何破局”，**强制 `read-only`** + 默认严格档（`ultra`）。
  - `execute` / `fork`：把 Codex 当成可读写子代理直接派活，默认 **`workspace-write`**（`execute` 支持 `--add-dir`，Git 仓库支持 `--worktree` 严格归属核验，强制校验 `thread_id`；经用户明确授权也可加 `--full-access` 脱离沙箱运行，或加 `--keep-mcp` 保留桌面 MCP）。
  - `resume`：基于 `thread_id` 连续进行多轮对话、追问或返工，**默认 `read-only`**（需要写权限或全权限时显式传 `--sandbox workspace-write`、`--inherit-sandbox` 或 `--full-access`）。
  - `loop`：受控自动 **执行 → 可选显式授权宿主验证（`--verify-cmd --allow-host-verify`，默认 `shell=False` 且脱敏环境变量）→ 独立新会话审查（保留原始附件并每阶段重检 MCP 隔离）→ 续接返工** 闭环（默认最多 2 轮，硬上限 3 轮，支持包装器托管唯一 `--worktree` 与 `--fail-on-gate`）。
- **零额度诊断与用量统计**：
  - `--doctor`：零额度自检 Python、Codex 版本与登录态、CLI 子命令能力、配置文件与 Schema；
  - `--stats`：零额度流式汇总累计调用次数、成功率、审查通过率（`review_pass_rate_pct`）、平均分、闭环次数、总耗时与 Token 用量（本地账本存放在独立用户状态目录、跨进程文件锁保护、严格字段级隐私白名单，插件升级不丢失）。
- **面向长耗时深度推理与跨机器安全**：
  - 可信可执行文件解析器：在 Windows/POSIX 上拒绝从当前目录或不可信工作区劫持 `git`/`codex`/`node`/`taskkill`；
  - 支持 `xhigh` / `ultra` 深度思考，实时流式输出 `[astra]` 进度到 `stderr`；超时通过 Windows Job Object + `taskkill /F /T` / POSIX 进程组清理子进程并返回退出码 `124`；
  - 每阶段动态探测用户级与项目级 `.codex/config.toml` 中已存在的 MCP 服务器按需隔离；
  - 统一校验所有文件入口的敏感路径与 `--cd` 边界，附件与闭环反馈均采用随机 Nonce 被动数据边界封装，诊断日志递归脱敏，安装/卸载脚本基于真实路径与 inode 校验源码仓非重叠、按发布清单复制、带安装独占锁与规则备份回滚。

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
| `ASTRA_ADVISOR_EFFORT` | `xhigh` | 常规场景推理强度（`auto`/`none`/`low`/`medium`/`high`/`xhigh`/`ultra`/`max`） |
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
python $ASTRA --mode review --strict --persist --profile ic-report --min-score 85 `
  --cd . --context-file docs/design_report.docx --out review_report.json `
  --prompt "请严格审阅这份 IC 实验报告的公式推导、物理单位与仿真结论一致性并打分。"

# 3) 受控自动“执行 → 授权验证 → 独立审查 → 返工”闭环（最多 2 轮，未通过门禁时 --fail-on-gate 返回 3）
python $ASTRA --mode loop --max-rounds 2 --min-score 85 --fail-on-gate `
  --verify-cmd "python -m unittest discover -s tests" --allow-host-verify `
  --cd . --prompt "完善 parser 模块并补全边界单元测试。"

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

MIT
