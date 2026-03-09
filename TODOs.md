# nihil — TODOs

## In Progress

- [ ] #001 Build project scaffolding ([plan](docs/plans/scaffolding.md))
  - [x] #001a Package.swift, Info.plist, .gitignore
  - [x] #001b Makefile with all targets
  - [x] #001c Lint/format configs (.swiftlint.yml, .swift-format)
  - [x] #001d CLAUDE.md, TODOs.md, docs/
  - [x] #001e NihilCore source stubs (NihilError, CLI, Action, Callback, NotificationPoster, AppDelegate, NotificationDelegate)
  - [x] #001f Unit and integration test stubs

- [x] #002 Implement CLI validation (mutual exclusion: `--remove`/`--list` vs `--message`) ([plan](docs/plans/cli-validation.md))
  - [x] #002a Create docs/plans/cli-validation.md
  - [x] #002b Add `NihilError.invalidOptions(String)` to `NihilError.swift`
  - [x] #002c Write failing tests in `CLIParsingTests.swift` (TDD-red)
  - [x] #002d Implement `validate()` + `validateMutualExclusion()` in `CLI.swift`; change `title` to `String?`

---

## Backlog

- [ ] #003 Refactor CLI to subcommand-based design ([plan](docs/plans/cli-subcommands.md))
  - **Summary**: Replace the flat `CLIOptions` struct (with runtime mutual-exclusion validation)
    with three typed `ParsableArguments` structs (`PostOptions`, `RemoveOptions`, `ListOptions`)
    and a `NihilMode` enum for dispatch. `remove` and `list` become explicit subcommands;
    `post` is the default so `nihil --message "hi"` continues to work without typing `post`.
    Eliminates `validateMutualExclusion()` — the type system now enforces the separation.
  - **Why**: Mutual exclusion via runtime validation (#002) is correct but works around a
    structural problem: three distinct modes collapsed into one struct. Separate types make the
    CLI self-documenting, produce better per-subcommand `--help` output, and remove the need for
    `NihilError.invalidOptions`.
  - **Relevant files/concepts**: `Sources/NihilCore/CLI.swift` (replace `CLIOptions`),
    `Sources/nihil/main.swift` (use `parseMode()`, simplify callback detection),
    `Sources/NihilCore/AppDelegate.swift` (switch on `NihilMode`),
    `Sources/NihilCore/NotificationPoster.swift` (update `post()` signature to `PostOptions`),
    `Tests/NihilCoreTests/CLIParsingTests.swift` (restructure; delete mutual-exclusion tests).
  - **Subtasks**:
    - [ ] #003a Create `docs/plans/cli-subcommands.md`
    - [ ] #003b Write failing tests for `PostOptions`, `RemoveOptions`, `ListOptions` (TDD-red)
    - [ ] #003c Replace `CLI.swift`: new structs + `NihilMode` + `parseMode()`
    - [ ] #003d Update `main.swift` to use `parseMode()`
    - [ ] #003e Update `AppDelegate.swift` to switch on `NihilMode`
    - [ ] #003f Update `NotificationPoster.swift` signature to accept `PostOptions`
    - [ ] #003g Remove `NihilError.invalidOptions` (no callers remain)

- [ ] #004 Implement `NotificationPoster.post()`, `remove()`, `list()`
  - **Summary**: The core notification engine. `post()` requests authorization, builds a
    `UNMutableNotificationContent` from `PostOptions` (title, subtitle, body, sound,
    interruptionLevel, userInfo callback keys), and calls `UNUserNotificationCenter.add()`.
    `remove()` filters `deliveredNotifications()` by group ID and removes matches.
    `list()` returns the filtered delivered set for tab-separated printing.
  - **Why**: This is the primary goal of the tool — SPEC.md §Goals "Send macOS notifications
    from the command line". Every other feature depends on this working. The integration tests
    in `NihilIntegrationTests` are all gated on `post()` being implemented.
  - **Relevant files/concepts**: `Sources/NihilCore/NotificationPoster.swift`
    (`NotificationCenterInterface`, `SystemNotificationCenter`), `Sources/NihilCore/NihilError.swift`
    (`.authorizationDenied`), SPEC.md §Authorization (first-run permission dialog flow),
    SPEC.md §Architecture "Native grouping" (`UNNotificationRequest.identifier` = group ID),
    `CallbackExecutor.UserInfoKey` (keys to store in `userInfo`),
    `Tests/NihilIntegrationTests/NotificationIntegrationTests.swift`.

- [ ] #005 Implement `NotificationAction.parse()` and `toUNAction()`
  - **Summary**: Parse the `--action "label=...,type=...,value=..."` spec string into a
    `NotificationAction` struct, validate all fields (label present, type one of
    `open|execute|activate`, value present, max 3 actions per notification), and convert to a
    `UNNotificationAction` for registration with a `UNNotificationCategory`. The category must
    be registered with the notification center before the request is posted.
  - **Why**: Action buttons are nihil's primary new feature beyond terminal-notifier — SPEC.md
    §Goals "Support action buttons on notifications (new — terminal-notifier didn't have this)".
    SPEC.md §Action buttons documents the spec format and the 3-button limit. Without this,
    `--action` flags are silently ignored.
  - **Relevant files/concepts**: `Sources/NihilCore/Action.swift` (`NotificationAction`,
    `ActionType`), `UNNotificationAction`, `UNNotificationCategory`,
    `UNUserNotificationCenter.setNotificationCategories()`,
    SPEC.md §Architecture "Action buttons via categories",
    `docs/architecture.md` §Action buttons (category identifier derivation, registration timing),
    `Tests/NihilCoreTests/ActionParsingTests.swift`.

- [ ] #006 Implement `AppDelegate.handleCLIOptions()` full flow (auth → post → exit)
  - **Summary**: Wire the full post-mode dispatch: switch on `NihilMode` to route `.remove` to
    `poster.remove()`, `.list` to `poster.list()` with formatted output, and `.post` through
    auth → `poster.post()` → exit. Handle the `--message`-from-stdin fallback (`isatty` check).
    Produce the correct exit codes (0 on success, 1 on auth denied or other error).
  - **Why**: `AppDelegate` is the orchestrator that makes nihil behave correctly as a CLI tool.
    SPEC.md §CLI Interface defines the subcommand routing and SPEC.md §Authorization defines the
    error message and exit behaviour on denial. The stub currently exits immediately without
    doing any work.
  - **Relevant files/concepts**: `Sources/NihilCore/AppDelegate.swift` (`handleCLIOptions`),
    `Sources/NihilCore/NotificationPoster.swift`, `Sources/nihil/main.swift` (mode detection,
    how `NihilMode?` is passed in), `isatty(STDIN_FILENO)` (stdin piping detection),
    SPEC.md §CLI Interface (stdin fallback example), `NihilError.authorizationDenied`.

- [ ] #007 Implement `CallbackExecutor.execute()` (open/execute/activate dispatch)
  - **Summary**: Read `nihil.execute`, `nihil.open`, and `nihil.activate` keys from the
    notification's `userInfo` dictionary and dispatch each: run shell commands via
    `CommandRunnerInterface`, open URLs via `WorkspaceInterface.open()`, and activate apps
    by looking up their bundle URL with `WorkspaceInterface.urlForApplication()` then opening
    that URL. All three are independent and non-exclusive — a notification may carry any
    combination.
  - **Why**: Click callbacks are a core goal — SPEC.md §Goals "Support click callbacks (open
    URL, run command, activate app)". The `userInfo` keys are stored during `post()` (#004)
    and read back here when nihil is re-launched on click. Without this, clicking a notification
    does nothing.
  - **Relevant files/concepts**: `Sources/NihilCore/Callback.swift` (`CallbackExecutor`,
    `UserInfoKey`, `WorkspaceInterface`, `CommandRunnerInterface`),
    `docs/architecture.md` §userInfo key schema,
    `Tests/NihilCoreTests/CallbackTests.swift` (mock-based tests already written, currently red).

- [ ] #008 Implement `NotificationDelegate` click handling (action identifier routing)
  - **Summary**: In `didReceive`, check `response.actionIdentifier` to distinguish body clicks
    (`UNNotificationDefaultActionIdentifier`) from button clicks (custom identifiers). For body
    clicks, dispatch via `CallbackExecutor.execute(userInfo:actionIdentifier:)` using the
    `nihil.open`/`nihil.execute`/`nihil.activate` keys. For button clicks, look up the
    per-button payload stored under `nihil.action.<identifier>` in `userInfo` and dispatch
    the appropriate action type.
  - **Why**: This is the re-launch half of the click callback flow — SPEC.md §Architecture
    "Re-launch for click callbacks" and SPEC.md §Action buttons "If the user clicks a button,
    that button's action fires instead". Depends on #007 (`CallbackExecutor`) and #005
    (action button `userInfo` schema) being complete first.
  - **Relevant files/concepts**: `Sources/NihilCore/NotificationDelegate.swift`
    (`userNotificationCenter(_:didReceive:withCompletionHandler:)`),
    `UNNotificationDefaultActionIdentifier`, `UNNotificationDismissActionIdentifier`,
    `docs/architecture.md` §Notification lifecycle (steps 6–12),
    `CallbackExecutor.UserInfoKey.actionPrefix`.

- [ ] #009 Code signing and notarization guide
  - **Summary**: Document the steps to sign `nihil.app` with an Apple Developer ID certificate
    and submit it for notarization, so Gatekeeper allows it to run on machines where it wasn't
    built. Include the Makefile targets or scripts needed (`codesign`, `xcrun notarytool`).
  - **Why**: SPEC.md §Open questions "Code signing: Unsigned `.app` works locally. Distribution
    via Homebrew or direct download will require at minimum ad-hoc signing, ideally Apple
    Developer ID signing + notarization." Without this, downloaded binaries are quarantined
    and users see a "cannot be opened because the developer cannot be verified" dialog.
  - **Relevant files/concepts**: `Info.plist` (bundle ID used in signing identity),
    `Makefile` (add `sign` and `notarize` targets), Apple Developer ID certificate,
    `xcrun codesign`, `xcrun notarytool`, `docs/` (create `docs/distribution.md`).

- [ ] #010 Homebrew distribution (cask vs formula decision)
  - **Summary**: Publish nihil so users can install it with `brew install nihil` or
    `brew install --cask nihil`. A **cask** installs the `.app` bundle to `/Applications` and
    adds a PATH symlink — the right model for nihil. A **formula** compiles from source, which
    requires Xcode and is awkward for app bundles. Write the cask definition and document the
    release process (tag → GitHub Release with zipped `.app` → cask PR).
  - **Why**: SPEC.md §Goals "Distribute as a `.app` bundle with the inner binary symlinked into
    PATH" and SPEC.md §Open questions "Homebrew formula vs. cask: Binary with `.app` wrapper
    is more naturally a cask than a formula." Homebrew is the standard distribution channel for
    macOS CLI tools.
  - **Relevant files/concepts**: `Makefile` (`build`, `install` targets as reference for what
    the cask needs to replicate), SPEC.md §Build & Distribution "Release artifact",
    `docs/` (create `docs/distribution.md`), Homebrew Cask cookbook
    (`https://docs.brew.sh/Cask-Cookbook`), #009 (notarization is a prerequisite for cask
    distribution).

---

## Done

- [x] #000 Initialize the nihil project
  - [x] #000a Initialize git repository
  - [x] #000b Write SPEC.md
