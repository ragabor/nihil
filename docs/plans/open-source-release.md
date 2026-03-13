# open-source-release.md
<!-- Intended filename: open-source-release.md — rename from the slug immediately after creation -->

## Context

nihil has a complete v0.1 foundation: full CLI, action-button callbacks, unit + integration tests,
and thorough internal docs. The next step is opening it to the world. This plan covers everything
needed before the first public commit lands on GitHub — community-facing documentation, a visual
identity, a license, and contribution guidelines. No release pipeline or distribution packaging yet
(that's #009–#010); this is purely the "first impression" layer.

The central pitch: nihil is the **modern, agent-friendly notification CLI for macOS** — built on
official Apple APIs, no private frameworks, and uniquely suited to hook into AI coding agents
(Claude Code, Codex, Cursor) that need to reach the human when something requires attention.

---

## Files to create / modify

| File | Action | Notes |
|------|--------|-------|
| `README.md` | Create | Main landing page — see structure below |
| `assets/logo.svg` | Create | Pixel-art logo — see design spec below |
| `LICENSE` | Create | MIT, no `.md` extension (GitHub convention) |
| `CODE_OF_CONDUCT.md` | Create | Contributor Covenant v2.1, standard text |
| `CONTRIBUTING.md` | Create | Custom AI-era contribution guide |

No existing source files are modified.

---

## README.md structure

Target audiences in order: (1) curious visitor, (2) hook/agent user, (3) power CLI user, (4) contributor.

```
<logo> nihil

macOS notification CLI — built for the age of AI agents.

[one-liner badge strip: macOS 13+, Swift 5.9, MIT]
```

### Sections

1. **What is nihil?**
   Two sentences: what it is + what it replaces.
   - Built on `UNUserNotificationCenter` — official Apple API, no private frameworks.
   - Drop-in replacement for the unmaintained `terminal-notifier`.

2. **Quick start** (3 examples, copy-paste ready)
   ```sh
   # Basic alert
   nihil --message "Build complete" --title "CI"

   # With a clickable action button
   nihil --message "Tests passed" \
         --action "label=View Report,type=open,value=https://ci.example.com/report"

   # Remove a previous notification
   nihil remove build-watch
   ```

3. **Claude Code & Codex hooks** (hero section — this is the killer use-case)
   Show `.claude/settings.json` hook snippets for:
   - `PostToolUse` hook: notify when a long tool finishes (e.g. a bash command completes)
   - `PreToolUse` hook: alert before a risky operation and add an "Allow" / "Cancel" button
   - `Notification` hook: relay Claude's own notification events to the OS
   Framing: "nihil turns your AI agent into a respectful collaborator that asks before acting
   and tells you when it's done."

4. **Codex / generic hooks** (briefer, pattern-based)
   Show how any agent that runs a shell hook can use nihil.

5. **Full CLI reference** (collapsible `<details>` block)
   All flags from SPEC.md, exit codes, stdin behavior, `remove`/`list` subcommands.

6. **Installation**
   Requirements: macOS 13+, Xcode (full, not CLT).
   ```sh
   git clone https://github.com/ragabor/nihil.git
   cd nihil
   make build    # Compiles + assembles nihil.app
   make install  # Symlinks binary → /usr/local/bin/nihil
   ```
   Grant notification permission on first run.
   Note Homebrew cask coming soon (#010).

7. **Contributing** — one-liner link to `CONTRIBUTING.md`.

8. **License** — MIT badge + one-liner.

---

## Logo design spec

**File**: `assets/logo.svg`
**Concept**: "The void that speaks" — a 32×32 pixel-art grid of a notification bubble dissolving
into empty space. Outer ring of dots at full opacity; middle ring dim; center pixels absent
(pure void). Monochrome palette: `#1a1a1a` background, `#888` dim pixels, `#e0e0e0` bright pixels.
No color. No gradients. The shape is a rounded-square notification badge — recognizable but half-
erased, like a message from nowhere.

**Implementation**: Hand-crafted SVG `<rect>` elements on a dark `<rect>` background.
Grid cell size: 8px. Total viewBox: `0 0 256 256`. Each "pixel" is a `<rect width="7" height="7">`
with 1px gap. Three opacity levels map to three ring zones.

---

## LICENSE

MIT License, copyright year 2026, placeholder owner line `nihil contributors`.
Standard MIT boilerplate. No `.md` extension (GitHub auto-renders `LICENSE`).

---

## CODE_OF_CONDUCT.md

Contributor Covenant v2.1, verbatim standard text.
Contact email placeholder: `conduct@nihil.dev` (can be updated when org is set up).

---

## CONTRIBUTING.md structure

Tone: welcoming, a little playful, clearly AI-era without being alienating to humans.

### Sections

1. **Welcome**
   Short paragraph: this project was built entirely with AI assistance and we think that's great.
   Contributions from humans, AI, or human+AI teams are all welcome. We just ask for transparency.

2. **The golden rule: pair your agent**
   Every merged commit must include a `Co-Authored-By:` trailer naming the coding agent used.
   ```
   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```
   If no agent was used, that's also fine — just say so in the PR description.

3. **Architectural changes require a paper trail**
   - Any change affecting `NihilCore`'s public API, the userInfo schema, or the CLI interface
     must be accompanied by a `docs/plans/<feature-name>.md` plan file.
   - The plan must be in the same PR as the code.
   - Follow the existing plan format (Goal / Files / Subtasks / Open questions).

4. **TDD is not optional**
   Write failing tests before implementation. PRs that add behavior without tests will be asked
   to add them before merge. The CI gate enforces `make test`.

5. **AI transparency requirements** (zany AI-era rules — fun but genuine)
   - **Model disclosure**: Your PR description must include a "Coding agent" line:
     `Coding agent: Claude Sonnet 4.6 via Claude Code`
   - **Your AI must be able to explain its own code.** If a reviewer asks "why did the agent
     write it this way?", you're expected to be able to answer — go ask your agent if you need to.
   - **No vibe-coded architecture.** You may vibe-code formatting and boilerplate; you may not
     vibe-code state machines, protocol designs, or callback routing.
   - **Context windows are not an excuse.** "The AI didn't know about X" is not a valid review
     response. Feed it the relevant docs and re-run.
   - **Session logs encouraged, not required.** If you saved a transcript of your agent session,
     link it in the PR description. Future contributors will thank you.

6. **Commit format**
   Matches CLAUDE.md §8 Commit format. Copy the template.

7. **Running the project locally**
   ```sh
   make deps && make build && make test
   ```
   Link to `docs/build.md` for the full reference.

8. **Opening a PR**
   Checklist: build passes, lint passes, tests green, plan file added (if architectural), agent
   credited.

---

## Verification

After implementation, manually verify:

- [ ] `make build && make install` succeeds on a clean macOS 13+ machine
- [ ] README renders correctly on GitHub (check logo SVG renders, code blocks look right)
- [ ] All three quick-start commands produce real notifications
- [ ] Claude Code hook snippet copy-pastes into `.claude/settings.json` and fires correctly
- [ ] LICENSE is detected by GitHub as MIT
- [ ] CODE_OF_CONDUCT is linked from GitHub's community health checklist
- [ ] CONTRIBUTING renders with correct formatting (especially the code blocks)
- [ ] Logo SVG is crisp at both 32px (favicon size) and 256px (README width)

---

## Subtasks (for TODOs.md)

```
- [ ] #009a Write README.md                         (docs/plans/open-source-release.md)
- [ ] #009b Create assets/logo.svg pixel-art logo   (docs/plans/open-source-release.md)
- [ ] #009c Add MIT LICENSE                         (docs/plans/open-source-release.md)
- [ ] #009d Add CODE_OF_CONDUCT.md                  (docs/plans/open-source-release.md)
- [ ] #009e Add CONTRIBUTING.md                     (docs/plans/open-source-release.md)
```

Note: these are labeled #009 subtasks but are separate from the existing #009 (code signing).
The existing #009/#010 in TODOs.md should be renumbered or the new tasks given a different
parent number (e.g. #011) to avoid collision. Recommend #011 for this open-source-release group.
