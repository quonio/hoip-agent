# hoip-agent

Plugins that connect coding agents to [Hoip](https://github.com/quonio), a file panel for macOS.

## hoip-handoff

A Claude Code skill. When Claude finishes making files for you (images, PDFs, documents, tables, builds), it hands them to the Hoip panel at the edge of your screen, so you can drag them straight into an email, an upload form or another app. Without Hoip, it only prints the files' paths.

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

### Updates

Third-party marketplaces do not update automatically by default. To get a new version:

```
/plugin marketplace update hoip-agent
```

or turn on auto-update for `hoip-agent` in `/plugin` → Marketplaces.

## License

MIT. See [LICENSE](LICENSE).

