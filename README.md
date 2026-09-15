# claude-setup

My Claude Code plugin setup, kept in one place so a new machine can be brought up with a single command.

Everything here is aimed at one thing: using fewer tokens per session without losing capability.

## Install

```powershell
git clone https://github.com/havanafrog/claude-setup.git
cd claude-setup
powershell -ExecutionPolicy Bypass -File install.ps1
```

The script adds the three plugin marketplaces, installs the plugins, copies `statusline.ps1` into `~/.claude/`, and writes `settings.json` with your own user path substituted in. An existing `settings.json` is backed up to `settings.json.bak` first.

Restart Claude Code afterwards.

## What's here

| File | Purpose |
|---|---|
| `install.ps1` | Marketplace registration, plugin install, config placement |
| `settings.json` | Model, enabled plugins, statusline. `__USERPROFILE__` is replaced at install time |
| `statusline.ps1` | Combined status badge — context/rate-limit usage row plus each plugin's own badge, since Claude Code allows only one `statusLine` command |
| `docs/skills.md` | What each plugin and skill actually does, and when to reach for it |
| `tools/token-usage.js` | Sums token usage straight from the session transcripts — see below |

## Token usage

`/cost` covers the current session and `/usage` covers the plan. Neither answers "where did this month go". This does, by reading `~/.claude/projects/**/*.jsonl` directly.

```
node tools/token-usage.js              # every project
node tools/token-usage.js <dir>        # one project
node tools/token-usage.js --sessions   # break down each session
node tools/token-usage.js --selftest   # built-in check
```

No dependencies. Reads only, writes nothing.

Two things to know when reading the output. **Cache reads bill at a fraction of plain input**, so the sum is not a cost figure — output and cache write are what move the bill. And a long-lived session re-reads its whole history on every request, so cache reads dwarf everything else the longer a session runs; one session spanning weeks can show hundreds of millions of them.

Retries and sidechain echoes repeat the same `message.id`, so each id is counted once. Skip that and the totals inflate.

## Plugins

| Plugin | Source | Cuts |
|---|---|---|
| [ponytail](https://github.com/DietrichGebert/ponytail) | `DietrichGebert/ponytail` | Code volume — forces the simplest solution that works |
| [caveman](https://github.com/JuliusBrussee/caveman) | `JuliusBrussee/caveman` | Output prose — drops articles and filler, ~65% fewer output tokens |
| [claude-context-optimizer](https://github.com/egorfedorov/claude-context-optimizer) | `egorfedorov/claude-context-optimizer` | Nothing directly — measures usage so you know where tokens go |
| [superpowers](https://github.com/anthropics/claude-plugins-official) | official marketplace | Nothing — process skills (brainstorming, TDD, systematic debugging) |

The first two do not overlap: ponytail shortens what gets written, caveman shortens what gets said.

## Notes

- The badges render without spaces between them. The caveman and ponytail statusline scripts write straight to the console rather than returning strings, so the wrapper cannot join them. The colors keep them distinguishable.
- `SUPERPOWERS` is a static badge. That plugin ships no statusline script and has no mode state to report.
- Plugin cache paths are globbed with `*` in place of the version, so plugin updates do not break the statusline.
- The usage row (`ctx | 5h | wk`) needs `[Console]::InputEncoding` set to UTF-8 before the first read of stdin. Without it, PS 5.1 decodes Claude Code's JSON in the system ANSI codepage; on a non-English Windows install a Korean (or other non-ASCII) `cwd` can mangle into a stray backslash that breaks `ConvertFrom-Json`, and the whole row silently disappears with no error. If it goes missing again, check `%TEMP%\claude-statusline-debug.log` — the catch block dumps the raw payload and exception there.
