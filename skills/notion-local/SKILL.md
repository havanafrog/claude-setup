---
name: notion-local
description: Connect a personal Notion workspace to Claude Code as a local stdio MCP server (@notionhq/notion-mcp-server) with an internal integration token, then read and write pages, databases, and comments through it. Use for setup, re-connect, token rotation, "Notion 연동", "노션 MCP", "노션 붙여줘", "connect my Notion", "notion mcp", and for any Notion work once connected (search, read page, create page, update page, query database). Do NOT use for the hosted OAuth server at mcp.notion.com — this is the local, token-based path.
---

# Notion — local MCP

Runs Notion's own MCP server as a local stdio process. Auth is a personal
**internal integration token**, not OAuth. Nothing leaves the machine except
calls to `api.notion.com`.

## Setup (one time)

### 1. Create the integration

Send the user to <https://www.notion.so/profile/integrations> → **New integration**.

- Type: **Internal**
- Associated workspace: their personal workspace
- Capabilities: Read content, Update content, Insert content. Add Read/Insert
  comments only if they want comment tools. **Leave "Read user information"
  off** unless needed — it is the only capability that touches other people.
- Copy the **Internal Integration Secret** — starts with `ntn_`.

The secret is shown behind a *Show* toggle and can be re-copied later; it is not
one-time. Only the workspace owner/admin can create integrations.

### 2. Share pages with the integration — do not skip

**A fresh integration sees nothing.** Access is granted page by page:

> open the page → `•••` (top right) → **Connections** / **연결** →
> **Connect to** → pick the integration

Sub-pages inherit from the parent, so connecting one top-level page is usually
enough. If search returns empty later, this step is the cause ~90% of the time.

### 3. Store the token in an env var, not in the config

`claude mcp add --env NOTION_TOKEN=ntn_...` writes the raw secret into
`~/.claude.json` in plaintext. Avoid that — `${VAR}` in an `--env` value is
stored **literally** and expanded when the server launches, so the secret stays
out of every config file:

```powershell
setx NOTION_TOKEN "ntn_xxxxxxxxxxxx"     # PowerShell — then open a NEW terminal
```

```bash
export NOTION_TOKEN=ntn_xxxxxxxxxxxx     # bash/zsh — put in ~/.bashrc to persist
```

`setx` only affects shells started afterwards. The current one keeps the old
value; a running Claude Code must be restarted.

### 4. Register the server

```powershell
claude mcp add --env 'NOTION_TOKEN=${NOTION_TOKEN}' --scope user notion -- npx -y @notionhq/notion-mcp-server
```

- **Single quotes are required.** In PowerShell double quotes, `${NOTION_TOKEN}`
  expands at add time and bakes the secret into `~/.claude.json`.
- `--scope user` makes it available in every project. Use `--scope local` to
  limit it to the current one, `--scope project` to commit it to `.mcp.json`
  (safe here — only the `${NOTION_TOKEN}` placeholder is written).
- `--` separates Claude's flags from the server command. Never put the server
  name directly after `--env`; the CLI reads it as another `KEY=value` pair.

### 5. Verify

```powershell
claude mcp list          # expect:  notion: npx -y @notionhq/notion-mcp-server - ✔ Connected
```

`✔ Connected` only proves the process starts — it does not validate the token.
Confirm the token and the sharing separately, inside a session:

- `API-get-self` → returns the bot user. Fails ⇒ bad or missing token.
- `API-post-search` with an empty query → returns the shared pages. Empty ⇒
  step 2 was skipped.

## Tools

All 24 are prefixed `mcp__notion__` in permission rules and `allowed-tools`.

| Area | Tools |
| --- | --- |
| Search / identity | `API-post-search`, `API-get-self`, `API-get-user`, `API-get-users` |
| Page content (markdown) | `API-retrieve-page-markdown`, `API-update-page-markdown` |
| Pages | `API-post-page`, `API-retrieve-a-page`, `API-patch-page`, `API-retrieve-a-page-property`, `API-move-page` |
| Blocks | `API-get-block-children`, `API-patch-block-children`, `API-retrieve-a-block`, `API-update-a-block`, `API-delete-a-block` |
| Databases | `API-retrieve-a-database`, `API-retrieve-a-data-source`, `API-query-data-source`, `API-create-a-data-source`, `API-update-a-data-source`, `API-list-data-source-templates` |
| Comments | `API-retrieve-a-comment`, `API-create-a-comment` |

## Working rules

**Read and write page bodies as markdown.** `API-retrieve-page-markdown` and
`API-update-page-markdown` do in one call what the block tools need a recursive
walk to do. Drop to `API-get-block-children` / `API-patch-block-children` only
for surgical edits to one block, or for block types markdown cannot express.

**Databases are two-level in API `2025-09-03`.** A database contains data
sources; rows live on the data source. To query rows:
`API-retrieve-a-database` → read the data source id → `API-query-data-source`.
Passing a database id straight to the query tool fails. There is no
create-a-database tool — create the database in the Notion UI.

**IDs come from the URL.** `notion.so/Some-Title-1a2b3c4d...` → the trailing
32 hex chars are the page id. Hyphenated and bare forms are both accepted.

**Find before you write.** `API-post-search` matches titles only, not body
text, and only across shared pages. If a title lookup misses, ask for the URL
rather than creating a duplicate page.

**`API-delete-a-block` archives to Trash** — recoverable, but it is still the
user's workspace. Confirm before deleting or overwriting anything that exists.

**Every page created needs a parent** — `parent: {page_id}` or
`{data_source_id}`. The integration must be connected to that parent.

## Troubleshooting

| Symptom | Cause |
| --- | --- |
| `✘ Failed to connect` | No network for `npx`, or Node missing. Test with `npx -y @notionhq/notion-mcp-server --help`. |
| Connects, every call 401 | `NOTION_TOKEN` unset in the process that launched Claude Code. `setx` needs a fresh shell + restart. |
| Search returns nothing | Pages never connected to the integration (step 2). |
| `object_not_found` on a known page | Same cause — the page is outside the integration's grants. |
| `validation_error` on a database query | Passed a database id where a data source id was required. |

## Maintenance

```powershell
claude mcp get notion       # show scope + stored env (should read ${NOTION_TOKEN})
claude mcp remove notion
setx NOTION_TOKEN "ntn_new" # rotate: revoke in Notion, reissue, re-setx, restart
```

Revoking is done in the integration's settings page; removing the MCP server
does not revoke anything.

The 24 tool schemas load into context in every session. If Notion is not in use
for a stretch, turn the server off in `/mcp` rather than paying for the schemas.
