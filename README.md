# claude-setup

My Claude Code plugin setup, kept in one place so a new machine can be brought up with a single command.

Everything here is aimed at one thing: using fewer tokens per session without losing capability.

## Install

```powershell
git clone https://github.com/havanafrog/claude-setup.git
cd claude-setup
powershell -ExecutionPolicy Bypass -File install.ps1
```

The script adds the three plugin marketplaces, installs the plugins, copies `statusline.ps1` and everything under `skills/` into `~/.claude/`, and writes `settings.json` with your own user path substituted in. An existing `settings.json` is backed up to `settings.json.bak` first, and a skill you already have is left untouched — delete its folder under `~/.claude/skills/` if you want the copy from here.

Restart Claude Code afterwards.

## What's here

| File | Purpose |
|---|---|
| `install.ps1` | Marketplace registration, plugin install, config placement |
| `settings.json` | Model, enabled plugins, statusline. `__USERPROFILE__` is replaced at install time |
| `statusline.ps1` | Combined status badge — Claude Code allows only one `statusLine` command, so this fans stdin out to each plugin's own script |
| `skills/` | Skills written here rather than pulled from a marketplace. Copied into `~/.claude/skills/` at install time |
| `docs/skills.md` | What each plugin and skill actually does, and when to reach for it |

## Skills in this repo

Not token-saving — these two are here because the point of the repo is bringing a machine up in one command, and they are otherwise unpublished.

| Skill | Does | Needs filling in |
|---|---|---|
| `notion-local` | Connects a personal Notion workspace as a local stdio MCP server, with a token that never lands in a config file | Nothing — your own token goes in an env var |
| `worklog` | `/worklog` writes the current Claude Code session to a Notion database, one row per session, titled `YYYY-MM-DD · session name` | `<PYTHON>`, `<WORKLOG_DIR>`, `<YOUR_DATA_SOURCE_ID>`, `<YOUR_PARENT_PAGE_ID>`, `<YOUR_NOTION_ACCOUNT>` in `skills/worklog/SKILL.md` |

`worklog` is the only one with placeholders: it points at one specific Notion database, and that ID is yours, not mine. `docs/skills.md` says where each value comes from.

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
