# Plan: CLI Subcommand Refactor (#003)

## Context

`CLIOptions` is a flat struct that collapses three distinct modes (post / remove / list) into
one type, requiring runtime `validateMutualExclusion()` to catch invalid flag combinations.
The refactor introduces three typed `ParsableArguments` structs and a `NihilMode` enum so
the type system enforces separation. `remove` and `list` become subcommand-like positional
argument groups; `post` is the default so `nihil --message "hi"` continues to work unchanged.

---

## Files to modify

| File | Action |
|---|---|
| `Sources/NihilCore/CLI.swift` | Replace `CLIOptions` + validation with `PostOptions`, `RemoveOptions`, `ListOptions`, `NihilMode`, `parseMode()` |
| `Sources/NihilCore/NihilError.swift` | Remove `case invalidOptions(String)` — no callers remain |
| `Sources/nihil/main.swift` | Replace `postingFlags`/`isCallbackMode`/`parseOptions()` with `parseMode()` call; update `AppDelegate` init |
| `Sources/NihilCore/AppDelegate.swift` | `CLIOptions?` → `NihilMode?`; dispatch via `switch mode` |
| `Sources/NihilCore/NotificationPoster.swift` | Signature: `post(message:options:CLIOptions)` → `post(message:options:PostOptions)` |
| `Tests/NihilCoreTests/CLIParsingTests.swift` | Restructure: update struct names, add `parseMode()` tests, delete all 17 mutual-exclusion tests |

---

## Subtask order

1. `#003a` — Create `docs/plans/cli-subcommands.md` (this file)
2. `#003b` — Write failing tests (TDD-red): update existing tests to use new type names + add `parseMode()` tests; confirm red
3. `#003c` — Replace `CLI.swift` with new structs + `NihilMode` + `parseMode()`
4. `#003d` — Update `main.swift`
5. `#003e` — Update `AppDelegate.swift`
6. `#003f` — Update `NotificationPoster.swift` signature
7. `#003g` — Remove `NihilError.invalidOptions`; `make check && make lint && make test`

---

## Verification

```sh
make check   # no type errors
make lint    # no SwiftLint warnings
make test    # all 23 CLIParsingTests pass; CallbackTests still red (pre-existing, #007)
```

Manual smoke-tests after `make build`:
```sh
nihil --message "hello"            # post (default — no "post" needed)
nihil post --message "hello"       # explicit post
nihil remove ALL                   # remove subcommand
nihil list ALL                     # list subcommand
nihil remove ALL --message "hi"    # parse error: unrecognised option '--message'
nihil --remove ALL                 # parse error: unrecognised option '--remove'
nihil remove                       # parse error: missing argument 'groupID'
```
