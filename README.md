# hoip-agent

Plugins that connect coding agents to [Hoip](https://github.com/quonio/hoip-agent/releases), a file panel for macOS.

## Get Hoip

Hoip is in beta and free to use. Download the newest `Hoip-<version>.dmg` from [Releases](https://github.com/quonio/hoip-agent/releases), open it and drag Hoip to Applications.

- macOS 13 or later, Apple silicon and Intel
- Signed with Developer ID and notarized by Apple

The plugins below work without Hoip too: they then only print the files' paths.

## hoip-handoff

A Claude Code plugin: a skill, and hooks that let Hoip send a conversation requests (see [Requests from Hoip](#requests-from-hoip)). When Claude finishes making files for you (images, PDFs, documents, tables, builds), it hands them to the Hoip panel at the edge of your screen, so you can drag them straight into an email, an upload form or another app. Without Hoip, it only prints the files' paths.

### Install

In Claude Code:

```
/plugin marketplace add quonio/hoip-agent
/plugin install hoip-handoff@hoip-agent
```

Or from your shell:

```
claude plugin marketplace add quonio/hoip-agent
claude plugin install hoip-handoff@hoip-agent
```

Claude uses the skill on its own at the end of a task. You can also call it as `/hoip-handoff:hoip-handoff`.

The first time Claude uses it, Claude Code asks whether to allow the skill. Choose to always allow it, or add `Skill(hoip-handoff:hoip-handoff)` to `permissions.allow` in your settings. In non-interactive runs (`claude -p`) the skill is refused unless it is allowed beforehand, for example with `--allowedTools "Skill(hoip-handoff:hoip-handoff)"`. The skill then runs its own script without asking for Bash permission.

### What it hands over

Only finished files you are going to take somewhere else. Work in progress (logs, screenshots taken to check something), code changed inside your repository, and anything that may hold secrets stay where they are.

### What the script does

`skills/hoip-handoff/handoff.sh` runs `open -g -b io.quon.hoip <files>`: macOS passes the files' locations to Hoip, which adds them to its panel without coming to the front.

- It does not move, copy, change or delete your files
- It does not use the network
- It leaves out missing files, folders (except `.app`), and names that may hold secrets (`.env`, keys, `credentials`, ...), and hands over at most 10 files at a time
- Without Hoip it prints the paths and does nothing else. It always exits 0
- Set `HOIP_HANDOFF=0` to turn it off: it then only prints the paths
- With Hoip's "Also on iPhone" on, it also says how many of the files can be opened on iPhone (it only reads that setting)

### Requests from Hoip

From version 1.1.0 the plugin also lets you send a request written in Hoip ("Ask an Agent" on a file in the panel) straight to a Claude Code conversation, even without a terminal like herdr that can type into it.

- When a conversation starts (and again after `/clear` or compacting), a `SessionStart` hook names it to Hoip: its session id, working folder and process, written to `~/Library/Application Support/Hoip/Agents/sessions/` (readable by you only). A `SessionEnd` hook removes it
- A `UserPromptSubmit` hook notes when you last wrote in the conversation (the time only, never what you wrote), in `Agents/prompted/`, so Hoip can list the conversation you last wrote in first
- The hook also asks Claude to keep `bin/hoip-agent wait` running in the background (from your first message on). It checks once a second for a request file and does nothing else; Claude is only woken when a request comes
- Hoip lists these conversations in its "Send to" field and leaves a request as a file for the one you choose. The wait prints it and Claude does it as your own request, then starts the wait again
- Nothing leaves your Mac and nothing else runs. Any program running as you could also leave a request there, as with any file in your home folder
- Inside herdr, the conversation is offered once, as herdr's

#### In Codex

From version 1.2.0 the same plugin also works in the Codex CLI, which reads Claude Code plugins as they are:

```
codex plugin marketplace add quonio/hoip-agent
codex plugin add hoip-handoff@hoip-agent
```

The next time Codex starts, it asks you to review the plugin's hooks; trust them. Codex checks the whole plugin folder, so after each update it asks again.

- Codex runs hooks in its shared app-server rather than in the window you see, so a Codex conversation is named with `kind: "codex"` and no wait is asked for. Hoip offers it while a Codex window is open in that conversation's folder (the newest conversation started after that window), and hands a request to it with `codex queue --thread <id> --message <text>`. Codex keeps the request and starts it on screen when the conversation is free
- If two Codex windows are open in the same folder and one is closed, Hoip cannot tell which one closed
- Installing the plugin in Codex also installs the hoip-handoff skill there. If you wrote the skill out to `~/.codex/skills` from Hoip's Integrations tab, remove that copy so Codex does not list it twice

To turn it off, set `HOIP_AGENT_INBOX=0` in Claude Code's environment (for example in `env` of your settings). Conversations are then not named or asked to wait.

`bin/hoip-agent list` shows the conversations named to Hoip, and `bin/hoip-agent prompt <id> <text>` leaves a request for one (for a Codex conversation it runs `codex queue`). The tests are in `tests/hoip-agent-test.sh`.

### Files on the panel

From version 1.3.0 the plugin also has the skill `hoip-shelf`: when you mean a file on the panel without giving its path ("look at the screenshot I just took"), the agent looks it up there.

- `skills/hoip-shelf/shelf.sh` runs `bin/hoip-agent shelf`, which only reads Hoip's saved panel, `~/Library/Application Support/Hoip/shelf.json`. It never changes the panel or your files, and Hoip need not be running
- `shelf list [--json]` prints the files, top of the panel first: kind, when and how each was added, whether it is locked and still there, and its path. `shelf latest [--image]` prints the path of the top file (or the top image)
- Names that may hold secrets are left out, as in hoip-handoff
- It works inside Claude Code's sandbox and Codex's `workspace-write`, where handing files over with `open` does not
- The skill tells the agent to use it only when you point at something on the panel: the panel also holds the paths of what you copied

The tests are in `tests/shelf-test.sh`.

### Updates

Third-party marketplaces do not update automatically by default. To get a new version:

```
/plugin marketplace update hoip-agent
```

or turn on auto-update for `hoip-agent` in `/plugin` → Marketplaces.

## License

MIT. See [LICENSE](LICENSE).

