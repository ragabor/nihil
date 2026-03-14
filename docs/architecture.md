# nihil — Architecture

## Why an .app bundle?

`UNUserNotificationCenter` requires a proper macOS application bundle
(`CFBundleIdentifier`, `Info.plist`, `LSUIElement`). A plain executable or Foundation
tool cannot post notifications via this API — the OS silently ignores them.

nihil is therefore packaged as `nihil.app` even though it has no UI. The `LSUIElement`
key in `Info.plist` suppresses the Dock icon and menu bar, making it behave like a CLI tool
while satisfying the OS requirement.

---

## Library / executable split

**Why it exists**: SPM does not allow `@testable import` on executable targets.
If all logic lived in `Sources/nihil/`, none of it could be unit-tested.

**Solution**: Split into two targets.

```
Sources/
  nihil/          → .executableTarget  (only main.swift)
  NihilCore/      → .target / library  (all real logic)
```

`Sources/nihil/main.swift` imports `NihilCore` and delegates everything to it.
All types in `NihilCore` that cross module boundaries are `public`.

This is a deliberate deviation from the flat `Sources/` layout in `SPEC.md`.

---

## Operating modes

nihil runs in one of two modes, detected at startup in `main.swift`:

```
CLI mode:      one or more arguments present
               → parseMode() returns a NihilMode (.post / .remove / .list)
               → AppDelegate.handleCLIOptions(mode:) → exit

Callback mode: no arguments (CommandLine.arguments.count == 1)
               → OS re-launched nihil because the user clicked a notification
               → NotificationDelegate.userNotificationCenter(_:didReceive:...) fires
               → CallbackExecutor.execute(userInfo:) dispatches stored action
               → exit
```

Detection logic (in `main.swift`):

```swift
// parseMode() returns nil when called with no arguments.
let mode: NihilMode? = parseMode()   // nil = callback re-launch
```

`parseMode()` (in `NihilCore/CLI.swift`) inspects the first argument:
- `"remove"` → parses `RemoveOptions` from the remaining args, returns `.remove(groupID)`
- `"list"` → parses `ListOptions`, returns `.list(groupID)`
- `"post"` or anything else → parses `PostOptions`, returns `.post(opts)` (post is the default)

---

## Notification lifecycle

```
1. User runs:  nihil --message "Hello" --group ci --execute "open ."

2. main.swift calls parseMode(), which returns .post(PostOptions).

3. AppDelegate.applicationDidFinishLaunching:
   a. Sets NotificationDelegate as UNUserNotificationCenter.delegate (critical: must be early)
   b. Spawns Task { await handleCLIOptions(mode:) }

4. handleCLIOptions switches on NihilMode.post(opts):
   a. Calls NotificationPoster.post(message:options:) with PostOptions
   b. NotificationPoster:
      i.  Requests authorization (cached after first run)
      ii. Builds UNMutableNotificationContent:
           - .title, .body, .subtitle, .sound from PostOptions
           - .userInfo with callback keys (nihil.execute, nihil.open, nihil.group)
           - .interruptionLevel = .timeSensitive if --ignore-dnd
      iii. Registers UNNotificationCategory with action buttons (if --action)
      iv.  Posts UNNotificationRequest(identifier: groupID ?? UUID)
           (same identifier auto-replaces any previous notification in the group)
   c. Exits immediately after the request is accepted.

5. OS delivers the notification to Notification Center.

6. User clicks the notification body (or a button).
   OS re-launches nihil.app with no arguments.

7. main.swift detects callback mode (parseMode() returns nil — no arguments).

8. AppDelegate installs NotificationDelegate as delegate, then waits.

9. UNUserNotificationCenter calls:
   NotificationDelegate.userNotificationCenter(_:didReceive:withCompletionHandler:)

10. NotificationDelegate extracts userInfo and actionIdentifier, calls
    CallbackExecutor.execute(userInfo:actionIdentifier:).

11. CallbackExecutor routes by actionIdentifier:
    - Dismiss (UNNotificationDismissActionIdentifier): return, no dispatch.
    - Body click (nil / UNNotificationDefaultActionIdentifier):
        nihil.execute  → Process("/bin/sh", "-c", command)
        nihil.open     → NSWorkspace.shared.open(url)
        nihil.activate → NSWorkspace.shared.open(appURL)
    - Button click (custom identifier):
        reads nihil.action.<id> and nihil.action.<id>.type, dispatches accordingly.

12. NSApp.terminate(nil).
```

---

## Dependency injection

All external system calls are hidden behind protocols so unit tests can inject mocks:

| Protocol | Production impl | What it wraps |
|---|---|---|
| `NotificationCenterInterface` | `SystemNotificationCenter` | `UNUserNotificationCenter.current()` |
| `WorkspaceInterface` | `SystemWorkspace` | `NSWorkspace.shared` |
| `CommandRunnerInterface` | `SystemCommandRunner` | `Process` / `/bin/sh` |

---

## userInfo key schema

Callback data is stored in `UNNotificationContent.userInfo` so it survives
app termination and is readable when nihil is re-launched on click.

All keys are namespaced under `nihil.` to avoid collisions:

| Key | Type | Purpose |
|---|---|---|
| `nihil.execute` | `String` | Shell command to run on body click |
| `nihil.open` | `String` | URL string to open on body click |
| `nihil.activate` | `String` | Bundle ID to activate on body click |
| `nihil.group` | `String` | Group ID (for `--list` / `--remove` lookup) |
| `nihil.action.<label>` | `String` | Action payload (URL / command / bundle ID) for button click |
| `nihil.action.<label>.type` | `String` | Action type (`open`/`execute`/`activate`) for button-click routing |

Constants are in `CallbackExecutor.UserInfoKey`.

---

## Action buttons

Action buttons use `UNNotificationAction` + `UNNotificationCategory`. The category
identifier is derived from the notification's group ID (or a UUID for ungrouped
notifications) to guarantee it's unique per notification type.

Registration must happen **before** `UNUserNotificationCenter.add(_:)` is called.

When an action button is clicked, `response.actionIdentifier` identifies which button
was pressed. `NotificationDelegate` passes this to `CallbackExecutor.execute(userInfo:actionIdentifier:)`.

`CallbackExecutor` routes by `actionIdentifier`:

- **Dismiss** (`UNNotificationDismissActionIdentifier`): no dispatch, return immediately.
- **Body click** (`nil` or `UNNotificationDefaultActionIdentifier`): dispatch top-level
  `nihil.execute` / `nihil.open` / `nihil.activate` keys.
- **Button click** (any other identifier): read `nihil.action.<id>` (payload) and
  `nihil.action.<id>.type` (type string), then dispatch the appropriate action.
  If either key is missing, silent no-op.

Implementation: task #005 (action parsing) + task #008 (routing).

---

## Speech synthesis

nihil can speak notification text aloud via `AVSpeechSynthesizer` when `--say` is passed.

**Protocol seam**: `SpeechSynthesizerInterface` and `VoiceListerInterface` abstract the
AVFoundation dependency. `SystemSpeechSynthesizer` and `SystemVoiceLister` are the production
implementations; `MockSpeechSynthesizer` and `MockVoiceLister` are used in unit tests. This
follows the same pattern as `NotificationCenterInterface` / `WorkspaceInterface`.

**Concurrency model**: When `--say` is active, `handleMode(.post)` runs `poster.post()` and
`speechSynthesizer.speak()` concurrently via `async let`. The process exits only after both
complete. Speech errors are caught independently and logged to stderr — they never change the
exit code (notification success takes priority).

**Timeout**: `SystemSpeechSynthesizer.speak()` races the actual speech against a 15-second
`Task.sleep`. If speech hasn't finished by then, it's cancelled and a warning is logged. This
prevents hanging in no-audio environments (e.g. CI servers).

**Voice lookup**: `--voice <name>` matches case-insensitively against
`AVSpeechSynthesisVoice.speechVoices()`. If the requested voice isn't installed, a warning is
logged to stderr and the system default voice is used.

**`voices` subcommand**: `nihil voices` lists installed voices as a tab-separated table
(Name, Language, Quality, Identifier) by calling `voiceLister.availableVoices()`.

---

## Concurrency notes

- `AppDelegate` is `@MainActor`. All `handleCLIOptions` work runs in a `Task {}` on the main actor.
- `NotificationDelegate` methods are `nonisolated` — called by the OS on an arbitrary queue.
  They use `DispatchQueue.main.async` to call `NSApp.terminate()`.
- `NotificationPoster` is not actor-isolated; its async methods use Swift structured concurrency.
- The 10-second timeout in callback mode (`AppDelegate.applicationDidFinishLaunching`) guards
  against nihil hanging if the delegate callback never fires (e.g. permission revoked mid-run).
