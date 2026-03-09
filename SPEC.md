# nihil — Specification

A modern macOS notification CLI, built in Swift using `UNUserNotificationCenter`.
Intended as a clean, open-source replacement for `terminal-notifier`.

---

## Goals

- Send macOS notifications from the command line or shell scripts
- Support click callbacks (open URL, run command, activate app)
- Support notification grouping and removal
- Support action buttons on notifications (new — terminal-notifier didn't have this)
- Distribute as a `.app` bundle with the inner binary symlinked into PATH
- Be well-tested and open source

## Non-Goals

- Sender spoofing (`--sender`) — impossible with `UNUserNotificationCenter`
- Custom app icon override (`--appIcon`) — private API, not available
- Image attachments (`--contentImage`) — not in scope for v1
- Config file / `~/.nihilrc` defaults — not in scope for v1
- macOS < 13 (Ventura) support

---

## CLI Interface

Uses `swift-argument-parser` with GNU-style `--double-dash` flags.
**Not** API-compatible with terminal-notifier by design.

### Posting a notification

```sh
nihil [--message <msg>] [--title <str>] [--subtitle <str>] [--sound <name>]
      [--group <id>]
      [--open <url>] [--execute <cmd>] [--activate <bundle-id>]
      [--action <spec>...]
      [--ignore-dnd]
```

If `--message` is omitted, the message is read from stdin:

```sh
echo "Tests passed" | nihil --title "CI"
git log -1 --pretty=%s | nihil --title "Last commit"
```

### Managing notifications

```sh
nihil remove <group-id>       # Remove delivered notifications with this group ID
nihil remove ALL              # Remove all delivered notifications
nihil list <group-id>         # List delivered notifications (tab-separated)
nihil list ALL
```

`remove` and `list` are subcommands — structurally separate from the posting flags.
Combining them with `--message` or any other posting flag is a parse error.

### Action buttons

Each `--action` flag defines one button on the notification. Format:

```
--action "label=<text>,type=<open|execute|activate>,value=<...>"
```

Examples:

```sh
nihil --message "Deploy ready" --title "CI" \
      --action "label=Deploy,type=execute,value=make deploy-prod" \
      --action "label=View Logs,type=open,value=https://logs.example.com"

nihil --message "PR merged" --title "GitHub" \
      --action "label=Open PR,type=open,value=https://github.com/..." \
      --action "label=Open Terminal,type=activate,value=com.apple.Terminal"
```

Constraints:
- Maximum **3 action buttons** per notification (macOS limit is 4 including the default dismiss)
- If the user clicks the notification body itself (not a button), the `--open`/`--execute`/`--activate` flags apply as the default action
- If the user clicks a button, that button's action fires instead

### Focus / Do Not Disturb

```sh
nihil --message "URGENT" --ignore-dnd
```

Uses `UNNotificationContent.interruptionLevel = .timeSensitive` (macOS 12+).
Requires the user to grant "Time Sensitive Notifications" in System Settings → Notifications → nihil.

### Subcommands reference

| Subcommand | Usage | Description |
|---|---|---|
| `post` (default) | `nihil [post] [flags...]` | Post a notification. `post` may be omitted. |
| `remove` | `nihil remove <group-id\|ALL>` | Remove delivered notifications by group ID, or all. |
| `list` | `nihil list <group-id\|ALL>` | List delivered notifications. Outputs tab-separated rows. |

### Posting flags (apply to `post` subcommand only)

| Flag | Type | Default | Description |
|---|---|---|---|
| `--message` | string | (stdin) | Notification body text |
| `--title` | string | `"Terminal"` | Notification title |
| `--subtitle` | string | — | Notification subtitle |
| `--sound` | string | — | Sound name, or `default` for system default |
| `--group` | string | — | Group/deduplication ID. Same ID replaces previous notification. |
| `--open` | string | — | URL to open when notification body is clicked |
| `--execute` | string | — | Shell command to run when notification body is clicked |
| `--activate` | string | — | Bundle ID of app to bring forward when notification body is clicked |
| `--action` | string (repeating) | — | Action button definition. Up to 3. |
| `--ignore-dnd` | flag | false | Request Time Sensitive interruption level |

---

## Architecture

### Project layout

```
nihil/
├── Package.swift               # SPM manifest
├── Makefile                    # Builds .app bundle from SPM binary
├── Info.plist                  # Bundle config (LSUIElement, bundle ID, version)
├── SPEC.md
├── Sources/
│   ├── main.swift              # Entry point: parse mode, detect callback, run NSApplication
│   ├── AppDelegate.swift       # NSApplicationDelegate + async notification flow
│   ├── NotificationDelegate.swift  # UNUserNotificationCenterDelegate (click handling)
│   ├── CLI.swift               # PostOptions, RemoveOptions, ListOptions, NihilMode, parseMode()
│   ├── Action.swift            # Action button parsing + UNNotificationAction/Category setup
│   └── Callback.swift          # Executes post-click actions (open/execute/activate)
└── Tests/
    ├── UnitTests/
    │   ├── CLIParsingTests.swift
    │   ├── ActionParsingTests.swift
    │   └── CallbackTests.swift
    └── IntegrationTests/
        └── NotificationIntegrationTests.swift   # Fires real notifications; run manually
```

### Key design decisions

**App bundle is mandatory.**
`UNUserNotificationCenter` requires a proper `.app` bundle with a valid `CFBundleIdentifier`.
SPM builds the binary; the Makefile assembles the bundle structure around it.
Distribution: ship `nihil.app`, provide a `make install` target that symlinks
`nihil.app/Contents/MacOS/nihil` into `/usr/local/bin/nihil`.

**Re-launch for click callbacks.**
When a notification is clicked and `nihil` is not running, macOS re-launches the binary.
`AppDelegate` detects this (no posting flags present on `CommandLine.arguments`) and waits
for `UNUserNotificationCenterDelegate.didReceive` to fire, executes the stored action, then exits.
Callback state (the command/URL/bundle-id to invoke) is stored in `UNNotificationContent.userInfo`
so it survives app termination.

**Async/await throughout.**
Targets macOS 13+, so `UNUserNotificationCenter`'s full async API is available.
`AppDelegate.applicationDidFinishLaunching` spawns a `Task {}` immediately; all notification
work happens inside Swift concurrency.

**Native grouping.**
Using the `--group` value as the `UNNotificationRequest.identifier` means the OS automatically
replaces earlier notifications with the same ID. No manual scan of `deliveredNotifications` needed.

**Action buttons via categories.**
`UNNotificationAction` buttons are attached via a dynamically-registered `UNNotificationCategory`.
The category identifier is derived from the group ID (or a UUID for ungrouped notifications).
The category is registered before the notification is posted.

**No private API.**
All features use documented, public frameworks only.

---

## Authorization

On first run, the OS shows a permission dialog. `nihil` will:
1. Call `requestAuthorization(options: [.alert, .sound, .badge])`
2. If denied: print a clear error message pointing to System Settings and exit 1
3. On subsequent runs: authorization is cached, no dialog

---

## Testing strategy

### Unit tests (automated, run via `swift test`)

Test purely in-process Swift logic with no macOS app bundle required:

- **`CLIParsingTests`**: Valid and invalid argument combinations, mutual exclusion rules,
  stdin detection, missing-message fallback behavior
- **`ActionParsingTests`**: `--action "label=...,type=...,value=..."` parsing, error cases
  (missing fields, invalid type, >3 buttons), `UNNotificationAction` construction
- **`CallbackTests`**: Given a `userInfo` dict, verify correct shell command is spawned,
  correct URL is opened (via a mockable `NSWorkspace` wrapper), correct app is activated.
  Use protocol-based dependency injection so the real NSWorkspace/Process are swappable.

### Integration tests (manual, in `Tests/IntegrationTests/`)

A separate Swift executable target that:
- Requires a real permission grant (run once to approve)
- Posts actual notifications and verifies they appear
- Tests grouping/replacement: post two with same `--group`, verify only one is delivered
- Tests `--remove` and `--list` output
- Tests `--action` buttons appear on the notification

Integration tests are **not run in CI by default**. Run them locally with `make test-integration`.
Document required preconditions (notification permission granted, running on macOS 13+).

---

## Build & Distribution

```sh
make build       # swift build -c release, assemble nihil.app
make install     # symlink nihil.app/Contents/MacOS/nihil → /usr/local/bin/nihil
make clean       # remove .build and nihil.app
make test        # swift test (unit tests only)
make test-integration  # run integration test binary (manual, requires permission)
```

### Release artifact

A zipped `nihil.app` attached to GitHub Releases.
A future Homebrew cask can install it by extracting the `.app` to `/Applications`
and adding the binary symlink.

---

## Bundle identity

| Key | Value |
|---|---|
| `CFBundleIdentifier` | `com.nihil.nihil` |
| `CFBundleName` | `nihil` |
| `LSUIElement` | `YES` (no Dock icon, no menu bar) |
| `NSUserNotificationAlertStyle` | `alert` (persistent, not banner) |
| Min deployment | macOS 13.0 |

---

## Open questions / deferred decisions

- **Homebrew formula vs. cask**: Binary with `.app` wrapper is more naturally a cask than
  a formula. Decide when ready to publish.
- **Code signing**: Unsigned `.app` works locally. Distribution via Homebrew or direct download
  will require at minimum ad-hoc signing, ideally Apple Developer ID signing + notarization.
- **`--list` output format**: Tab-separated for now. JSON output is a potential v2 addition.
- **Timeout behavior**: Should `nihil` exit if the notification isn't delivered within N seconds?
  Currently it exits immediately after `add(request:)` succeeds (delivery is async/best-effort).
- **Action button UX for re-launch**: When relaunched for a button click, `nihil` should exit
  cleanly after handling. Verify this doesn't produce a visible app bounce in the Dock
  (should be suppressed by `LSUIElement`).
