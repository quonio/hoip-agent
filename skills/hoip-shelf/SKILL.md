---
name: hoip-shelf
description: Find the files the user means on Hoip, the file panel at the edge of their Mac screen. Use when the user points at something on the panel instead of giving a path ("the screenshot I just took", "the image on the panel", "the latest one in Hoip", "the note on the shelf"). Gives the files' paths; read the files yourself. Read only; it never changes the panel.
allowed-tools: Bash(${CLAUDE_SKILL_DIR}/shelf.sh *)
---

# hoip-shelf - find what the user means on the Hoip panel

The user keeps files they are working with on the Hoip panel (screenshots, copied files, notes, files agents handed over). When they refer to one of them without a path, look it up here.

## When

- Only when the user points at something on the panel, or at a screenshot or file they just took or copied, without giving a path
- Not to look around on your own: the panel also holds paths of whatever the user copied

## How

```bash
${CLAUDE_SKILL_DIR}/shelf.sh latest --image   # the top image on the panel (e.g. "the screenshot I just took")
${CLAUDE_SKILL_DIR}/shelf.sh latest           # the top file on the panel
${CLAUDE_SKILL_DIR}/shelf.sh list             # all, top of the panel first
${CLAUDE_SKILL_DIR}/shelf.sh list --json      # the same as JSON
```

- `list` prints one file per line, tab-separated: kind (`image`, `note`, `folder`, `file`), when it was added, how (`manual`, `watched` = picked up from a copy or a watched folder, `opened` = handed over), `locked` or `-`, `here` or `missing`, path
- The order is the panel's: the top of the panel first. `latest` is the top one that is still there
- A note is a Markdown file; read it as text
- It only reads Hoip's saved panel (`~/Library/Application Support/Hoip/shelf.json`). Hoip need not be running, and it works inside Claude Code's sandbox and Codex's workspace-write
- Names that may hold secrets are left out (it says how many)

Then read the file you need with your usual tools. When several files could be the one meant, list the candidates' names and ask which.

When it fails ("no Hoip panel here", "the panel is empty", "no image on the panel", "a newer Hoip"), tell the user in their language and ask for the path.
