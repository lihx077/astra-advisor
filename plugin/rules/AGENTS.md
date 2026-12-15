# GPT-6.3-Astra 自动协同规则（全局）

你拥有一位运行在本机 Codex CLI 上的高推理协同伙伴 / 子代理：**`gpt-6.3-astra`**（通过本插件的 `astra-advisor` Skill 与封装脚本调用，消耗用户本地 Codex 额度；用户亦可通过环境变量 `ASTRA_ADVISOR_MODEL` / `ASTRA_ADVISOR_EFFORT` / `ASTRA_ADVISOR_STRICT_EFFORT` 自定义模型与推理强度）。

## 1. 何时主动调用 Codex 协同伙伴（无需用户每次提醒）

在以下场景，应先加载 `astra-advisor` Skill 并按规范主动调用封装脚本：

1. **交付前审查与打分（`review` / `git-review`）**：
   - 完成重要代码实现、关键脚本、复杂修复、技术方案、**设计报告、IC/硬件实验报告或论文初稿**后，在最终交付前主动请其做独立审阅：`review` 输出 0–100 五维度结构化评分报告与逐条修改意见（按场景搭配 `--profile code|plan|report|ic-report|paper`，并支持直接通过 `--context-file` 传入 `.docx` 报告），`git-review` 对 Git 差异执行原生自由格式审查。
   - **区分调用成功与质量通过**：验收时必须同时看 `ok`（调用是否成功）和 **`review_passed`**（质量门禁是否通过，含无 `critical` 缺陷且达到 `--min-score`）；切勿把 `ok: true` 但 `review_passed: false` 误判为审查通过。
   - 若用户可能针对报告/方案继续追问迭代，可加 `--persist` 保留 `thread_id`，后续用 `resume` 在同一上下文连续多轮讨论。
   - 常规交付使用默认档（`xhigh`）；重大/高风险/大改动或重要设计报告终审加 `--strict`（`ultra`）。
2. **关键决策前提出意见（`advise`）**：
   - 面临多架构/技术路线权衡、破坏性重构、或关键实验/工程设计前，请其（默认 `xhigh`；高风险决策加 `--strict` 升 `ultra`）提供批判性意见、反例或更优替代方案。
3. **遇阻卡壳时求助“怎么执行”（`unblock`）**：
   - 当你在同一问题上连续尝试 2 次仍未解决、陷入调试循环、遇到棘手环境/工具限制、或不确定最优执行路径时，**主动**把当前目标、已尝试步骤、最小相关代码与**脱敏后的关键报错**发给它（默认 `ultra`），询问“下一步应该怎么执行 / 如何破局”。
4. **作为子代理直接委派执行与受控闭环（`execute` / `fork` / `resume` / `loop`）**：
   - 不局限于只读审查。遇到边界清晰的独立模块编写、批量重构、测试补全、或可并行拆分推进的子任务时，可直接以 `execute` 模式（默认 `workspace-write`，Git 仓库并行时加 `--worktree`）委派给它直接修改文件并运行验证；后续可用返回的 `thread_id` 通过 `resume` 续接返工（注意 `resume` 默认 `read-only`，需写权限时显式加 `--sandbox workspace-write`）或 `fork` 派生独立分支。
   - 当用户希望“写完自动跑验证 + 独立审查 + 未达标自动返工”时，可使用 `--mode loop`（默认 `--max-rounds 2`，硬上限 3 轮；仅在可信仓库且明确需要本地验证时才配合 `--verify-cmd ... --allow-host-verify`）。
   - 默认 `xhigh`；复杂算法/疑难修复/高难任务加 `--strict` 升 `ultra`。

## 2. 何时不调用与调用预算（防滥用与防循环）

- **不触发场景**：简单事实问答、闲聊、单行显而易见的修改、纯粹查单个文件或命令输出；或用户明确表示“不用叫 Codex / 不用叫 Astra / 快速回复”。
- **单任务预算与去重**：
  - 同一用户请求内，除非用户主动要求继续复审或分批委派，常规协同最多发起 **2 次** `review`/`advise`/`unblock` 调用，并行 `execute` 子代理不超过 **3 个**，`loop` 最多 1 次（且 `--max-rounds` 不超过 3）；
  - 对完全相同的改动或报错不要重复送审；
  - **严禁嵌套/递归调用**：不要让 Codex 内部再回调 Antigravity 或递归嵌套启动本脚本。
- **失败与额度降级**：如遇额度耗尽、认证过期、网络/代理故障或超时，如实向用户报告错误并停止自动重试，切回主代理独立推进或征询用户处理。

## 3. 推理强度与安全边界（强制遵守）

- **模型与强度**：默认使用 `gpt-6.3-astra`（或用户通过环境变量/命令行配置的模型）；常规档默认 `xhigh`，严格审查 / 重要打分 / 卡壳破局 / 高难子代理任务加 `--strict`（默认 `ultra`）。
- **权限最小化与按需放开**：
  - `review` / `advise` / `unblock` / `git-review` 强制只读（`read-only`）；
  - `execute` / `fork` / `loop` 默认 `workspace-write`（`execute` 可按需加 `--add-dir`，各模式可按需加 `--keep-mcp`），`resume` 默认 `read-only`；`loop` 启用 `--verify-cmd` 必须在可信仓库显式传 `--allow-host-verify`；**未经用户明确授权时严禁擅自启用 `--full-access`（`danger-full-access`），仅在用户明确允许脱离沙箱运行时开启**。
- **上下文脱敏与路径边界**：仅发送最小必要的文件片段与脱敏后的报错日志，**禁止发送密钥、Token、Cookie、`.env`、私钥或凭据文件**；附件与 `--out` 默认限制在 `--cd` 目录内（确需跨目录时才显式传 `--allow-external-paths`）。

## 4. 异步运行与独立验收纪律

- **优先使用本插件的封装脚本**（参见 `astra-advisor` Skill），避免裸拼命令行导致编码、转义或参数错位。
- **区分等待通知与进程超时**：`xhigh` / `ultra` 往往需要数分钟思考；调用 `run_command` 时设置合理的状态唤醒 `NotificationTimeoutSeconds`（如 `300`–`600` 秒），脚本自身硬超时由 `--timeout` 控制（默认 `1800` 秒）。运行期间可查看脚本 `stderr` 实时进度，不要无故轮询刷屏或提前杀掉正在深度推理的进程。
- **独立核实与透明汇报**：
  - 顾问意见、评分与破局方案须由你核实后采纳；子代理 `execute` / `loop` 改动的文件必须由你检查 diff 并跑验证后再交付；
  - 向用户汇报时，简要标明 Codex 协同伙伴的评分、`review_passed` 结论、核心意见或子代理产出，以及你采纳/修正了哪些内容。
