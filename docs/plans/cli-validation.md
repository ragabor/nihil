# Plan: CLI Mutual-Exclusion Validation (#002)

## Goal
Reject combinations of `--remove`/`--list` with posting flags at parse time, with a typed `NihilError` so tests can pattern-match the error.

## Files to create/modify

| File | Change |
|---|---|
| `Sources/NihilCore/NihilError.swift` | Add `case invalidOptions(String)` |
| `Sources/NihilCore/CLI.swift` | Change `title: String = "Terminal"` → `title: String?`; add `validate()` + `validateMutualExclusion()` |
| `Tests/NihilCoreTests/CLIParsingTests.swift` | Update `testDefaultTitle_isTerminal`; add mutual-exclusion test cases |
| `TODOs.md` | Add subtasks #002a–d; move #002 to In Progress |

## Subtasks

- **#002a** Create this plan doc
- **#002b** Add `NihilError.invalidOptions(String)` to `NihilError.swift`
- **#002c** Write failing tests in `CLIParsingTests.swift` (TDD-red)
- **#002d** Implement `validate()` + `validateMutualExclusion()` in `CLI.swift`; change `title` to `String?`

## Key design decisions

- **Typed error**: `NihilError.invalidOptions(String)` so unit tests can assert the exact error case without parsing ArgumentParser's string output.
- **Two-method split**: `validate()` is called automatically by swift-argument-parser; `validateMutualExclusion()` is public so tests can call it directly for typed assertions.
- **title type change**: `title: String = "Terminal"` → `title: String?`. The `"Terminal"` default is applied downstream (in `NotificationPoster`/`AppDelegate`) via `opts.title ?? "Terminal"`. This allows detecting an explicit `--title` flag cleanly.
- **Exclusion scope**: all posting flags (`--message`, `--title`, `--subtitle`, `--sound`, `--group`, `--open`, `--execute`, `--activate`, `--action`, `--ignore-dnd`) are forbidden when `--remove` or `--list` is present. `--remove` + `--list` together is also invalid.
