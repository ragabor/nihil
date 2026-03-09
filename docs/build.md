# nihil — Build & Tooling Reference

## Prerequisites

### Xcode (required for tests)

`XCTest` is part of Xcode — it is **not** included with Command Line Tools alone.
Full Xcode must be installed and selected before `swift test` will work:

```sh
# 1. Install Xcode from the App Store or https://developer.apple.com/download/
# 2. Point xcode-select at it:
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer

# Verify:
xcode-select -p   # should print the Xcode path, not /Library/Developer/CommandLineTools
```

`make build` (compiling the binary) works with CLT only. Tests require Xcode.

### Development tools

Install linting and formatting tools (one-time):

```sh
make deps
# Installs swiftlint and swift-format via Homebrew if not already present.
```

Then resolve SPM dependencies:

```sh
make resolve
# Downloads swift-argument-parser. Creates Package.resolved.
```

---

## Building

### Type-check only (fastest feedback)

```sh
make check
# Runs `swift build` in debug mode. Does not assemble the .app bundle.
```

### Full release build + app bundle

```sh
make build
# Runs `swift build -c release`
# Assembles nihil.app/Contents/MacOS/nihil, Info.plist, and icon.
```

### Install into PATH

```sh
make install
# Symlinks nihil.app/Contents/MacOS/nihil → /usr/local/bin/nihil
```

To verify the install:

```sh
nihil --message "Hello from nihil" --title "Test"
```

---

## Lint

```sh
make lint
# Runs: swiftlint --strict
# In strict mode, all warnings are treated as errors.
# The CI gate requires lint to pass before merging.
```

Inline suppression (use sparingly):

```swift
// swiftlint:disable:next force_unwrapping
let url = URL(string: "https://example.com")!
```

Configuration: [`.swiftlint.yml`](../.swiftlint.yml)

---

## Format

```sh
make format
# Runs: swift-format format --in-place --recursive Sources/ Tests/
# Modifies files in-place. Commit the result.
```

Configuration: [`.swift-format`](../.swift-format)

> swift-format and swiftlint can disagree on minor style points. Prefer
> swift-format's output; add a targeted swiftlint disable comment only if
> the conflict causes a lint error.

---

## Tests

### Unit tests (fast)

```sh
make test
# Runs: swift test --filter NihilCoreTests
# No notification permission required. No app bundle context.
# Expected result during TDD: some tests fail (red state is intentional).
```

### Integration tests (slow, requires permission)

```sh
make test-integration
# Runs: swift test --filter NihilIntegrationTests
# Precondition: nihil must have notification permission.
#   Grant it: System Settings → Notifications → nihil → Allow Notifications
#   (nihil.app must be in /Applications or built once so macOS registers it)
```

To run a single test:

```sh
swift test --filter NihilCoreTests/CLIParsingTests/testDefaultTitle_isTerminal
```

### Expected test states during scaffolding

| Suite | Test | State | Reason |
|---|---|---|---|
| `CLIParsingTests` | all | PASS | Pure ArgumentParser parsing, no stubs |
| `ActionParsingTests` | `testParse_*` | **FAIL** | `Action.parse()` throws `.notImplemented` |
| `ActionParsingTests` | `testToUNAction_*` | **FAIL** | `toUNAction()` throws `.notImplemented` |
| `CallbackTests` | `testExecute_withEmptyUserInfo_doesNotCrash` | PASS | Stub is a no-op |
| `CallbackTests` | `testExecute_with*Key_*` | **FAIL** | `execute()` is not yet implemented |
| `NihilIntegrationTests` | all | **FAIL** | `NotificationPoster.post()` throws `.notImplemented` |

---

## Cleaning

```sh
make clean
# Removes .build/ and nihil.app
```

---

## Git hooks

A pre-commit hook lives at `scripts/pre-commit`. It runs three checks before
every commit: `swift build`, `swiftlint --strict`, and `swift-format` format
verification on staged Swift files.

Install the hook once after cloning:

```sh
make hooks
# Symlinks scripts/pre-commit → .git/hooks/pre-commit
```

If the hook rejects a commit because of formatting, run `make format` then
re-stage and re-commit.

---

## Project structure that SPM produces

After `swift build`:

```
.build/
  debug/nihil        ← debug binary
  release/nihil      ← release binary (after `make build`)
nihil.app/           ← assembled by Makefile
  Contents/
    MacOS/nihil      ← symlink target for /usr/local/bin/nihil
    Info.plist
    Resources/
      AppIcon.icns   ← optional, copied from assets/ if present
```
