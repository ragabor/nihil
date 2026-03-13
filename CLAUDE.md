# nihil — Agent Guide

**nihil** is a macOS notification CLI built in Swift using `UNUserNotificationCenter`.
It is intended as a clean, open-source replacement for `terminal-notifier`.

- Specification: [SPEC.md](SPEC.md)
- Task tracking: [TODOs.md](TODOs.md)
- Architecture deep-dive: [docs/architecture.md](docs/architecture.md)
- Build & tooling: [docs/build.md](docs/build.md)

---

## Repository layout

```
nihil/
├── Sources/
│   ├── nihil/          # Executable target — main.swift only
│   └── NihilCore/      # Library target — all real logic (testable)
├── Tests/
│   ├── NihilCoreTests/        # Unit tests (fast, no app bundle needed)
│   └── NihilIntegrationTests/ # Integration tests (requires notification permission)
├── docs/
│   ├── architecture.md  # Key design decisions
│   ├── build.md         # Tooling reference
│   └── plans/           # Per-feature implementation plans
├── Package.swift
├── Info.plist           # App bundle config (LSUIElement, bundle ID)
├── Makefile
├── .swiftlint.yml
└── .swift-format
```

**Critical**: All logic lives in `NihilCore` (library), not in `Sources/nihil/` (executable).
SPM cannot `@testable import` executables, so the split is mandatory. See [docs/architecture.md](docs/architecture.md).

---

## Development commands

| Command | What it does |
|---|---|
| `make deps` | Install `swiftlint` + `swift-format` via Homebrew |
| `make resolve` | Download SPM dependencies |
| `make check` | Type-check (debug build) |
| `make build` | Release build + assemble `nihil.app` bundle |
| `make lint` | SwiftLint in strict mode (warnings = errors) |
| `make format` | Auto-format all Swift files |
| `make test` | Unit tests only (`NihilCoreTests`) |
| `make test-integration` | Integration tests (`NihilIntegrationTests`) |
| `make install` | Symlink binary → `/usr/local/bin/nihil` |
| `make clean` | Remove `.build/` and `nihil.app` |

Run `make lint` and `make check` before declaring any task complete.

---

## Agent operating procedure

Follow these steps for every non-trivial feature or bug fix.

### 1. Research
- Read [SPEC.md](SPEC.md) for the feature contract.
- Read any relevant `docs/` files for prior decisions.
- Read the source files you plan to modify.
- Read existing tests to understand patterns.

### 2. Interview
Before writing any plan, ask the user about:
- Key design decisions with real trade-offs (not hypothetical ones).
- Any critical ambiguities in the spec.
- Risks or constraints that could affect the approach.
- How they want the feature tested.

Keep it to ≤4 targeted questions. Use `AskUserQuestion`.

### 3. Plan
- Create `docs/plans/<feature-name>.md` **before writing any code**.
- **Immediately after creation**, rename the file to the semantic name declared on its first line. Do not defer this — a stale random slug is never cleaned up.
- The filename must be **semantically meaningful** — e.g. `notification-poster.md`, not a
  generated slug like `bubbly-whistling-nova.md`. Declare the intended filename in the first
  line of the plan so it can be renamed immediately if the tool created a random name.
- Plan format:
  - **Goal**: one sentence
  - **Files to create/modify**: explicit list with line-level notes
  - **Subtasks**: ordered steps, UI → logic → data → tests
  - **Open questions**: anything uncertain
- Show the plan to the user and ask for feedback before proceeding.

### 4. Create TODOs
- Once the plan is approved, add subtasks to [TODOs.md](TODOs.md).
- Format: `- [ ] #NNN<letter> Description ([plan](docs/plans/<name>.md))`
- Move the parent task to `## In Progress`.

### 5. Write failing tests first
- Write tests that express the desired behaviour.
- Confirm they fail (`make test` or `make test-integration`).
- **Do not move to implementation until tests are red.**

### 6. Implement incrementally
- Work through subtasks one at a time.
- After each subtask: `make check` → `make lint` → `make test`.
- Do not skip ahead. Keep the test suite as green as possible.

### 7. Reflect and record
- Append lessons to the **Learnings** section below.
- Update or create `docs/<topic>.md` for any significant architectural insight.
- Mark subtasks done in [TODOs.md](TODOs.md).

### 8. Commit
Run the full test suite one final time before committing:

```sh
make check && make lint && make test
```

**Commit gate**: you may only commit once every test that is _relevant to this feature_ is
green. Relevant means: tests you wrote or modified for this task, plus any pre-existing tests
that could plausibly be broken by your changes.

**When failing tests exist**: a commit is still permitted if — and only if — the failing tests
are _intentional TDD stubs_ for a future task (i.e., they were already failing before you
started, and your changes did not cause them to fail). In that case the commit description
**must** include a `## Failing tests` section that:
- Lists each failing test by name.
- States the task number (e.g. `#003`) whose implementation will make it green.
- Gives a one-line explanation of *why* it cannot pass yet (e.g. "method throws
  `NihilError.notImplemented` — not yet implemented").

Commit message format:

```
<imperative-mood subject line, ≤72 chars>

<body: what changed and why, 1–3 short paragraphs>

## Failing tests
- `SuiteName/testFoo` — blocked on #NNN (<reason>)
- `SuiteName/testBar` — blocked on #NNN (<reason>)

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
```

Omit the `## Failing tests` section entirely when all tests pass.

---

## Planning conventions

- Plans live at `docs/plans/<feature-name>.md`.
- One plan per feature or significant refactor.
- Reference plans from TODOs.md: `([plan](docs/plans/foo.md))`.
- Plans are **never deleted** — they form the project history.
- If a plan is superseded, add a note at the top pointing to the new plan.

---

## Documentation conventions

- `docs/` is the living truth. `SPEC.md` is the original intent.
- When an implementation decision diverges from `SPEC.md`, record it in `docs/` — do not edit `SPEC.md`.
- Keep each `docs/` file focused on one topic. Cross-link liberally.
- Update docs in the same commit as the code change that motivated it.

---

## Code conventions

- All types in `NihilCore` that cross module boundaries must be `public`.
- Use `throw NihilError.notImplemented` for stubs — never `fatalError`.
- Inject dependencies via protocols (`NotificationCenterInterface`, `WorkspaceInterface`, etc.) to keep units testable.
- `UNUserNotificationCenterDelegate` methods must be `nonisolated` (called from arbitrary queues).
- `AppDelegate` is `@MainActor`; hop back with `Task { @MainActor in ... }` when needed.
- Callback data survives app termination via `UNNotificationContent.userInfo` (see `CallbackExecutor.UserInfoKey`).

---

## Learnings

> Append entries here after each session. Format: `- **<date>**: <lesson>`.

- **2026-03-08**: `XCTest` is not part of Command Line Tools — it requires a full Xcode install. `swift build` works with CLT only; `swift test` needs Xcode selected via `xcode-select`. Always verify Xcode is present before declaring the test harness complete. The Makefile `test` target now guards against this with an explicit check.
- **2026-03-08**: `ParsableArguments.init()` is required by protocol but properties are unreadable on a raw-initialized instance — the property wrappers are uninitialised until `parse()` runs. Always use `CLIOptions.parse([])` to construct a default instance in tests. Never use `CLIOptions()` directly to read property values.
- **2026-03-08**: `UNUserNotificationCenter.current()` crashes with `bundleProxyForCurrentProcess is nil` when called outside an app bundle context (e.g. from a `swift test` runner). Make system wrappers lazy — compute `.current()` in a property getter, not at `init` time. Keep direct `UNUserNotificationCenter` calls out of `setUp`/`tearDown`; route them through the injectable protocol instead.
- **2026-03-09**: Plan Mode may generate a random slug as the plan filename (e.g. `bubbly-whistling-nova.md`). Always rename plan files to a semantically meaningful name (e.g. `notification-poster.md`) immediately after creation. The intended filename should be declared inside the plan so it is easy to identify.
- **2026-03-09**: `swift build -c release` ad-hoc signs the binary with `Identifier=<executable-name>` (e.g. `nihil`), not the bundle ID from `Info.plist`. After assembling the `.app` bundle, always re-sign with `codesign --force --deep --sign - nihil.app` so the identifier becomes `com.nihil.nihil` and the plist is sealed in. Without this, `UNUserNotificationCenter.requestAuthorization` throws `UNErrorDomain Code=1` because macOS resolves notification permissions against the code-signature identifier, not the on-disk plist.
- **2026-03-12**: `URL(string:)` on macOS 14+ is lenient: spaces are percent-encoded to `%20` and null bytes to `%00`, so neither makes the initialiser return `nil`. When testing a "skip invalid URL" guard, use a control character in the host position (e.g. `"http://\u{0001}.example.com"`) which `URL(string:)` reliably rejects. Similarly, a no-op stub makes `XCTAssertTrue(collection.isEmpty)` pass vacuously — always pair a guard test with a positive test that asserts non-empty on valid input so the stub cannot satisfy both.
