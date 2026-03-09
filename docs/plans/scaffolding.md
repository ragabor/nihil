# Plan: #001 — Project Scaffolding

**Goal**: Create a compiling project skeleton with a TDD-ready failing integration test,
a complete Makefile, and an agent harness (CLAUDE.md, TODOs.md, docs/).

**Status**: Complete

---

## Files created

### Config / manifests
- `Package.swift` — SPM manifest: `nihil` executable + `NihilCore` library + two test targets
- `Info.plist` — App bundle config: `LSUIElement=true`, `CFBundleIdentifier=com.nihil.nihil`
- `.gitignore` — Excludes `.build/`, `nihil.app`, `Package.resolved`
- `Makefile` — `build`, `check`, `lint`, `format`, `resolve`, `test`, `test-integration`, `install`, `clean`, `deps`
- `.swiftlint.yml` — Strict mode; `todo` rule disabled to allow stub comments
- `.swift-format` — 4-space indent, 120-char line length

### Agent harness
- `CLAUDE.md` — Operating procedure, commands, code conventions, learnings
- `TODOs.md` — Checklist with #000 done, #001 in progress, #002–#009 in backlog
- `docs/build.md` — Build, lint, format, test reference
- `docs/architecture.md` — Library/executable split, operating modes, DI, concurrency
- `docs/plans/scaffolding.md` — This file

### Sources
- `Sources/nihil/main.swift` — Entry point; detects post vs callback mode, starts NSApplication
- `Sources/NihilCore/NihilError.swift` — Error enum: notImplemented, authorizationDenied, invalidAction, noMessage
- `Sources/NihilCore/CLI.swift` — `CLIOptions: ParsableArguments` with all SPEC.md flags
- `Sources/NihilCore/Action.swift` — `NotificationAction` struct + stubbed `parse()` + `toUNAction()`
- `Sources/NihilCore/Callback.swift` — Protocols + system impls + stubbed `CallbackExecutor`
- `Sources/NihilCore/NotificationPoster.swift` — Protocol + system impl + stubbed `post/remove/list`
- `Sources/NihilCore/AppDelegate.swift` — NSApplicationDelegate skeleton + stub dispatch
- `Sources/NihilCore/NotificationDelegate.swift` — UNUserNotificationCenterDelegate skeleton

### Tests
- `Tests/NihilCoreTests/CLIParsingTests.swift` — All **green** (pure parsing, no stubs)
- `Tests/NihilCoreTests/ActionParsingTests.swift` — All **red** (stubs throw notImplemented)
- `Tests/NihilCoreTests/CallbackTests.swift` — Mixed (smoke test green, behaviour tests red)
- `Tests/NihilIntegrationTests/NotificationIntegrationTests.swift` — All **red** (post() stub)

---

## Key architectural decision

SPEC.md described a flat `Sources/` layout. The actual layout uses
`Sources/nihil/` (executable) + `Sources/NihilCore/` (library) because SPM
does not support `@testable import` on executable targets. Documented in
`docs/architecture.md`.
