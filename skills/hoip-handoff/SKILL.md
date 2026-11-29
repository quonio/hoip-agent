---
name: hoip-handoff
description: At the end of a task, hand the finished files you made for the user (requested images, PDFs, slides, documents, tables, builds) to Hoip, the file panel on their Mac, so they can drag them where they go next. Not for work in progress, code changed inside the repository, or anything that may hold secrets. Without Hoip it only prints the paths. Use once, right before reporting the finished files. Also when the user says "hand it to Hoip", "put it in the panel" or "put it on the shelf".
allowed-tools: Bash(${CLAUDE_SKILL_DIR}/handoff.sh *)
---

# hoip-handoff - hand finished files to the Hoip panel

Hand the files the user is about to take somewhere else (attach, upload, send, open in another app) to the Hoip panel on their Mac. They drag them off the edge of the screen from there.

## When

- At the end of the work, **once**, right before you report the finished files. Not for each intermediate file
- When the user says "hand it to Hoip", "put it in the panel", "put it on the shelf"
- Not at all in a conversation where the user said not to

## What

Only **files the user will take elsewhere**. When unsure, don't: a cluttered panel gets in the way.

| Hand over | Don't |
|---|---|
| Images, PDFs, slides, tables (csv, xlsx) the user asked for | Code changed inside the repository (it is in Git, not carried anywhere) |
| Exported documents (docx, exported md, ...) | Work in progress: screenshots taken to check something, logs, temporary scripts, test output |
| Builds to distribute (.dmg, .zip, .app) | Anything that may hold secrets (`.env`, keys, names containing `credentials`) |
| Results of a conversion, compression or crop the user asked for | Whole folders (except .app), anything inside `.git` or `node_modules` |

## How

```bash
${CLAUDE_SKILL_DIR}/handoff.sh <file>...
```

- Hands the files over with `open -g -b io.quon.hoip`: Hoip does not come to the front or take the user's typing
- The script also leaves out missing files, names that may hold secrets, and folders. Up to 10 files at a time (the rest are only listed)
- Without Hoip installed it only prints the paths. It always exits 0
- Inside a sandbox (Claude Code's sandbox, Codex's workspace-write) `open` is stopped and nothing can be handed over. The script then says a sandbox stopped it and only prints the paths
- With `HOIP_HANDOFF=0` set it hands nothing over and only prints the paths

## Report

Add the script's output (how many files were handed over, what was left out and why) to your report in a line or two, in the user's language. List the files' paths as usual too (for setups without Hoip, and to find them later). Don't suggest installing Hoip.

When the script prints "Also opens in the Files app on iPhone (iCloud Drive › Hoip)", add that line to your report too, in the user's language. It is printed only when Hoip's "Also on iPhone" is on and the files are copied to iCloud Drive. When it is not printed, say nothing about iPhone.

When the script mentions a sandbox:

- In Codex, you may ask once for leave to run the same command outside the sandbox (the user approves it). If it then hands the files over, add that output to your report
- In Claude Code, do not run it again outside the sandbox (Claude Code does not rerun an `open` its sandbox stopped)
- When it was not run outside the sandbox, or leave was not given, say in your report, in the user's language, that the files could not be handed to Hoip and that running outside the sandbox would hand them over
