# Plan: callback-executor.md

> **Intended filename:** `docs/plans/callback-executor.md` — rename immediately if the tool created a random slug.

## Context

`CallbackExecutor.execute()` is the re-launch half of the click-callback flow. When the user clicks a
notification body, macOS re-launches `nihil` with no arguments. `AppDelegate` detects callback mode,
installs `NotificationDelegate` as the delegate, and waits for `didReceive` to fire. That delegate
calls `executor.execute(userInfo:actionIdentifier:)` to dispatch whichever actions were stored in
`userInfo` at post time. Without this implementation, clicking a notification does nothing.

This plan covers #007 only: the body-click dispatch path (reading `nihil.execute`, `nihil.open`,
`nihil.activate` from top-level `userInfo` keys). Button-click routing via `actionIdentifier` is
deferred to #008.

---

## Goal

Implement `CallbackExecutor.execute()` so that clicking a notification body dispatches all stored
actions: runs shell commands, opens URLs, and activates apps.

---

## Preconditions → Postconditions

| Before (#007) | After (#007) |
|---|---|
| `execute()` is an empty stub — clicking a notification does nothing | `nihil.execute` → `runner.run(command:)` is called |
| | `nihil.open` → URL parsed and passed to `workspace.open(_:)` |
| | `nihil.activate` → bundle ID looked up, resulting URL passed to `workspace.open(_:)` |
| | Multiple keys present → all actions fire independently |
| | Malformed URL string → skipped, message printed to stderr |
| | Bundle ID not found (`urlForApplication` returns nil) → skipped, message printed to stderr |

---

## Files to create/modify

| File | Change |
|---|---|
| `Sources/NihilCore/Callback.swift` | Replace TODO stub with real implementation of `execute()` |
| `Tests/NihilCoreTests/CallbackTests.swift` | Add two error-path tests (TDD-red first) |

No new files. No new protocols. No changes to `NotificationDelegate`, `AppDelegate`, or any other file.

---

## Implementation

### `CallbackExecutor.execute()` (Callback.swift, lines 81–84)

Replace the TODO stub with:

```swift
public func execute(userInfo: [AnyHashable: Any], actionIdentifier: String? = nil) {
    // 1. Shell command
    if let command = userInfo[UserInfoKey.execute] as? String {
        runner.run(command: command)
    }

    // 2. URL open
    if let urlString = userInfo[UserInfoKey.open] as? String {
        if let url = URL(string: urlString) {
            workspace.open(url)
        } else {
            fputs("nihil: invalid URL: \(urlString)\n", stderr)
        }
    }

    // 3. App activate
    if let bundleID = userInfo[UserInfoKey.activate] as? String {
        if let appURL = workspace.urlForApplication(withBundleIdentifier: bundleID) {
            workspace.open(appURL)
        } else {
            fputs("nihil: app not found: \(bundleID)\n", stderr)
        }
    }
}
```

Key decisions:
- All three branches are **independent**: all present keys fire, in order (execute → open → activate).
- `actionIdentifier` is accepted but **ignored** in #007; #008 adds routing.
- stderr is written via `fputs(..., stderr)` directly — no injectable sink needed. Tests verify
  guard behavior (that the action is skipped) rather than the exact error string.

### New error-path tests (CallbackTests.swift)

Add after the existing `testExecute_withMultipleKeys_dispatchesAll` test:

```swift
func testExecute_withInvalidOpenURL_doesNotOpen() {
    let userInfo: [AnyHashable: Any] = [
        CallbackExecutor.UserInfoKey.open: "not a valid url !!"
    ]
    executor.execute(userInfo: userInfo)
    XCTAssertTrue(workspace.openedURLs.isEmpty)
}

func testExecute_withActivateKey_whenAppNotFound_doesNotOpen() {
    workspace.appURLToReturn = nil  // app not installed
    let userInfo: [AnyHashable: Any] = [
        CallbackExecutor.UserInfoKey.activate: "com.example.Missing"
    ]
    executor.execute(userInfo: userInfo)
    XCTAssertEqual(workspace.lookedUpBundleIDs, ["com.example.Missing"])
    XCTAssertTrue(workspace.openedURLs.isEmpty)
}
```

---

## Subtasks

- [ ] #007a Add two error-path tests to `CallbackTests.swift` and confirm they are TDD-red
- [ ] #007b Implement `CallbackExecutor.execute()` in `Callback.swift`
- [ ] #007c `make check && make lint && make test` — all 6 `CallbackTests` green

---

## Verification

```sh
make check   # type-check passes
make lint    # no SwiftLint violations
make test    # all NihilCoreTests pass, including:
             #   CallbackTests/testExecute_withExecuteKey_runsShellCommand
             #   CallbackTests/testExecute_withOpenKey_opensURL
             #   CallbackTests/testExecute_withActivateKey_looksUpAndOpensApp
             #   CallbackTests/testExecute_withMultipleKeys_dispatchesAll
             #   CallbackTests/testExecute_withInvalidOpenURL_doesNotOpen
             #   CallbackTests/testExecute_withActivateKey_whenAppNotFound_doesNotOpen
```

No integration test changes needed — `NotificationDelegate` already calls `execute()` correctly;
#008 will extend it for button routing.
