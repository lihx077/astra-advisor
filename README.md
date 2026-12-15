# astra-advisor — Antigravity × Codex CLI 自动协同插件

让 **Google Antigravity** 与你本机已登录的 **OpenAI Codex CLI**（默认 `gpt-6.3-astra`，亦支持任意 Codex 模型）自动协同工作——把你闲置的 Codex 额度变成 Antigravity 的**独立审查员、打分专家、破局顾问和可执行子代理**。

---

## 核心特性

- **零第三方中转，直接消耗本机 Codex 额度**：通过 `codex exec` 直接复用你本机 `codex login` 的登录态，无需额外 API Key。
- **自动触发 + 全局一键开关**：以 Antigravity 全局插件（`rules/AGENTS.md` + `SKILL.md` + 零第三方依赖 Python 包装脚本）形式安装，打开任意项目自动生效，可在插件页随时一键启停。
- **7 种协作模式与清晰权限边界**：
  - `review`：交付前独立审阅代码、技术方案、**设计报告、实验报告或论文**并输出 0–100 五维度打分（逻辑/技术正确性、完整度、严谨性/健壮性、安全/合规、清晰/可维护性）与具体修改意见，**强制 `read-only`** + 本地 JSON Schema 强校验（无论默认或显式评分 Schema，存在 `critical` 缺陷时自动拒绝 `approve`）；加 `--persist` 可保留 `thread_id` 方便多轮追问。
  - `git-review`：调用原生 `codex exec review` 对 Git 差异做自由格式审查，**强制 `read-only`**。
  - `advise`：关键架构决策与重构前的第二视角批判意见，**强制 `read-only`**。
  - `unblock`：主代理连续卡壳或遇到疑难报错时自动求助“怎么执行 / 如何破局”，**强制 `read-only`** + 默认严格档（`ultra`）。
  - `execute` / `fork`：把 Codex 当成可读写子代理直接派活，默认 **`workspace-write`**（Git 仓库支持 `--worktree` 隔离并行分支并经 Git 核验后回传 `worktree_path`，强制校验 `thread_id`；经用户明确授权后也可通过 `--full-access` 脱离沙箱运行，或加 `--add-dir` / `--keep-mcp` 扩展能力）。
  - `resume`：基于 `thread_id` 连续进行多轮对话、追问或返工，**默认 `read-only`**（需要写权限或全权限时显式传 `--sandbox workspace-write`、`--inherit-sandbox` 或 `--full-access`）。
- **面向长耗时深度推理**：支持 `xhigh` / `ultra` 深度思考，实时流式输出 `[astra]` 进度到 `stderr`；超时通过 **Windows Job Object（尽力而为绑定 + `taskkill /F /T` 兜底）/ POSIX 进程组** 清理子进程并返回退出码 `124`。
- **安全与跨机器护栏**：
  - 动态探测用户级 `~/.codex/config.toml` 与项目级 `.codex/config.toml` 中已存在的 MCP 服务器按需隔离，区分 `discovered` / `disabled` / `unmanageable`（Python 3.11+ 使用标准库 `tomllib` 完整解析；Python 3.10 降级为正则扫描并标记未完整解析，可加 `--strict-mcp-isolation` 强制要求完整隔离）；
  - 统一校验所有文件入口（`--context-file`、`--prompt-file`、`--image`、`--schema`、`--out`）的敏感路径（`.env`、私钥、`auth.json`、`*secret*`、`*token*`、`*cookie*`、`*credentials*`）与 `--cd` 目录边界（外部路径需显式传 `--allow-external-paths`），拒绝 `--out` 经过符号链接；
  - 附件正文以 JSON 序列化并包裹随机 Nonce 边界；失败诊断日志默认递归脱敏 JSON 与纯文本凭据；
  - 安装与卸载脚本强制校验源码仓双向非重叠、祖先符号链接、插件名及 `.astra-advisor-managed` 归属标记，采用同级暂存目录完整性校验 + 备份目录切换 + 切换失败自动回滚，并在升级前自动备份用户修改过的 `rules/AGENTS.md`。

---

## 前置条件与已测兼容性

- **Google Antigravity**（支持全局插件目录 `~/.gemini/config/plugins/`）
- **Python 3.10+**（推荐 **3.11+** 以启用内置 `tomllib` 完整 MCP 配置解析；零第三方依赖）
- **OpenAI Codex CLI**（已在本机 Windows 11 + Python 3.14.7 + **`codex-cli 0.177.4`** 实测通过全部 7 种模式与 `ultra` 档审查；使用前需登录）：
  ```bash
  npm install -g @openai/codex
  codex login
  codex login status
  ```

> **隐私、权限与额度说明**：启用本插件后，Antigravity 主代理会在规则允许的节点调用本机 Codex CLI，消耗你的本地 Codex 额度，并将脱敏后的最小必要上下文发送给 Codex 模型；在 `execute` / `fork` 模式下子代理具备 `workspace-write` 写权限，由主代理检查 diff 并验收。包装器脚本在宿主权限下运行，默认把所有读写文件入口限制在 `--cd` 内。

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

- **安全升级**：重复运行安装脚本即可升级；若你曾手动修改过 `rules/AGENTS.md`，脚本会自动备份旧规则文件（加 `-PreserveRules` 或 `PRESERVE_RULES=1` 可直接保留你的自定义规则；升级早期无标记版本可加 `-MigrateLegacy` 或 `MIGRATE_LEGACY=1`）。
- **安全卸载**：Windows 运行 `.\uninstall.ps1`，macOS / Linux 运行 `./uninstall.sh`（严格校验 `.astra-advisor-managed` 标记并拒绝源码仓目录与非插件目录）。

---

## 自定义默认模型与推理强度

优先级：**命令行参数 (`--model` / `--effort` / `--strict`) > 环境变量 > 插件默认值**。

| 环境变量 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `ASTRA_ADVISOR_MODEL` | `gpt-6.3-astra` | 设为 `auto` 则自动继承 `~/.codex/config.toml` 默认模型 |
| `ASTRA_ADVISOR_EFFORT` | `xhigh` | 常规场景推理强度（`auto`/`none`/`low`/`medium`/`high`/`xhigh`/`ultra`/`max`） |
| `ASTRA_ADVISOR_STRICT_EFFORT` | `ultra` | `--strict` 终审与 `unblock` 破局档位 |
| `ASTRA_ADVISOR_TIMEOUT` | `1800` | 单次调用硬超时（秒） |

---

## 常用命令行示例

### Windows (PowerShell)

```powershell
$ASTRA = "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py"

# 1) 零额度环境与 CLI 能力自检
python $ASTRA --doctor

# 2) 严格审阅代码或设计报告并按 0-100 五维打分（加 --persist 可保留 thread_id 连续多轮追问）
python $ASTRA --mode review --strict --persist --cd . --context-file docs/design_report.md --out review_report.json `
  --prompt "请严格审阅这份设计报告并按 0-100 打分，逐条指出逻辑漏洞、论证薄弱点并给出具体修改意见。"

# 3) 委派子代理到独立 Git worktree 写代码与单测
python $ASTRA --mode execute --worktree --cd . `
  --prompt "补充边界单元测试并运行验证，完成后汇报改动与测试结果。"

# 4) 多轮续接同一线程返工（显式授予写权限）
python $ASTRA --mode resume --sandbox workspace-write --session-id "<thread_id>" --cd . `
  --prompt "请再补充异常输入用例并重跑测试。"

# 5) 原生 Git 差异自由格式审查
python $ASTRA --mode git-review --strict --uncommitted --cd .
```

### macOS / Linux

```bash
ASTRA="$HOME/.gemini/config/plugins/astra-advisor/skills/astra-advisor/scripts/ask_astra.py"

python3 "$ASTRA" --doctor
python3 "$ASTRA" --mode review --strict --cd . --context-file src/app.py --out review_report.json \
  --prompt "请严格审查 src/app.py 的正确性、边界条件与安全风险并打分。"
```

---

## 本地运行离线回归测试

所有单元测试均通过模拟 Codex CLI 离线运行（无需登录、不消耗任何额度）：

```bash
python plugin/skills/astra-advisor/scripts/test_ask_astra.py
```

---

## License

MIT
