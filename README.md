<p align="center">
  <img src="assets/logo.svg" width="128" height="128" alt="nihil logo">
</p>

<h1 align="center">nihil</h1>

<p align="center">
  macOS notification CLI — built for the age of AI agents.
</p>

<p align="center">
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-black?style=flat-square">
  <img alt="Swift 5.9" src="https://img.shields.io/badge/Swift-5.9-black?style=flat-square">
  <img alt="GPLv3" src="https://img.shields.io/badge/license-GPLv3-black?style=flat-square">
</p>

---

## What is nihil?

A native macOS notification CLI built on `UNUserNotificationCenter`. No private frameworks,
no deprecated APIs, no unmaintained dependencies. Action buttons, click callbacks, and
stdin piping — designed from the ground up for scripting and AI agent workflows.

## Quick start

```sh
# Basic notification
nihil --message "Build complete" --title "CI"

# Action buttons with click callbacks
nihil --message "Deploy ready" \
      --action "label=Deploy,type=execute,value=make deploy" \
      --action "label=View Logs,type=open,value=https://logs.example.com"

# Speak the notification aloud
nihil --message "Deploy complete" --title "CI" --say --voice Samantha

# Pipe from stdin
echo "Tests passed" | nihil --title "CI"
```

## Claude Code hooks

nihil turns your AI agent into a respectful collaborator that tells you when it's done.

Claude Code [hooks](https://docs.anthropic.com/en/docs/claude-code/hooks) receive JSON on
stdin. Pipe through `jq` to extract the field you want.

### Notify when Claude sends a notification

Add to `.claude/settings.json`:

```json
{
  "hooks": {
    "Notification": [
      {
        "hooks": [{
          "type": "command",
          "command": "jq -r '.message' | nihil --title 'Claude Code' --sound default"
        }]
      }
    ]
  }
}
```

### Notify when a command finishes

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Bash",
        "hooks": [{
          "type": "command",
          "command": "jq -r '.tool_input.command[:80]' | nihil --title 'Command finished'"
        }]
      }
    ]
  }
}
```

## Generic agent hooks

Any agent that can run shell commands can use nihil. The pattern is always the same:

```sh
nihil --message "Task complete" --title "My Agent" --sound default
```

## CLI reference

<details>
<summary>Full flag and subcommand reference</summary>

### Subcommands

| Subcommand | Usage | Description |
|---|---|---|
| `post` (default) | `nihil [post] [flags...]` | Post a notification. `post` may be omitted. |
| `remove` | `nihil remove <group-id\|ALL>` | Remove delivered notifications by group ID, or all. |
| `list` | `nihil list <group-id\|ALL>` | List delivered notifications. Tab-separated output. |
| `voices` | `nihil voices` | List installed speech synthesis voices. Tab-separated output. |

### Posting flags

| Flag | Type | Default | Description |
|---|---|---|---|
| `--message` | string | stdin | Notification body text |
| `--title` | string | `"Terminal"` | Notification title |
| `--subtitle` | string | — | Notification subtitle |
| `--sound` | string | — | Sound name, or `default` for system default |
| `--group` | string | — | Group ID. Same ID replaces the previous notification. |
| `--open` | string | — | URL to open when the notification body is clicked |
| `--execute` | string | — | Shell command to run when the notification body is clicked |
| `--activate` | string | — | Bundle ID of app to bring forward on click |
| `--action` | string | — | Action button. Repeatable, up to 3. Format: `label=<text>,type=<open\|execute\|activate>,value=<...>` |
| `--ignore-dnd` | flag | false | Request Time Sensitive interruption level |
| `--say` | flag | false | Speak the notification text aloud via speech synthesis |
| `--say-text` | string | — | Override text to speak (requires `--say`). If omitted, speaks the message body. |
| `--voice` | string | — | Voice name for speech (e.g. `Samantha`). Requires `--say`. Use `nihil voices` to list options. |

### Exit codes

| Code | Meaning |
|---|---|
| `0` | Notification posted / command succeeded |
| `1` | Error (permission denied, invalid arguments, etc.) |

### Stdin behavior

If `--message` is omitted, nihil reads the message body from stdin:

```sh
echo "Hello" | nihil --title "Greeting"
git log -1 --pretty=%s | nihil --title "Last commit"
```

</details>

## Installation

**Requirements**: macOS 13+, Xcode (full install, not just Command Line Tools).

```sh
git clone https://github.com/ragabor/nihil.git
cd nihil
make build     # Compile + assemble nihil.app
make install   # Symlink binary to /usr/local/bin/nihil
```

On first run, macOS will ask for notification permission. Grant it in
**System Settings > Notifications > nihil**.

> Homebrew cask planned — see [#010](TODOs.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). nihil is built with AI assistance and we ask
contributors to be transparent about theirs.

## License

[GPLv3](LICENSE). Copyright 2026, nihil contributors.
