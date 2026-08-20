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

## notion-local — Notion over a local MCP server

Runs Notion's own MCP server (`@notionhq/notion-mcp-server`) as a local stdio process, authenticated with a personal internal integration token. Nothing leaves the machine except calls to `api.notion.com`.

The reason to prefer this over the hosted OAuth server at `mcp.notion.com`: the token can stay out of every config file. `claude mcp add --env` normally writes the secret into `~/.claude.json` in plaintext, but a `${VAR}` in an `--env` value is stored literally and expanded when the server launches:

```powershell
setx NOTION_TOKEN "ntn_xxxxxxxxxxxx"     # then open a NEW terminal
claude mcp add --env 'NOTION_TOKEN=${NOTION_TOKEN}' --scope user notion -- npx -y @notionhq/notion-mcp-server
```

Single quotes matter — in PowerShell double quotes, `${NOTION_TOKEN}` expands at add time and bakes the secret in.

Two things that waste an hour if you don't know them:

- **A fresh integration sees nothing.** Access is per page: `•••` → Connections → pick the integration. Sub-pages inherit. `✔ Connected` in `claude mcp list` only means the process started — it validates neither the token nor the sharing.
- **Databases are two-level in API `2025-09-03`.** A database contains data sources and rows live on the data source, so `API-retrieve-a-database` → data source id → `API-query-data-source`. Passing a database id straight to the query tool fails.

The server exposes 24 `API-*` tools. Prefer `API-retrieve-page-markdown` / `API-update-page-markdown` for page bodies — one call each, where the block tools need a recursive walk.

## worklog — session log into Notion

`/worklog` only; it never fires on its own. Writes the current session to a Notion database as **one row per session**, titled `YYYY-MM-DD · session name`, with the individual pieces of work as rows of an inline "저장 포인트" database on that page.

Uses the **hosted** Notion MCP (`notion-*` tools), not `notion-local`'s `API-*` tools. Don't mix them.

```powershell
claude mcp add --transport http --scope user notion https://mcp.notion.com/mcp
```

Use `--scope user`. Local scope binds the server to one project folder, and then `/worklog` dies at the connection check everywhere else.

`scripts/session_name.py` supplies the title so it is never guessed:

| Call | Gives |
|---|---|
| `--cwd "<project folder>"` | The session running in that folder |
| `<transcript.jsonl>` | One past session |
| `--queue` | Everything backed up in `queue.jsonl` |

Name resolution falls through `/rename` title → Claude Code's auto slug → first prompt. The date is the session's **start** date, so a session that crosses midnight stays one row.

`os.getcwd()` cannot identify the current session — hooks and tools launch Python from an unrelated cwd such as `System32` — and `sessions\*.json` `status` cannot either, since several sessions report `busy` at once. Hence `--cwd`.

`scripts/queue.py` (SessionEnd) and `scripts/nudge.py` (SessionStart) are optional: the first appends ended sessions to `queue.jsonl`, the second nudges the next session to flush them. Wire them up in `settings.json` `hooks` if you want the backlog; `/worklog` flushes the queue on its own regardless. Fully automatic logging is not worth it — a SessionEnd hook gets killed before async work finishes, and the hosted Notion MCP is not attached in hook context anyway.

## Not installed

[claude-code-router](https://github.com/musistudio/claude-code-router) routes Claude Code requests through a local proxy to other providers — DeepSeek, Gemini, OpenRouter, or a local Ollama model. Background work goes to a cheap model, real reasoning stays on Claude. Much larger savings than anything above, with two real costs: weaker tool-use accuracy on the cheap models, and prompts leaving for a third-party API.

## Order of effect

1. `/cco-overhead` — find the fixed cost paid every session
2. `/caveman-compress CLAUDE.md` — cut input tokens permanently
3. ponytail + caveman running — cut output tokens per turn
4. `cavecrew-*` subagents for search and review — keep the main context small
