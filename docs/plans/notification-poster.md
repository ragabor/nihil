# Plan: #004 Implement NotificationPoster.post(), remove(), list()

## Goal
Implement the three core methods on `NotificationPoster` so nihil can post, remove, and list notifications via `UNUserNotificationCenter`.

## Context
`NotificationPoster` is the notification engine for nihil. All three methods are currently stubs — `post()` throws `NihilError.notImplemented`; `remove()` and `list()` silently no-op. The integration tests in `NotificationIntegrationTests.swift` are all gated on `post()` working. `AppDelegate.handleMode` is already fully wired — it calls all three methods and handles error routing. This task makes the full CLI flow functional for the first time.

---

## Files to create / modify

| File | Change |
|---|---|
| `Sources/NihilCore/NotificationPoster.swift` | Implement `post()`, `remove()`, `list()` |
| `Tests/NihilCoreTests/NotificationPosterTests.swift` | New file — unit tests with `MockNotificationCenter` |

---

## Implementation

### `post(message:options:)` — `NotificationPoster.swift`

```swift
public func post(message: String, options: PostOptions) async throws {
    let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
    guard granted else { throw NihilError.authorizationDenied }

    let content = UNMutableNotificationContent()
    content.title = options.title ?? "Terminal"
    content.subtitle = options.subtitle ?? ""
    content.body = message

    if let sound = options.sound {
        content.sound = sound == "default"
            ? .default
            : UNNotificationSound(named: UNNotificationSoundName(sound))
    }

    if options.ignoreDnD {
        content.interruptionLevel = .timeSensitive
    }

    var userInfo: [String: String] = [:]
    let identifier = options.group ?? UUID().uuidString
    userInfo[CallbackExecutor.UserInfoKey.group] = options.group
    if let execute = options.execute { userInfo[CallbackExecutor.UserInfoKey.execute] = execute }
    if let open = options.open     { userInfo[CallbackExecutor.UserInfoKey.open]    = open    }
    if let activate = options.activate { userInfo[CallbackExecutor.UserInfoKey.activate] = activate }
    content.userInfo = userInfo

    let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
    try await center.add(request)
}
```

Key decisions:
- `title` defaults to `"Terminal"` (matches SPEC §Posting flags table).
- `sound == "default"` → `UNNotificationSound.default`; named → `UNNotificationSound(named:)`.
- `--group` value is used as `request.identifier` — the OS auto-replaces notifications with the same identifier.
- Callback keys are stored in `userInfo` only when non-nil, so no empty strings pollute the dict.
- Actions (`--action`) are out of scope — that's task #005. The action parsing stubs exist; `post()` ignores `options.actions` for now.

### `remove(groupID:)` — `NotificationPoster.swift`

```swift
public func remove(groupID: String) async {
    if groupID == "ALL" {
        center.removeAllDeliveredNotifications()
    } else {
        center.removeDeliveredNotifications(withIdentifiers: [groupID])
    }
}
```

### `list(groupID:)` — `NotificationPoster.swift`

```swift
public func list(groupID: String) async -> [UNNotification] {
    let all = await center.deliveredNotifications()
    if groupID == "ALL" { return all }
    return all.filter { $0.request.identifier == groupID }
}
```

---

## Unit tests — `NotificationPosterTests.swift`

Create a `MockNotificationCenter: NotificationCenterInterface` that:
- Has a configurable `authResult: Bool` (default `true`)
- Has a configurable `authError: Error?`
- Records calls: `addedRequests: [UNNotificationRequest]`, `removedIdentifiers: [[String]]`, `removeAllCalled: Bool`
- Holds `stubbedDelivered: [UNNotification]`

Test cases:
- `testPost_requestsAuthorization` — `addedRequests.count == 1` when auth granted
- `testPost_whenAuthDenied_throwsAuthorizationDenied` — `authResult = false` → throws `.authorizationDenied`
- `testPost_setsTitle` — `content.title == "nihil Test"`
- `testPost_defaultsTitle_toTerminal` — title nil in options → `content.title == "Terminal"`
- `testPost_setsBody` — `content.body == passed message`
- `testPost_withGroup_usesGroupIDAsIdentifier` — `addedRequests[0].identifier == groupID`
- `testPost_withoutGroup_usesUUID` — identifier parses as valid UUID
- `testPost_withIgnoreDnD_setsTimeSensitiveLevel` — `interruptionLevel == .timeSensitive`
- `testPost_storesExecuteInUserInfo`
- `testPost_storesOpenInUserInfo`
- `testPost_storesActivateInUserInfo`
- `testPost_storesGroupInUserInfo`
- `testRemove_byGroupID_callsRemoveWithIdentifier`
- `testRemove_ALL_callsRemoveAll`
- `testList_byGroupID_filtersDelivered` — returns only notifications with matching identifier
- `testList_ALL_returnsAll`

Note: `UNNotification` cannot be instantiated directly in tests (it's an ObjC class with no public initializer). The `list()` unit tests will verify filtering logic using the mock's `stubbedDelivered` array; content assertions are covered by the integration tests.

---

## Subtask order

1. Write `MockNotificationCenter` + failing unit tests (`NotificationPosterTests.swift`) — confirm red.
2. Implement `post()` — run `make check && make lint && make test`.
3. Implement `remove()` and `list()` — run `make check && make lint && make test`.
4. Run `make build` + manual smoke test (`nihil --message "hello" --title "nihil"`).
5. Update `TODOs.md` (move #004 to Done, mark subtasks).
6. Commit.

---

## Open questions / risks

- **`UNNotification` in unit tests**: Cannot construct `UNNotification` directly — no public init. `list()` filtering logic will be partially verified by integration tests. Unit tests for `list` will stub `stubbedDelivered` as an empty array and verify the filter path by identity.
- **`interruptionLevel` availability**: `.timeSensitive` requires macOS 12+; project targets macOS 13+, so no `#available` guard needed.
- **Integration tests**: Run `make test-integration` only after `make build`. The test runner must be the nihil app bundle, not a bare `swift test`.

---

## Verification

```sh
# Unit tests green
make check && make lint && make test

# Manual smoke test (requires make build first, then permission grant)
make build
open nihil.app     # grant notification permission on first run
nihil --message "hello world" --title "nihil works"

# Integration tests (requires notification permission)
make test-integration
```
