# nihil — TODOs

## In Progress

---

## Backlog

- [ ] #009 Code signing and notarization guide

  - **Summary**: Document the steps to sign `nihil.app` with an Apple Developer ID certificate
    and submit it for notarization, so Gatekeeper allows it to run on machines where it wasn't
    built. Include the Makefile targets or scripts needed (`codesign`, `xcrun notarytool`).
  - **Why**: SPEC.md §Open questions "Code signing: Unsigned `.app` works locally. Distribution
    via Homebrew or direct download will require at minimum ad-hoc signing, ideally Apple
    Developer ID signing + notarization." Without this, downloaded binaries are quarantined
    and users see a "cannot be opened because the developer cannot be verified" dialog.
  - **Relevant files/concepts**: `Info.plist` (bundle ID used in signing identity),
    `Makefile` (add `sign` and `notarize` targets), Apple Developer ID certificate,
    `xcrun codesign`, `xcrun notarytool`, `docs/` (create `docs/distribution.md`).

- [ ] #010 Homebrew distribution (cask vs formula decision)
  - **Summary**: Publish nihil so users can install it with `brew install nihil` or
    `brew install --cask nihil`. A **cask** installs the `.app` bundle to `/Applications` and
    adds a PATH symlink — the right model for nihil. A **formula** compiles from source, which
    requires Xcode and is awkward for app bundles. Write the cask definition and document the
    release process (tag → GitHub Release with zipped `.app` → cask PR).
  - **Why**: SPEC.md §Goals "Distribute as a `.app` bundle with the inner binary symlinked into
    PATH" and SPEC.md §Open questions "Homebrew formula vs. cask: Binary with `.app` wrapper
    is more naturally a cask than a formula." Homebrew is the standard distribution channel for
    macOS CLI tools.
  - **Relevant files/concepts**: `Makefile` (`build`, `install` targets as reference for what
    the cask needs to replicate), SPEC.md §Build & Distribution "Release artifact",
    `docs/` (create `docs/distribution.md`), Homebrew Cask cookbook
    (`https://docs.brew.sh/Cask-Cookbook`), #009 (notarization is a prerequisite for cask
    distribution).
    

---

## Done

- [x] #012 Add `--say` for spoken announcements via `AVSpeechSynthesizer` ([plan](docs/plans/say-speech.md))
  - [x] #012a CLI parsing: `--say`, `--say-text`, `--voice`, `voices` subcommand
  - [x] #012b Speech protocol + mocks
  - [x] #012c Wire speech into AppDelegate
  - [x] #012d Edge cases (empty say-text, voice without say, speech failure exits 0)
  - [x] #012e System implementations (SystemSpeechSynthesizer, SystemVoiceLister)
  - [x] #012f Docs + finalize
- [x] #011 Open-source release files ([plan](docs/plans/open-source-release.md))
  - [x] #011a Add GPLv3 LICENSE file
  - [x] #011b Add CODE_OF_CONDUCT.md (Contributor Covenant v2.1)
  - [x] #011c Create assets/logo.svg pixel-art logo
  - [x] #011d Write CONTRIBUTING.md
  - [x] #011e Write README.md
- [x] #008 Implement `CallbackExecutor` action identifier routing ([plan](docs/plans/action-identifier-routing.md))
  - [x] #008a Write 10 TDD-red routing tests in `CallbackTests.swift`. Confirm `make test` fails.
  - [x] #008b Write 1 TDD-red type-storage test in `NotificationPosterTests.swift`. Confirm `make test` fails.
  - [x] #008c Add `UserInfoKey.actionTypeSuffix` constant to `Callback.swift`.
  - [x] #008d Update `NotificationPoster.post()` to store `.type` key. `#008b` test goes green.
  - [x] #008e Implement action-identifier routing in `CallbackExecutor.execute()`. `#008a` tests go green.
  - [x] #008f `make check && make lint && make test` — full suite green.
  - [x] #008g Update `docs/architecture.md`.
  - [x] #008h Mark #008 done in `TODOs.md`.
- [x] #007 Implement `CallbackExecutor.execute()` (open/execute/activate dispatch) ([plan](docs/plans/callback-executor.md))
  - [x] #007a Add two error-path tests to `CallbackTests.swift` (TDD-red)
  - [x] #007b Implement `CallbackExecutor.execute()` in `Callback.swift`
  - [x] #007c `make check && make lint && make test` — all 6 `CallbackTests` green
- [x] #006 Implement `AppDelegate.handleCLIOptions()` full flow (auth → post → exit) ([plan](docs/plans/app-delegate-exit-codes.md))
  - [x] #006a Extract `MockNotificationCenter` to shared file
  - [x] #006b Write `AppDelegateTests.swift` (unit tests for routing + exit codes)
  - [x] #006c Write `CLIBehaviorTests.swift` (E2E process-spawn tests)
  - [x] #006d Refactor `AppDelegate`: inject `poster:` + `exitHandler:`, fix exit codes
- [x] #000 Initialize the nihil project
  - [x] #000a Initialize git repository
  - [x] #000b Write SPEC.md
- [x] #001 Build project scaffolding ([plan](docs/plans/scaffolding.md))
  - [x] #001a Package.swift, Info.plist, .gitignore
  - [x] #001b Makefile with all targets
  - [x] #001c Lint/format configs (.swiftlint.yml, .swift-format)
  - [x] #001d CLAUDE.md, TODOs.md, docs/
  - [x] #001e NihilCore source stubs (NihilError, CLI, Action, Callback, NotificationPoster, AppDelegate, NotificationDelegate)
  - [x] #001f Unit and integration test stubs
- [x] #002 Implement CLI validation (mutual exclusion: `--remove`/`--list` vs `--message`) ([plan](docs/plans/cli-validation.md))
  - [x] #002a Create docs/plans/cli-validation.md
  - [x] #002b Add `NihilError.invalidOptions(String)` to `NihilError.swift`
  - [x] #002c Write failing tests in `CLIParsingTests.swift` (TDD-red)
  - [x] #002d Implement `validate()` + `validateMutualExclusion()` in `CLI.swift`; change `title` to `String?`
- [x] #003 Refactor CLI to subcommand-based design ([plan](docs/plans/cli-subcommands.md))
- [x] #004 Implement `NotificationPoster.post()`, `remove()`, `list()` ([plan](docs/plans/notification-engine.md))
  - [x] #004a Write `MockNotificationCenter` + failing unit tests (`NotificationPosterTests.swift`)
  - [x] #004b Implement `post()` — auth, content, sound, ignoreDnD, userInfo, group identifier
  - [x] #004c Implement `remove()` and `list()`
- [x] #005 Implement `NotificationAction.parse()` and `toUNAction()` ([plan](docs/plans/action-parsing.md))
  - [x] #005a `NotificationAction.identifier` + `parse()` in `Action.swift`
  - [x] #005b `toUNAction()` (non-throwing) in `Action.swift`
  - [x] #005c Failing tests for action wiring in `NotificationPosterTests.swift`
  - [x] #005d Update `NotificationPoster.post()` to wire actions
