# Contributing to nihil

## Welcome

nihil was built with AI assistance from day one. Every commit in this repo has a
`Co-Authored-By:` trailer naming the coding agent that helped write it. Contributions
from humans, AI, or human+AI teams are all welcome. We just ask for transparency.

## The golden rule: credit your agent

Every merged commit must include a `Co-Authored-By:` trailer naming the coding agent used:

```
Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
```

If no agent was used, say so in the PR description. There is no shame in writing code
by hand — we just want the record to be accurate.

## Architecture changes need a paper trail

Any change affecting one of the following requires a `docs/plans/<feature-name>.md` file
in the same PR:

- `NihilCore`'s public API surface
- The `userInfo` schema (keys stored in notification payloads)
- The CLI interface (new flags, changed defaults, new subcommands)

Follow the existing plan format: **Goal**, **Files to create/modify**, **Subtasks**,
**Open questions**. Look at any file in `docs/plans/` for examples.

## TDD is not optional

Write failing tests before implementation. PRs that add behavior without tests will be
asked to add them before merge. `make test` is the gate.

The cycle:

1. Write a test that describes the behavior you want.
2. Run `make test` — confirm it fails.
3. Implement the minimum code to make it pass.
4. Run `make check && make lint && make test` — confirm everything is green.

## AI transparency requirements

These are genuine expectations, not performance art.

**Model disclosure.** Your PR description must include a line like:

```
Coding agent: Claude Sonnet 4.6 via Claude Code
```

**Your AI must be able to explain its own code.** If a reviewer asks "why did the agent
write it this way?", you are expected to answer. Go ask your agent if you need to.

**No vibe-coded architecture.** You may vibe-code formatting, boilerplate, and
documentation. You may not vibe-code state machines, protocol designs, or callback
routing. If the agent wrote something structural, you should understand what it did
and why.

**Context windows are not an excuse.** "The AI didn't know about X" is not a valid
review response. Feed it the relevant docs and re-run. The `docs/` directory and
`CLAUDE.md` exist specifically to make this easy.

**No hallucinated APIs.** Every Apple framework call must reference a real, documented
method. If your agent invented `UNNotificationCenter.postImmediately()`, that's on you.

**Session logs encouraged.** If you saved a transcript of your agent session, link it
in the PR description. Future contributors will thank you.

## Development setup

```sh
make deps      # Install swiftlint + swift-format via Homebrew
make build     # Compile + assemble nihil.app bundle
make test      # Run unit tests
```

See [docs/build.md](docs/build.md) for the full reference.

## Commit format

Use imperative mood. Keep the subject line under 72 characters. Include the
`Co-Authored-By:` trailer.

```
<imperative-mood subject line>

<body: what changed and why, 1-3 short paragraphs>

Co-Authored-By: <Agent Name> <email>
```

If any tests are intentionally failing (TDD stubs for a future task), add a
`## Failing tests` section listing each test and the task that will make it green.

## Opening a PR

Before opening, verify:

- [ ] `make check` passes (type-check)
- [ ] `make lint` passes (SwiftLint, strict mode)
- [ ] `make test` passes (unit tests green)
- [ ] Plan file added in `docs/plans/` (if architectural change)
- [ ] Coding agent credited in PR description
- [ ] `Co-Authored-By:` trailer on every commit
