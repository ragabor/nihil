# Intended filename: action-parsing.md

## Goal

Implement `NotificationAction.parse()` and `toUNAction()` in `Action.swift`, and wire
the parsed actions into `NotificationPoster.post()` so that action buttons actually appear
on delivered notifications.

---

## Context

`--action` flags are already accepted by the CLI (`PostOptions.actions: [String]`), but
`NotificationAction.parse()` and `toUNAction()` both throw `notImplemented`, so every
`--action` spec is silently dropped. `NotificationPoster.post()` never registers a
`UNNotificationCategory`, so no buttons appear. The TDD-red tests in
`ActionParsingTests.swift` express the desired behaviour; this task makes them green and
wires the result into `post()`.

---

## Design decisions (per user input)

- **Action identifier**: sanitized label — `label.lowercased()` with non-alphanumeric chars
  replaced by `_`. E.g. `"Open Logs"` → `"open_logs"`. Used as the `UNNotificationAction`
  identifier and the `userInfo` key suffix (`nihil.action.open_logs`).
- **Value with commas**: find the first occurrence of `value=` in the spec string; take
  everything after it as the value verbatim (commas allowed). Parse `label=` and `type=`
  from the prefix portion only.
- **Scope**: full wiring — `parse()`, `toUNAction()`, and `NotificationPoster.post()` updates
  are all part of this task. Action buttons will appear on real notifications after this task.

---

## Files to create / modify

| File | Change |
|---|---|
| `Sources/NihilCore/Action.swift` | Add `identifier` computed prop; implement `parse()`; change `toUNAction()` to non-throwing and implement it |
| `Sources/NihilCore/NotificationPoster.swift` | Update `post()`: parse actions, validate ≤ 3, store `nihil.action.<id>` in userInfo, register `UNNotificationCategory` |
| `Tests/NihilCoreTests/ActionParsingTests.swift` | Update `testToUNAction_producesActionWithMatchingTitle` to remove `try` (function no longer throws) |
| `Tests/NihilCoreTests/NotificationPosterTests.swift` | Update `MockNotificationCenter` to track `setNotificationCategories` calls; add 5 new action-wiring tests |

---

## Subtasks

### #005a — `NotificationAction.identifier` + `parse()` in `Action.swift`

Add a `public var identifier: String` computed property that sanitizes the label:

```swift
public var identifier: String {
    label.lowercased()
        .map { ($0.isLetter || $0.isNumber) ? $0 : "_" }
        .map(String.init).joined()
}
```

Implement `parse(_ spec: String)`:

1. Guard `!spec.isEmpty` → throw `NihilError.invalidAction("Empty action spec")`
2. Find `spec.range(of: "value=")`. If nil → throw `invalidAction("Missing 'value' field …")`
3. `let valueStr = String(spec[valueRange.upperBound...])` — everything after `value=`
4. `let prefix = String(spec[..<valueRange.lowerBound])` — everything before `value=`
5. Split `prefix` on `,`; for each token split on `=` (maxSplits: 1) to extract `label` and `type`
6. Guard `label` present and non-empty → throw `invalidAction("Missing 'label' …")`
7. Guard `type` present → throw `invalidAction("Missing 'type' …")`
8. Guard `ActionType(rawValue: typeStr) != nil` → throw `invalidAction("Invalid type …")`
9. Guard `!valueStr.isEmpty` → throw `invalidAction("Empty 'value' …")`
10. Return `NotificationAction(label:type:value:)`

After #005a: `ActionParsingTests` valid-parse tests and most error tests go green.
`testToUNAction_*` still red (toUNAction not yet implemented).

### #005b — `toUNAction()` in `Action.swift`

Change signature to non-throwing and implement:

```swift
public func toUNAction() -> UNNotificationAction {
    UNNotificationAction(identifier: identifier, title: label, options: [])
}
```

Also update `testToUNAction_producesActionWithMatchingTitle` in `ActionParsingTests.swift`
to remove `try` (the function no longer throws).

After #005b: all `ActionParsingTests` green.

### #005c — Failing tests for action wiring in `NotificationPosterTests.swift`

Update `MockNotificationCenter` to track categories:

```swift
var capturedCategories: [Set<UNNotificationCategory>] = []

func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {
    capturedCategories.append(categories)
}
```

Add new tests (all red until #005d):

- `testPost_withOneAction_registersCategoryOnce` — verify `mock.capturedCategories.count == 1`
- `testPost_withOneAction_setsCategoryIdentifier` — verify `content.categoryIdentifier` equals
  the notification's request identifier
- `testPost_withOneAction_storesActionPayloadInUserInfo` — verify
  `userInfo["nihil.action.deploy"] == "make deploy-prod"` for
  `--action "label=Deploy,type=execute,value=make deploy-prod"`
- `testPost_withNoActions_doesNotRegisterCategory` — verify `capturedCategories.isEmpty`
- `testPost_withMoreThan3Actions_throwsInvalidAction` — pass 4 `--action` specs, verify
  `NihilError.invalidAction` is thrown

### #005d — Update `NotificationPoster.post()` to wire actions

After building `identifier` (groupID or UUID) and before `center.add(request)`:

```swift
// 1. Parse and validate actions
let parsedActions = try options.actions.map { try NotificationAction.parse($0) }
guard parsedActions.count <= 3 else {
    throw NihilError.invalidAction("Maximum 3 action buttons per notification, got \(parsedActions.count)")
}

// 2. Store action payloads in userInfo
for action in parsedActions {
    userInfo[CallbackExecutor.UserInfoKey.actionPrefix + action.identifier] = action.value
}
content.userInfo = userInfo  // assign userInfo to content (moved here)

// 3. Register category if actions present
if !parsedActions.isEmpty {
    let unActions = parsedActions.map { $0.toUNAction() }
    let category = UNNotificationCategory(
        identifier: identifier,
        actions: unActions,
        intentIdentifiers: [],
        options: []
    )
    center.setNotificationCategories([category])
    content.categoryIdentifier = identifier
}
```

Reuse:
- `CallbackExecutor.UserInfoKey.actionPrefix` (`"nihil.action."`) — already defined in
  `Sources/NihilCore/Callback.swift:61`
- `SystemNotificationCenter.setNotificationCategories()` — already implemented in
  `Sources/NihilCore/NotificationPoster.swift:14`

After #005d: all `NotificationPosterTests` (including new ones) green; all `ActionParsingTests` green.

---

## Verification

```sh
make check   # type-check; must pass
make lint    # strict SwiftLint; must pass
make test    # all NihilCoreTests must pass
```

Manually confirm action buttons with a real notification after `make build && make install`:

```sh
nihil --message "Deploy ready" --title "CI" \
      --action "label=Deploy,type=execute,value=make deploy-prod" \
      --action "label=View Logs,type=open,value=https://logs.example.com"
```

Two buttons ("Deploy" and "View Logs") should appear on the notification in Notification Center.
