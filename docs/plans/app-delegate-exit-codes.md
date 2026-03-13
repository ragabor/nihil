# Plan: AppDelegate exit codes + tests (#006)

> **Intended filename**: `app-delegate-exit-codes.md`
> *(Plan Mode generated a random slug — rename immediately after approval)*

---

## Context

`AppDelegate.handleMode()` already routes `.post`/`.remove`/`.list` correctly and handles
stdin fallback and auth error messages. The single gap blocking #006 is **exit codes**:
all paths call `NSApp.terminate(nil)`, which always exits 0. SPEC.md §Authorization and the
TODO both require exit 1 on auth denied or any other error.

No unit tests exist for `AppDelegate.handleMode()`. The integration tests in
`NotificationIntegrationTests.swift` exercise `NotificationPoster` directly, not the
delegate orchestration layer.

---

## Goal

Produce correct exit codes from `AppDelegate.handleMode()` (0 on success, 1 on any error),
and add unit + E2E tests that verify this behavior.

---

## Preconditions / postconditions

**Preconditions (already true):**
- `NotificationPoster.post/remove/list` is complete (#004)
- Mode routing in `handleMode()` is structurally correct
- `MockNotificationCenter` exists in `NotificationPosterTests.swift` (needs extraction)

**Postconditions (must become true):**
| Invocation | exit code | stderr |
|---|---|---|
| `nihil --message "Hi"` (auth granted) | 0 | — |
| `echo "Hi" \| nihil` (stdin fallback) | 0 | — |
| `nihil` (permission denied) | 1 | "error: notification permission denied.\n…" |
| `nihil` (no message, no stdin) | 1 | "error: no message provided. Use --message or pipe via stdin.\n" |
| Any other `poster.post()` error | 1 | "error: \(error)\n" |
| `nihil remove myGroup` | 0 | — |
| `nihil list ALL` | 0 | — |

---

## Files to create / modify

| File | Action |
|---|---|
| `Sources/NihilCore/AppDelegate.swift` | Inject `poster:` + `exitHandler:` params; replace all `NSApp.terminate(nil)` with `exitHandler(0/1)` |
| `Sources/nihil/main.swift` | No change required (default args keep it working) |
| `Tests/NihilCoreTests/MockNotificationCenter.swift` | **New** — extract `MockNotificationCenter` from `NotificationPosterTests.swift` |
| `Tests/NihilCoreTests/NotificationPosterTests.swift` | Remove inline `MockNotificationCenter` definition |
| `Tests/NihilCoreTests/AppDelegateTests.swift` | **New** — unit tests for routing + exit codes |
| `Tests/NihilIntegrationTests/CLIBehaviorTests.swift` | **New** — E2E process-spawn tests |
| `TODOs.md` | Mark #006 done |

---

## Implementation detail

### 1. AppDelegate changes

```swift
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let mode: NihilMode?
    private let notificationDelegate: NotificationDelegate
    private let poster: NotificationPoster
    private let exitHandler: (Int32) -> Void

    public init(
        mode: NihilMode?,
        poster: NotificationPoster = NotificationPoster(),
        exitHandler: @escaping (Int32) -> Void = { exit($0) }
    ) {
        self.mode = mode
        self.poster = poster
        self.exitHandler = exitHandler
        self.notificationDelegate = NotificationDelegate()
        super.init()
    }
```

In `handleMode()`, replace all `NSApp.terminate(nil)` calls:
- **Success paths**: `exitHandler(0)`
- **Error paths**: `fputs("error: …\n", stderr); exitHandler(1); return`

Concrete error-path structure for `.post`:
```swift
case .post(let opts):
    guard let message = opts.message ?? readStdin() else {
        fputs("error: no message provided. Use --message or pipe via stdin.\n", stderr)
        exitHandler(1)
        return
    }
    do {
        try await poster.post(message: message, options: opts)
    } catch NihilError.authorizationDenied {
        fputs(
            "error: notification permission denied.\n"
                + "Grant access: System Settings → Notifications → nihil\n",
            stderr
        )
        exitHandler(1)
        return
    } catch {
        fputs("error: \(error)\n", stderr)
        exitHandler(1)
        return
    }
    exitHandler(0)
```

The callback-mode timeout in `applicationDidFinishLaunching` also becomes `exitHandler(0)`.

### 2. MockNotificationCenter extraction

Move the `MockNotificationCenter` class out of `NotificationPosterTests.swift` into a new
`Tests/NihilCoreTests/MockNotificationCenter.swift` file. Both `NotificationPosterTests` and
the new `AppDelegateTests` will use it.

### 3. AppDelegateTests.swift — unit tests

Use `MockNotificationCenter` (controls auth result/error) + a captured exit-code variable:

```swift
final class AppDelegateTests: XCTestCase {
    var mock: MockNotificationCenter!
    var recordedExitCode: Int32?

    override func setUp() {
        mock = MockNotificationCenter()
        recordedExitCode = nil
    }

    func makeDelegate(mode: NihilMode) -> AppDelegate {
        AppDelegate(
            mode: mode,
            poster: NotificationPoster(center: mock),
            exitHandler: { [weak self] code in self?.recordedExitCode = code }
        )
    }

    // Tests to cover:
    // testPost_success_exits0
    // testPost_authDenied_exits1
    // testPost_otherError_exits1
    // testRemove_exits0
    // testList_exits0
}
```

Note: these tests run `AppDelegate.applicationDidFinishLaunching(_:)` which spawns a `Task`.
Use `XCTestExpectation` with a short timeout to wait for the async task to complete.

### 4. CLIBehaviorTests.swift — E2E process-spawn tests

Locate the built binary relative to the test bundle, then use `Process` to invoke it:

```swift
private func runNihil(args: [String]) throws -> (exitCode: Int32, stdout: String, stderr: String)
```

Tests that don't require notification permission (always runnable in CI):
- `testNoMessage_noStdin_exitsOne` — run with no args, assert exit 1, check stderr
- `testRemoveALL_exits0` — `nihil remove ALL`, assert exit 0

Tests that require permission (mark with `XCTSkipUnless` or keep in integration target):
- `testPost_withMessage_exits0`

---

## Subtask order (TDD: tests first)

1. Extract `MockNotificationCenter` → `MockNotificationCenter.swift`
2. Write failing `AppDelegateTests.swift` → `make test` (red)
3. Write failing `CLIBehaviorTests.swift` → `make test-integration` (red)
4. Refactor `AppDelegate` (add `poster:` + `exitHandler:` params, fix exit codes)
5. Verify unit tests go green: `make test`
6. Verify E2E tests go green: `make test-integration`
7. Run full gate: `make check && make lint && make test`
8. Mark #006 done in `TODOs.md`

---

## Verification

```sh
# Unit tests
make test

# Integration tests (requires nihil.app to be built and permission granted)
make build
make test-integration

# Manual smoke test
nihil.app/Contents/MacOS/nihil --message "hello"; echo $?   # expect 0
nihil.app/Contents/MacOS/nihil --message ""; echo $?        # invalid, but poster handles
echo "" | nihil.app/Contents/MacOS/nihil; echo $?           # empty stdin → exit 1
```
