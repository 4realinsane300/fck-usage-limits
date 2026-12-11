<p align="center"><img src="assets/banner.png" alt="FCK USAGE LIMITS: the cloud session is at 100%, the local model on your GPU keeps going" width="100%"></p>

<h1 align="center">FCK USAGE LIMITS</h1>

<p align="center"><b>Your agent hits 100%. It doesn't stop.</b><br>Claude Code, Codex and OpenCode keep working on a free model on your own computer, from the exact step they stopped at.</p>

<p align="center"><a href="PROMPT.md">The prompt</a> · <a href="#set-it-up">Set it up</a> · <a href="#at-100">At 100%</a> · <a href="#the-models">The models</a> · <a href="#the-agents">The agents</a> · <a href="#faq">FAQ</a></p>

---

Every coding plan has a wall. A 5 hour window, a weekly cap, a quota. You hit it in the middle of a task and your agent just stops.

**FCK USAGE LIMITS** puts a free open model on your computer behind the agents you already use. One file, `HANDOFF.md`, carries the task across. At 100% the work moves to your local model and keeps going. When your limit resets, it moves back.

## Work, switch, mix

| | |
|---|---|
| **Work** | Use your agent like always. After every step it rewrites `HANDOFF.md`: the goal, what's done with proof, what's next. |
| **Switch** | At 100% Claude Code opens a new window by itself: the same Claude Code, now on your local model, reading the handoff and carrying on. Codex and OpenCode switch with one command. |
| **Mix** | Run the local model next to the cloud one any time. The cloud agent tags each step `[cloud]` or `[local]` and the local model takes the `[local]` ones: bulk edits, tests, docs, scripts. Your cloud limit lasts way longer. |

## Set it up

**A. One paste.** Copy [PROMPT.md](PROMPT.md) into the agent you use most. It installs everything, picks your model, tests it and fills the handoff from your current task.

**B. One command.** Clone this repo and point the installer at your project:

```bash
# macOS, Linux, Windows with Git Bash
git clone https://github.com/4realinsane300/fck-usage-limits
bash fck-usage-limits/install.sh /path/to/your/project
```

```powershell
# Windows PowerShell
git clone https://github.com/4realinsane300/fck-usage-limits
powershell -ExecutionPolicy Bypass -File fck-usage-limits\install.ps1 C:\path\to\your\project
```

It reads your GPU, picks the model, keeps everything already in your files and never adds anything twice. Then, once per computer:

1. Install [Ollama](https://ollama.com/download) 0.40.21 or newer.
2. Set its context to 64k. Windows: `[Environment]::SetEnvironmentVariable('OLLAMA_CONTEXT_LENGTH', '65536', 'User')`, then quit Ollama from the tray and open it again. Mac: Ollama in the menu bar, Settings, Context length 64k. Linux: `sudo systemctl edit ollama`, add `Environment="OLLAMA_CONTEXT_LENGTH=65536"` under `[Service]`, then `sudo systemctl restart ollama`.
3. `ollama pull` the model the installer printed, then check it: `bash .fck/fck.sh check` (PowerShell: `powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 check`).

## At 100%

```text
1. Claude Code stops: "You've hit your session limit"
2. The hook stamps HANDOFF.md and opens a new window
3. Same Claude Code, now on your local model: "pick it up"
4. It checks git diff, tells you where it picks up and keeps going
```

Limit reset? Type `/exit` in the local window, run plain `claude` and say `pick it up`. The cloud model continues from what the local one did.

Switch by hand any time:

| | macOS · Linux · Git Bash | Windows PowerShell |
|---|---|---|
| Claude Code on your model | `bash .fck/fck.sh` | `powershell -ExecutionPolicy Bypass -File .fck\fck.ps1` |
| Codex on your model | `bash .fck/fck.sh codex` | `powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 codex` |
| OpenCode on your model | `bash .fck/fck.sh opencode` | `powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 opencode` |
| Mix: local next to cloud | `bash .fck/fck.sh mix` | `powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 mix` |
| Which model, does it fit | `bash .fck/fck.sh check` | `powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 check` |

## The models

Official models from the Ollama library that call tools, so the agent can read files, run commands and edit code. Checked on Ollama, Dec 11 2026. Speed comes from your GPU's own memory, so the installer reads it and picks for you.

| Your computer | Model | Download | |
|---|---|---|---|
| 8 GB GPU, or no GPU | `qwen3.5:4b` | 3.3 GB | Fast on any GPU. Runs on a CPU too, slowly |
| 12 to 16 GB GPU · Mac with 16 GB | `qwen3.5:9b` | 6.6 GB | The sweet spot for most laptops |
| 24 GB GPU · Mac with 32 GB | `qwen3.8:27b` | 18 GB | Dense 27B, a big step up |
| 48 GB GPU · Mac with 64 GB · no GPU and 48 GB RAM | `qwen4` **NEW** | 36 GB | Qwen4 35B-A3B, Qwen's newest open model. Only 3B weights work per token, so it stays fast. Tools, thinking and vision |

Check yours with `bash .fck/fck.sh check`. **100% GPU** means it fits. Want another model? Put its Ollama name on the `LOCAL:` line of `HANDOFF.md`.

The local window is a light Claude Code, so a 64k model has room to work: your CLAUDE.md and hooks, the core tools (Bash, Read, Edit, Write, Glob, Grep, plus PowerShell on Windows), no MCP servers or skills. And a guard, `.fck/guard.json`: whatever the local model decides, Claude Code blocks it from committing, pushing, changing git settings, `rm -rf` and `Remove-Item`.

## The agents

| | At 100% you see | The switch |
|---|---|---|
| **Claude Code** | "You've hit your session limit" | **Automatic.** Its `StopFailure` hook (matcher `rate_limit`) opens the local window |
| **Codex** | "You've hit your usage limit" | `bash .fck/fck.sh codex`: the same Codex in its `--oss` mode on your model |
| **OpenCode** | your provider's limit error | `bash .fck/fck.sh opencode`: OpenCode through `ollama launch`, then say `pick it up` |
| **Anything else** | its own limit message | Open the local window with `bash .fck/fck.sh` and say `pick it up`. The handoff is plain text, so any agent can read it |

## The handoff, mid switch

```text
LOCAL: qwen3.5:9b
GOAL: Stripe checkout for the shop
DONE: 1 products API (npm test: 6 pass) · 2 cart · 3 checkout · 4 webhook (stripe: 200)
NOW: 5 order emails: template done, send hook next
NEXT: [local] 6 tests · [cloud] 7 review and deploy
FILES: api/webhook.ts · emails/order.tsx
CHECK: npm test · stripe trigger checkout.session.completed
LAST: Claude Code hit its usage limit at 15:47. Switched to qwen3.5:9b on this computer.
```

## What's in here

```text
PROMPT.md                   the one paste setup
install.sh / install.ps1    the one command setup
kit/HANDOFF.md              the empty handoff
kit/AGENTS.md               the rules every agent reads
kit/fck.sh / kit/fck.ps1    the switch: claude (default), codex, opencode, mix, check, and the hook at 100%
kit/guard.json              the guard for the local window: no commit, push, git config, rm -rf or Remove-Item
kit/hook.json               the hook entry for Claude Code (hook.windows.json for PowerShell)
```

## FAQ

**Is it really unlimited?**
On usage, yes. The model runs on your own computer. No meter, nothing to reset. Speed depends on your GPU and RAM.

**Is it as smart as Claude or GPT?**
No. A local model is weaker on hard tasks. That's why the mix keeps `[cloud]` steps on the cloud and gives the local model the rest: fixes, tests, refactors, scripts, docs.

**Does my code leave my computer?**
Not on the local model. Ollama serves it on your machine. Skip any model with a `:cloud` tag, those run on Ollama's servers.

**Is this allowed?**
Every agent stays its own official app on your own login. The switch uses Ollama's own `ollama launch claude` and Codex's own `--oss` mode. No login is shared or moved.

**No GPU?**
It runs on the CPU, slowly. The first reply can take a few minutes. A GPU or an Apple chip makes it fast.

**Why 64k context?**
Agents send whole files and tool results. Ollama starts most computers at a smaller context, which breaks the agent.

**Can the local model wreck my repo?**
The guard stops the risky git commands, `rm -rf` and `Remove-Item` before they run, and every other command still asks you unless you allowed it.

**What if it stops mid step?**
Every agent checks the handoff against `git diff` before it starts, so a half done step gets finished first.

---

<p align="center">MIT · made by <a href="https://x.com/4rblaber">@4rblaber</a> · <a href="https://freellmhub.biz">freellmhub.biz</a><br><sub>Idea and parts of the scripts adapted from <a href="https://github.com/Carm1ne6/rip-usage-limits">rip-usage-limits</a> (MIT)</sub></p>
