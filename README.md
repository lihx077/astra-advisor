<div align="center">

# astra-advisor

**Antigravity × Local OpenAI Codex CLI Multi-Agent Collaboration Plugin**

[![CI](https://github.com/lihx077/astra-advisor/actions/workflows/ci.yml/badge.svg)](https://github.com/lihx077/astra-advisor/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/lihx077/astra-advisor?display_name=tag)](https://github.com/lihx077/astra-advisor/releases)
[![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-brightgreen)](#prerequisites--compatibility)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

**English** | [简体中文](README_CN.md)

</div>

---

**astra-advisor** turns your locally logged-in **OpenAI Codex CLI** (defaulting to `gpt-6.3-astra`, or any model in your Codex account) into an automatic **independent code/plan reviewer, 0–100 scorer, `.docx` engineering/IC report auditor, unblocking advisor, and delegable multi-turn subagent** directly inside **Google Antigravity**—reusing your existing Codex CLI quota with **zero third-party relays, zero extra API keys, and zero Python dependencies**.

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                         Google Antigravity (Primary)                         │
│   Global Plugin: rules/AGENTS.md (auto-triggers) + skills/astra-advisor      │
└──────────────────────────────────┬───────────────────────────────────────────┘
                                   │ invokes hardened ask_astra.py (stdlib only)
                                   ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                 Local OpenAI Codex CLI (`codex login` quota)                 │
│  • review / git-review  (read-only, 0–100 gate, --profile, zero-dep .docx)   │
│  • advise / unblock     (read-only, architecture critique / ultra rescue)    │
│  • execute / fork       (workspace-write, thread_id, --worktree isolation)   │
│  • resume               (multi-turn continuation on the same thread_id)      │
│  • loop                 (execute → authorized verify → review → fix, ≤3 rds) │
└──────────────────────────────────────────────────────────────────────────────┘
```

> **Dogfooded & Battle-Tested**: `astra-advisor` audited its own codebase across **3 strict `ultra` self-review rounds** (`60 → 73 → 76`, zero `critical` findings), squashing 30+ security, subprocess, `.docx` OMML math, and installer edge cases, backed by **38 offline regression tests** passing **8/8 CI jobs** (Ubuntu + Windows × Python 3.10 / 3.11 / 3.13 / 3.14).

---

## Why astra-advisor?

- **Reuse your existing Codex CLI quota directly**: Calls `codex exec` / `review` / `resume` / `fork` against your local `codex login` session—no proxy servers, no wrapper IDE, no extra API keys.
- **Native Antigravity experience**: Installs as a standard global Antigravity plugin (`~/.gemini/config/plugins/astra-advisor`), automatically active across every workspace and toggleable with one click in Antigravity's Plugins page.
- **Decoupled Quality Gate (`ok` vs `review_passed`)**: Separates runtime success (`ok`) from quality acceptance (`review_passed`, `--min-score`, optional `--fail-on-gate` exit code `3`). Rejects duplicate JSON keys, `NaN`/`Infinity`, oversized integer bounds, and contradictory `critical + approve/approve_with_minor_fixes` verdicts.
- **True Multi-Agent Delegation & Multi-Turn Continuity**: Defaults to **`high`** effort (fast, responsive, quota-friendly) and persists `thread_id` across `execute`, `review`, `advise`, `unblock`, `fork`, `resume`, and `loop` (use `--ephemeral` for one-off calls)—so Antigravity actively delegates independent modules, heavy reasoning, and writing rewrites, and seamlessly continues via `resume`.
- **Practical Peer Polish vs. Strict Audit (`--strict`)**: Default `review` / `advise` uses a "sweat the big stuff, never rubber-stamp" peer/editor stance (gate `75`) covering factual/evidence gaps, narrative structure & signal-to-noise, blind-spot/counterexample stress tests, audience fit, and stripping stiff AI-isms while preserving strong author voice and giving concrete rewrite examples—never forcing software security nitpicks onto articles/reports (`--profile writing|report|ic-report|paper|plan`). Add `--strict` (`ultra`, gate `85`) for deep release/security audits.
- **Clean Deliverables & Out-of-Band Reviewer Context (`--review-note`)**: Prevents review-gaming annotation pollution (agents adding ugly parenthetical disclaimers or reviewer notes into your articles/reports/code just to raise review scores). Pass external context, template constraints, or missing-figure notes cleanly via `--review-note` / `--review-note-file` so only the reviewer sees them while your deliverables stay clean.
- **Zero-dependency `.docx` Report Audits**: Directly reads `.docx` design docs, lab reports, and IC/hardware reports via stdlib `zipfile` + `ElementTree`—supporting Transitional & Strict OOXML, content controls (`w:sdt`), `gridSpan` merged tables, and common Word OMML math equations (`sqrt`, fractions, superscripts/subscripts with balanced parens, `∑`/`∫`, matrices, functions).
- **Zero-quota Diagnostics & Local Stats**: `--doctor` validates Python, Codex CLI, login status, subcommands, MCP configs, and schemas; `--stats` aggregates cumulative calls, review pass rate, average score, and token usage in an independent user state directory (preserved across upgrades, never logging prompts or paths).

---

## 8 Collaboration Modes

| Mode (`--mode`) | Purpose | Default Effort | Sandbox Policy | Key Capabilities |
| :--- | :--- | :--- | :--- | :--- |
| `execute` | Delegable coding, testing, or writing subagent | `high` (`--strict` → `ultra`) | Default `workspace-write` | Persisted `thread_id`, `--profile`, `--add-dir`, `--worktree`, authorized `--full-access` |
| `resume` | Multi-turn continuation on any persisted `thread_id` | `high` (`--strict` → `ultra`) | **Default `read-only`** | Explicit `--sandbox workspace-write`, `--inherit-sandbox`, or authorized `--full-access` |
| `fork` | Branch an existing `thread_id` into an independent session | `high` (`--strict` → `ultra`) | Default `workspace-write` | Verifies new `thread_id != parent`, optional `--worktree` |
| `advise` | Editorial polish, anti-AI-ism critique & architecture trade-offs | `high` (`--strict` → `ultra`) | **Forced `read-only`** | Persisted by default, supports `--profile`, `--review-note`, and `--structured` JSON |
| `review` | Practical peer check (default gate `75`) or strict audit (`--strict` gate `85`) | `high` (`--strict` → `ultra`) | **Forced `read-only`** | Persisted by default, `--profile code\|plan\|writing\|report\|ic-report\|paper`, zero-dep `.docx`, `--review-note`, `--fail-on-gate` |
| `unblock` | Escalation when stuck in debugging loops | **`ultra`** | **Forced `read-only`** | Persisted by default (can follow with `resume`), strict troubleshooting JSON |
| `git-review` | Native `codex exec review` on Git diffs/commits | `high` (`--strict` → `ultra`) | **Forced `read-only`** | `--uncommitted` / `--base` / `--commit` freeform diff review |
| `loop` | Bounded **execute → verify → independent review → fix** loop | `high` (`--strict` / `--review-effort`) | Worker `workspace-write`; Reviewer **`read-only`** | 1–3 rounds (`--max-rounds`), explicit `--allow-host-verify` + `--verify-arg`, wrapper-managed `--worktree`, immutable `--image` SHA-256 snapshots |

---

## Prerequisites & Compatibility

- **Google Antigravity** (global plugins directory `~/.gemini/config/plugins/`)
- **Python 3.10+** (**3.11+ recommended** for built-in `tomllib` full MCP config parsing; **zero third-party packages**)
- **OpenAI Codex CLI** (verified on Windows 11 + Python 3.14.7 + `codex-cli 0.177.4`, plus CI across Ubuntu & Windows × Python 3.10–3.14):
  ```bash
  npm install -g @openai/codex
  codex login
  codex login status
  ```

---

## Quick Install, Upgrade & Uninstall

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

- **Safe Upgrades**: Re-run the installer anytime. Customized `rules/AGENTS.md` is automatically backed up (pass `-PreserveRules` / `PRESERVE_RULES=1` to keep your edits; pass `-MigrateLegacy` / `MIGRATE_LEGACY=1` only when upgrading pre-marker installs).
- **Safe Uninstall**: Run `.\uninstall.ps1` (Windows) or `./uninstall.sh` (macOS / Linux). Both enforce exclusive locks, source-repo non-overlap, symlink checks, and `.astra-advisor-managed` ownership verification.

---

## Configuration (Environment Variables)

Precedence: **CLI flags (`--model` / `--effort` / `--strict`) > Environment variables > Plugin defaults**.

| Environment Variable | Default | Description |
| :--- | :--- | :--- |
| `ASTRA_ADVISOR_MODEL` | `gpt-6.3-astra` | Set to `auto` to inherit `~/.codex/config.toml` default model |
| `ASTRA_ADVISOR_EFFORT` | `high` | Everyday collaboration reasoning effort (`auto`/`none`/`low`/`medium`/`high`/`xhigh`/`ultra`/`max`) |
| `ASTRA_ADVISOR_STRICT_EFFORT` | `ultra` | Reasoning effort for `--strict` reviews and `unblock` |
| `ASTRA_ADVISOR_TIMEOUT` | `1800` | Hard subprocess timeout in seconds |
| `ASTRA_ADVISOR_STATS_FILE` | User state dir `usage_stats.jsonl` | Optional override (`%LOCALAPPDATA%\astra-advisor\usage_stats.jsonl` on Win, `~/.local/state/astra-advisor/usage_stats.jsonl` on POSIX) |

---

## CLI Examples

### Windows (PowerShell)

```powershell
$ASTRA = "$env:USERPROFILE\.gemini\config\plugins\astra-advisor\skills\astra-advisor\scripts\ask_astra.py"

# 1) Zero-quota environment check & cumulative usage analytics
python $ASTRA --doctor
python $ASTRA --stats

# 2) Strict .docx engineering / IC report audit with --review-note (keeps deliverables clean!)
python $ASTRA --mode review --strict --persist --profile ic-report --min-score 85 --fail-on-gate `
  --cd . --context-file docs/design_report.docx `
  --review-note "Figures 2-3 are external waveform screenshots not visible in text extraction; do not deduct points or ask for inline parenthetical notes." `
  --out review_report.json `
  --prompt "Audit this IC lab report for formula derivations, physical units, and simulation consistency."

# 3) Bounded execute -> authorized host verify -> independent review -> fix loop (max 2 rounds)
python $ASTRA --mode loop --max-rounds 2 --min-score 85 --fail-on-gate `
  --verify-arg python --verify-arg=-m --verify-arg unittest --verify-arg discover --verify-arg=-s --verify-arg tests `
  --allow-host-verify --cd . --prompt "Harden the parser module and add edge-case unit tests."

# 4) Delegate to a subagent & continue the same thread across turns
python $ASTRA --mode execute --cd . --prompt "Add unit tests for edge cases and run verification."
python $ASTRA --mode resume --sandbox workspace-write --session-id "<thread_id>" --cd . `
  --prompt "Add malformed-input test cases and re-run."
```

### macOS / Linux

```bash
ASTRA="$HOME/.gemini/config/plugins/astra-advisor/skills/astra-advisor/scripts/ask_astra.py"

python3 "$ASTRA" --doctor
python3 "$ASTRA" --stats
python3 "$ASTRA" --mode review --strict --profile report --cd . --context-file docs/design_report.docx \
  --out review_report.json --prompt "Audit this design report and score it 0-100."
```

---

## Security & Reliability Highlights

- **Trusted PATH Resolution**: Excludes CWD, relative PATH entries, and active workspace subdirectories when locating `git`, `codex`, `node`, and `taskkill` (using Win32 `GetSystemDirectoryW` on Windows).
- **Explicit Host Verification Boundary**: `--verify-arg` / `--verify-cmd` in `loop` requires `--allow-host-verify`, defaults to `shell=False` (refusing `.bat`/`.cmd` without `--verify-shell`), runs with a minimal environment allowlist, scrubs command literals/credentials before truncation, and passes only exit code/status to the remote reviewer by default.
- **Process-Tree Timeout Cleanup**: Monitors both `stdout` and `stderr` pipes against a unified deadline and terminates full descendant process trees via Windows Job Object + `taskkill /F /T` or POSIX process groups (exit code `124`).
- **Dynamic Per-Stage MCP Isolation**: Discovers user & project `.codex/config.toml` MCP servers and disables them for headless runs unless `--keep-mcp` is specified (re-checked on every stage of `loop`).
- **Data Framing & Boundary Checks**: Enforces `--cd` path boundaries and sensitive-file blocking across all inputs/outputs, wraps attachments and feedback in randomized nonce passive-data boundaries, and writes `--out` atomically only on success.

---

## Running the Offline Regression Suite

```bash
python plugin/skills/astra-advisor/scripts/test_ask_astra.py
```

Runs all **38 offline tests** using an isolated mock Codex CLI (no Codex installation or quota required).

---

## License

[MIT](LICENSE)
