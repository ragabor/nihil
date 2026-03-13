# action-identifier-routing.md

> **Intended filename**: `docs/plans/action-identifier-routing.md`
> Rename this file immediately after Plan Mode exits.

---

## Context

After #007 (`CallbackExecutor.execute()`) and #005 (action button `userInfo` schema),
the re-launch half of the click callback flow has two gaps:

1. **`CallbackExecutor.execute()` ignores `actionIdentifier`** — it always dispatches
   the top-level body-click keys (`nihil.execute`, `nihil.open`, `nihil.activate`)
   regardless of whether the user clicked the notification body or a button.

2. **`NotificationPoster.post()` stores only the action value, not the type** —
   `userInfo["nihil.action.deploy"] = "make deploy-prod"` is written, but the type
   (`execute/open/activate`) is not. Without the type, `CallbackExecutor` cannot know
   how to dispatch the value on a button click.

Both gaps are closed together in this task because they share the `execute()` branching point.

---

## Goal

Extend `CallbackExecutor.execute()` to route by `actionIdentifier`: dispatch the per-button
payload (type + value stored under `nihil.action.<id>.type` / `nihil.action.<id>`) for
button clicks; dispatch top-level body-click keys for body clicks and `nil`; silently
return for `UNNotificationDismissActionIdentifier`.

---

## Files to create / modify

### `Sources/NihilCore/Callback.swift`

**`UserInfoKey` enum** — add one constant:
```swift
public static let actionTypeSuffix = ".type"
```
Used as: `actionPrefix + id + actionTypeSuffix` → `"nihil.action.deploy.type"`.

**`execute(userInfo:actionIdentifier:)`** — replace the current body with a 3-way router:

```
dismiss (UNNotificationDismissActionIdentifier) → return early, no dispatch

body click (nil or UNNotificationDefaultActionIdentifier)
    → existing behavior: dispatch nihil.execute / nihil.open / nihil.activate

button click (any other identifier)
    → read nihil.action.<id> as value
    → read nihil.action.<id>.type as typeString
    → guard both present, else silent no-op
    → switch NotificationAction.ActionType(rawValue: typeString):
        .execute  → runner.run(command: value)
        .open     → URL(string: value) → workspace.open; else stderr
        .activate → workspace.urlForApplication → workspace.open; else stderr
        nil/unknown → silent no-op
```

The button and body paths are mutually exclusive (`if/else` not two passes),
so pressing a button never also fires the body-click callbacks.

### `Sources/NihilCore/NotificationPoster.swift`

In the `for action in parsedActions` loop, add a second write immediately after the
existing value write:

```swift
// existing:
userInfo[CallbackExecutor.UserInfoKey.actionPrefix + action.identifier] = action.value
// add:
userInfo[
    CallbackExecutor.UserInfoKey.actionPrefix
    + action.identifier
    + CallbackExecutor.UserInfoKey.actionTypeSuffix
] = action.type.rawValue
```

### `Tests/NihilCoreTests/CallbackTests.swift`

New test group `// MARK: - Action identifier routing`:

| Test | What it asserts |
|---|---|
| `testExecute_withDefaultActionIdentifier_dispatchesBodyClickKeys` | Body-click command still runs when `UNNotificationDefaultActionIdentifier` is passed (regression guard) |
| `testExecute_withNilActionIdentifier_dispatchesBodyClickKeys` | `nil` actionIdentifier triggers body-click path (preserves existing call sites) |
| `testExecute_withDismissActionIdentifier_doesNotDispatch` | `UNNotificationDismissActionIdentifier` with body-click key in userInfo — `executedCommands` empty |
| `testExecute_withButtonAction_execute_runsCommand` | id=`"deploy"`, type=`"execute"`, value=`"make prod"` → `executedCommands == ["make prod"]` |
| `testExecute_withButtonAction_open_opensURL` | id=`"view_logs"`, type=`"open"`, value=`"https://logs.example.com"` → URL opened |
| `testExecute_withButtonAction_activate_activatesApp` | id=`"terminal"`, type=`"activate"`, value=`"com.apple.Terminal"` → bundle lookup + app open |
| `testExecute_withButtonAction_doesNotDispatchBodyCallbacks` | Button press with top-level body keys also present — only button payload fires |
| `testExecute_withButtonAction_missingTypeKey_doesNotCrash` | Value key present, type key absent → no dispatch, no crash |
| `testExecute_withButtonAction_invalidOpenURL_doesNotOpen` | type=`"open"`, control-char URL → `openedURLs` empty, no crash |
| `testExecute_withButtonAction_appNotFound_doesNotOpen` | type=`"activate"`, `appURLToReturn = nil` → `openedURLs` empty, lookup recorded |

### `Tests/NihilCoreTests/NotificationPosterTests.swift`

Add one test after the existing action payload test:

`testPost_withOneAction_storesActionTypeInUserInfo` — asserts
`userInfo["nihil.action.deploy.type"] as? String == "execute"`.

### `docs/architecture.md`

- **userInfo key schema table**: add `nihil.action.<label>.type | String | Action type (open/execute/activate) for button-click routing`
- **Action buttons section**: update dispatch description to reference the two-key lookup
- **Notification lifecycle step 11**: expand to cover button routing and dismiss early-exit

---

## Subtasks

- `#008a` Write 10 TDD-red routing tests in `CallbackTests.swift`. Confirm `make test` fails.
- `#008b` Write 1 TDD-red type-storage test in `NotificationPosterTests.swift`. Confirm `make test` fails.
- `#008c` Add `UserInfoKey.actionTypeSuffix` constant to `Callback.swift`.
- `#008d` Update `NotificationPoster.post()` to store `.type` key. `#008b` test goes green.
- `#008e` Implement action-identifier routing in `CallbackExecutor.execute()`. `#008a` tests go green.
- `#008f` `make check && make lint && make test` — full suite green.
- `#008g` Update `docs/architecture.md`.
- `#008h` Mark #008 done in `TODOs.md`.

---

## Edge cases

- **nil vs default**: Both must trigger the body-click path. Existing `CallbackTests` call
  `executor.execute(userInfo:)` without `actionIdentifier` (passes `nil`), so `nil` must
  not fall into the button path.
- **Dismiss**: Guard fires before any dispatch. `UNNotificationDismissActionIdentifier`
  is a framework constant — compare against it, never against a string literal.
- **Missing type key**: If `nihil.action.<id>` exists but `.type` is absent, silent no-op.
  Do not fall back to body-click dispatch.
- **Body keys present on button click**: The button path returns early after dispatching
  the button action, so body-click keys are never read.

---

## Verification

```sh
make check   # type-check — catches missing constants, wrong types
make lint    # SwiftLint strict — no new violations
make test    # all NihilCoreTests green, including all new #008 tests
```

All 6 pre-existing `CallbackTests` must remain green.
All pre-existing `NotificationPosterTests` must remain green.
`NotificationDelegate.swift` requires **no changes**.
