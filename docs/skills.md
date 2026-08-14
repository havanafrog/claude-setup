# Skills

Reference for what is installed and when each piece is worth invoking.

## ponytail — less code

Always on once enabled. Forces the laziest solution that actually works: question whether the code needs to exist at all, reach for the standard library before writing custom code, native platform features before adding a dependency, one line before fifty.

| Command | Does |
|---|---|
| `/ponytail lite\|full\|ultra` | Set intensity. `full` is the default |
| `/ponytail-review` | Review a diff for over-engineering only — what to delete |
| `/ponytail-audit` | Same, but scans the whole repo instead of a diff |
| `/ponytail-debt` | Collect every `ponytail:` comment into a debt ledger |
| `/ponytail-gain` | Benchmark scoreboard |
| `/ponytail-help` | Quick reference |

Deliberate shortcuts get marked with a `ponytail:` comment naming the ceiling and the upgrade path, which is what `/ponytail-debt` later harvests.

## caveman — less prose

Compresses output: articles, filler, pleasantries and hedging get dropped. Code, technical terms and error strings stay exact. Roughly 65% fewer output tokens across the benchmark set.

| Command | Does |
|---|---|
| `/caveman lite\|full\|ultra\|off` | Set intensity |
| `/caveman-stats` | Real session token usage, lifetime savings, USD |
| `/caveman-compress <file>` | Compress a memory file (CLAUDE.md, todos) in place — saves *input* tokens every session. Backup written to `FILE.original.md` |
| `/caveman-init` | Drop an always-on activation rule into the current repo |
| `/caveman-commit` | Terse commit message |
| `/caveman-review` | One-line review comments |
| `/caveman-help` | Quick reference |

It backs off automatically for security warnings, irreversible-action confirmations, and anywhere compression would create ambiguity.

### cavecrew subagents

Subagent output is compressed before it re-enters the main context, so delegating costs the main thread roughly 60% less than the vanilla equivalent.

- `cavecrew-investigator` — read-only code locator, returns a `file:line` table. Cheaper than `Explore`
- `cavecrew-builder` — bounded 1–2 file edits. Refuses 3+ file scope
- `cavecrew-reviewer` — diff review, one severity-tagged line per finding

### Workflow skills

`investigate-first`, `surgical-patch`, `safe-refactor`, `lean-build`, `migration`, `verify-and-stop` — task-shaped skills that pair with the compression.

## claude-context-optimizer (cco) — measurement

Does not reduce anything by itself. It tells you where the tokens went, which is what makes the other two worth tuning.

| Command | Does |
|---|---|
| `/cco` | Dashboard — budget, spend, tokens saved, waste |
| `/cco-pack` | Build a minimal context pack for the current task |
| `/cco-anatomy` | Compact project map, so files need not be opened to be understood |
| `/cco-overhead` | Audit the fixed per-session overhead: system prompt, MCP tools, agents, CLAUDE.md, memory |
| `/cco-claudemd` | Find bloat in CLAUDE.md |
| `/cco-shield` | Suggest `.contextignore` rules from observed waste |
| `/cco-report`, `/cco-roi`, `/cco-digest` | Usage reports |
| `/cco-task` | Track tokens and cost per task |

`/cco-overhead` is the useful starting point — fixed overhead is paid on every single session, so it compounds.

## superpowers — process

Official plugin. No token angle; these set the approach before implementation skills carry it out.

`brainstorming` (before any creative work), `test-driven-development`, `systematic-debugging` (before proposing any bug fix), `writing-plans`, `executing-plans`, `verification-before-completion`, `requesting-code-review`, `receiving-code-review`, `using-git-worktrees`.

These *cost* tokens rather than saving them. Worth it on real features, skip on small mechanical edits.

## Not installed

[claude-code-router](https://github.com/musistudio/claude-code-router) routes Claude Code requests through a local proxy to other providers — DeepSeek, Gemini, OpenRouter, or a local Ollama model. Background work goes to a cheap model, real reasoning stays on Claude. Much larger savings than anything above, with two real costs: weaker tool-use accuracy on the cheap models, and prompts leaving for a third-party API.

## Order of effect

1. `/cco-overhead` — find the fixed cost paid every session
2. `/caveman-compress CLAUDE.md` — cut input tokens permanently
3. ponytail + caveman running — cut output tokens per turn
4. `cavecrew-*` subagents for search and review — keep the main context small
