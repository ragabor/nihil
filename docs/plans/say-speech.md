# say-speech.md — Spoken Announcements via AVSpeechSynthesizer (#012)

## Context

nihil notifications are visual-only today. For accessibility, hands-free workflows, and CI/deploy
pipelines where the operator isn't watching the screen, an audible spoken announcement is more
effective than a chime. `--sound` handles notification chimes; `--say` adds human-language speech
as a distinct, complementary channel. This implements TODO #012.

## Goal

Add `--say` and `--voice` options to `post`, and a `voices` subcommand, enabling nihil to speak
notification text aloud via `AVSpeechSynthesizer` concurrently with notification posting.

---

## Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| `--say` CLI model | `@Flag var say: Bool` + `@Option var sayText: String?` | ArgumentParser doesn't support optional-value options. Two declarations cleanly separate "enable speech" from "override text". |
| Speech-only mode | Not allowed | `--say` without `--message`/stdin is exit 1. nihil is a notification tool, not standalone TTS. |
| Voice listing | Protocol injection (`VoiceListerInterface`) | Consistent with existing DI patterns. Allows unit-testing format/output logic. |
| Speech timeout | 15 seconds | Generous for long utterances, fails faster than 30s in no-audio/CI environments. |
| AVFoundation import | Only in concrete `SystemSpeechSynthesizer`/`SystemVoiceLister` | Protocol + mock stay framework-free; avoids test runner issues (same pattern as `SystemNotificationCenter`). |

## CLI Surface

```sh
# Speech enabled — speaks the message body
nihil post --message "Deploy complete" --say

# Speech with override text
nihil post --message "Deploy complete" --say --say-text "Deployment finished successfully"

# Speech with voice selection
nihil post --message "Deploy complete" --say --voice Samantha

# List available voices
nihil voices

# Error cases
nihil --say                   # error: no message (exit 1)
nihil --say --say-text "hi"   # error: no message (exit 1)
nihil --message "hi" --voice Daniel  # --voice without --say: silently ignored
```

---

## Files to Create

### `Sources/NihilCore/Speech.swift`
- `VoiceInfo` struct: `name`, `language`, `quality`, `identifier` (all `String`, all `public`)
- `SpeechSynthesizerInterface` protocol:
  ```swift
  public protocol SpeechSynthesizerInterface {
      func speak(text: String, voice: String?) async throws
  }
  ```
- `VoiceListerInterface` protocol:
  ```swift
  public protocol VoiceListerInterface {
      func availableVoices() -> [VoiceInfo]
  }
  ```
- `SystemSpeechSynthesizer` class (`import AVFoundation`):
  - Wraps `AVSpeechSynthesizer` with `AVSpeechSynthesizerDelegate`
  - `speak()` creates `AVSpeechUtterance`, starts speaking, awaits `didFinish` via `CheckedContinuation`
  - Voice lookup: case-insensitive match on `AVSpeechSynthesisVoice.speechVoices()`, fallback to system default with stderr warning
  - 15-second timeout via `withThrowingTaskGroup` racing speech against `Task.sleep`
  - On timeout: cancel speech, log warning to stderr, return (don't throw — speech failure is non-fatal)
- `SystemVoiceLister` struct:
  - Maps `AVSpeechSynthesisVoice.speechVoices()` to `[VoiceInfo]`
  - Quality enum → string: `.default` → "Default", `.enhanced` → "Enhanced", `.premium` → "Premium"

### `Tests/NihilCoreTests/SpeechTests.swift`
- `MockSpeechSynthesizer`: records `(text, voice)` tuples, resolves immediately
- `MockVoiceLister`: returns stubbed `[VoiceInfo]`
- Tests for speech integration via AppDelegate (see subtask details)

## Files to Modify

### `Sources/NihilCore/CLI.swift`
- **PostOptions**: add `@Flag(name: .customLong("say")) var say: Bool = false`, `@Option(name: .customLong("say-text")) var sayText: String?`, `@Option var voice: String?`
- **NihilMode**: add `case voices`
- **parseMode()**: add `case "voices": return .voices` before the `default:` branch

### `Sources/NihilCore/AppDelegate.swift`
- **init**: add `speechSynthesizer: SpeechSynthesizerInterface` and `voiceLister: VoiceListerInterface` parameters (with system defaults)
- **handleMode(.post)**: after message validation, if `opts.say`:
  - Determine speech text: `opts.sayText ?? message`
  - If speech text is empty after trimming: skip speech (no-op)
  - Run `poster.post()` and `speechSynthesizer.speak()` concurrently via `async let`
  - Catch speech errors independently → log to stderr, don't change exit code
- **handleMode(.voices)**: call `voiceLister.availableVoices()`, print tab-separated table, `exitHandler(0)`
- **printVoices()**: new helper, format: `Name\tLanguage\tQuality\tIdentifier`

### `Sources/NihilCore/NihilError.swift`
- Add `case sayRequiresMessage` (for `--say` without `--message`/stdin)

### `Sources/nihil/main.swift`
- No changes needed — `parseMode()` already returns `NihilMode?`, and `AppDelegate` dispatches on it

### `Tests/NihilCoreTests/CLIParsingTests.swift`
- `--say` flag parses to `say == true`
- `--say-text "text"` parses to `sayText == "text"`
- `--voice "Samantha"` parses to `voice == "Samantha"`
- `parseMode(["voices"])` returns `.voices`
- Default values: `say == false`, `sayText == nil`, `voice == nil`

### `Tests/NihilCoreTests/AppDelegateTests.swift`
- Update `makeDelegate` helper to accept and inject `MockSpeechSynthesizer` + `MockVoiceLister`
- Test: `.post` with `say: true` calls `speechSynthesizer.speak(text: message, voice: nil)`
- Test: `.post` with `say: true, sayText: "override"` calls `speak(text: "override", ...)`
- Test: `.post` with `say: true, voice: "Samantha"` calls `speak(text: ..., voice: "Samantha")`
- Test: `.post` with `say: false` does not call `speak()`
- Test: `.post` with `say: true` but no message → `exitHandler(1)`
- Test: speech failure still exits 0 (notification succeeded)
- Test: `.voices` mode calls `voiceLister.availableVoices()` and exits 0

### `docs/architecture.md`
- Add "Speech synthesis" section documenting the protocol seam, concurrency model, timeout, and voice lookup

---

## Subtasks (TDD-first, ordered)

### #012a — CLI parsing: `--say`, `--say-text`, `--voice`, `voices` subcommand
1. Write failing tests in `CLIParsingTests.swift` for the new options and `parseMode(["voices"])`
2. Add fields to `PostOptions`, `.voices` to `NihilMode`, routing in `parseMode()`
3. `make check && make lint && make test`

### #012b — Speech protocol + mocks
1. Create `Speech.swift` with `SpeechSynthesizerInterface`, `VoiceListerInterface`, `VoiceInfo` (protocols + struct only, no system implementations yet)
2. Create `SpeechTests.swift` with `MockSpeechSynthesizer` and `MockVoiceLister`
3. Write failing AppDelegate tests: speech called on `--say`, not called without, correct text/voice passed
4. `make check && make lint && make test` (tests fail — AppDelegate doesn't accept speech yet)

### #012c — Wire speech into AppDelegate
1. Add `speechSynthesizer` and `voiceLister` parameters to `AppDelegate.init`
2. Wire `handleMode(.post)` to run speech concurrently with posting via `async let`
3. Wire `handleMode(.voices)` to print voice list
4. Add `sayRequiresMessage` error handling (exit 1 when `--say` but no message)
5. Update `makeDelegate` in `AppDelegateTests.swift` to inject mocks
6. All speech tests go green
7. `make check && make lint && make test`

### #012d — Edge cases
1. Tests for: empty `--say-text ""` is no-op, `--voice` without `--say` is ignored, speech failure exits 0
2. Implement edge case handling in `handleMode`
3. `make check && make lint && make test`

### #012e — System implementations
1. Implement `SystemSpeechSynthesizer` (AVSpeechSynthesizer + CheckedContinuation + 15s timeout)
2. Implement `SystemVoiceLister` (AVSpeechSynthesisVoice.speechVoices() → [VoiceInfo])
3. Wire as defaults in `AppDelegate.init` and test manually with `make build && nihil post --message "test" --say`

### #012f — Docs + finalize
1. Update `docs/architecture.md` with speech synthesis section
2. Mark subtasks done in `TODOs.md`
3. `make check && make lint && make test`
4. Run `/reflection` skill

---

## Verification

1. **Unit tests**: `make test` — all CLI parsing, AppDelegate dispatch, mock speech, edge case tests green
2. **Lint + type check**: `make check && make lint`
3. **Manual E2E**:
   - `make build`
   - `nihil post --message "Hello world" --say` → notification appears + "Hello world" spoken
   - `nihil post --message "Hello" --say --say-text "Goodbye"` → notification says "Hello", speech says "Goodbye"
   - `nihil post --message "Hello" --say --voice Samantha` → speaks in Samantha's voice
   - `nihil voices` → prints table of installed voices
   - `nihil --say` → error, exit 1
   - `nihil post --message "test"` → notification only, no speech (backward compatible)
   - `nihil post --message "test" --voice Daniel` → notification only, `--voice` silently ignored

---

## Key Files Reference

| File | Role |
|------|------|
| `Sources/NihilCore/CLI.swift` | PostOptions, NihilMode, parseMode() |
| `Sources/NihilCore/AppDelegate.swift` | Mode dispatch, exit sequencing, concurrency |
| `Sources/NihilCore/Speech.swift` | **New** — protocols + system implementations |
| `Sources/NihilCore/NihilError.swift` | Error enum |
| `Sources/NihilCore/Callback.swift` | Pattern reference for protocol injection |
| `Tests/NihilCoreTests/CLIParsingTests.swift` | CLI parsing tests |
| `Tests/NihilCoreTests/AppDelegateTests.swift` | AppDelegate dispatch tests |
| `Tests/NihilCoreTests/SpeechTests.swift` | **New** — mock + speech integration tests |
