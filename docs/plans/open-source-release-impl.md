# Open-Source Release Plan (#011)
<!-- Intended filename: open-source-release-impl.md -->

## Context

nihil's v0.1 foundation is complete (8 features, all tests green). Before publishing to GitHub, we need the "first impression" layer: a compelling README, visual identity, license, and contribution guidelines. The central pitch is that nihil is the **modern, agent-friendly notification CLI for macOS** — uniquely suited to hook into AI coding agents that need to reach the human.

An earlier plan exists at `docs/plans/open-source-release.md` with the overall vision. This plan refines it into concrete implementation steps.

---

## Files to create

| File | Description |
|------|-------------|
| `LICENSE` | GPLv3, no `.md` extension (GitHub convention) |
| `CODE_OF_CONDUCT.md` | Contributor Covenant v2.1 |
| `assets/logo.svg` | 32×32 pixel-art logo, monochrome |
| `CONTRIBUTING.md` | AI-era contribution guide |
| `README.md` | Main landing page |

No existing source files are modified.

---

## Implementation order & details

### Step 1: `LICENSE`

GPLv3 text. Year: 2026. Copyright: "nihil contributors".

### Step 2: `CODE_OF_CONDUCT.md`

Contributor Covenant v2.1, verbatim. Contact: `conduct@nihil.dev` (placeholder). Pure boilerplate.

### Step 3: `assets/logo.svg`

**Concept**: "The void that speaks" — a notification bubble dissolving into empty space.

- ViewBox: `0 0 256 256`, 32×32 grid of 8px cells
- Each "pixel": `<rect width="7" height="7">` with 1px implicit gap
- Palette: `#1a1a1a` background, `#e0e0e0` bright pixels, `#888` dim pixels
- Shape: rounded-rectangle notification badge, partially erased on right/bottom edges
- Outer ring: bright. Middle ring: dim. Center: void (background shows through)
- Pure `<rect>` elements only — no `<style>`, no JS (GitHub SVG sanitizer strips these)
- Dark monochrome only (works on both light/dark GitHub themes)

### Step 4: `CONTRIBUTING.md`

**Tone**: welcoming, transparent about AI-first development, a little playful.

Sections:
1. **Welcome** — "nihil was built with AI assistance from day one."
2. **The golden rule: credit your agent** — `Co-Authored-By:` trailer required on every commit naming the coding agent. If no agent, say so in the PR.
3. **Architecture changes need a paper trail** — Changes to NihilCore's public API, userInfo schema, or CLI interface require a `docs/plans/` file in the same PR.
4. **TDD is not optional** — Failing tests before implementation. `make test` must pass.
5. **AI transparency requirements** (the distinctive section):
   - **Model disclosure**: PR description includes a "Coding agent:" line
   - **Your AI must explain its own code**: If a reviewer asks "why?", you answer — go ask your agent
   - **No vibe-coded architecture**: Boilerplate is fine; state machines and protocol designs are not
   - **Context windows are not an excuse**: Feed it the docs and re-run
   - **No hallucinated APIs**: Every API call must reference a real, documented method
   - **Session logs encouraged**: Link agent transcripts in the PR if available
6. **Development setup** — `make deps && make build && make test`, link to `docs/build.md`
7. **Commit format** — Reference CLAUDE.md §8 template
8. **PR checklist** — Build, lint, tests, plan file if architectural, agent credited

### Step 5: `README.md`

**Target audiences** (in priority order): curious visitor → hook/agent user → power CLI user → contributor.

**Structure**:

```
<centered logo, 128px>
<h1>nihil</h1>
<tagline>macOS notification CLI — built for the age of AI agents.</tagline>
<badges: macOS 13+ | Swift 5.9 | GPLv3>
```

**Sections**:

1. **What is nihil?** — Two sentences. Built on `UNUserNotificationCenter`. Replaces `terminal-notifier`. Action buttons as key differentiator.

2. **Quick start** — Three copy-paste examples:
   ```sh
   nihil --message "Build complete" --title "CI"
   nihil --message "Deploy ready" --action "label=Deploy,type=execute,value=make deploy"
   echo "Tests passed" | nihil --title "CI"
   ```

3. **Claude Code hooks** (hero section) — Real `.claude/settings.json` snippets.

   **Important hook format detail**: Claude Code hooks receive input as JSON on stdin (with fields like `message`, `title`). To extract the message for nihil, pipe through `jq`:

   - **Notification hook** (relay Claude's notifications to macOS):
     ```json
     {
       "hooks": {
         "Notification": [
           {
             "hooks": [{
               "type": "command",
               "command": "jq -r '.message' | nihil --title 'Claude Code' --sound default"
             }]
           }
         ]
       }
     }
     ```

   - **PostToolUse hook** (notify when commands finish):
     ```json
     {
       "hooks": {
         "PostToolUse": [
           {
             "matcher": "Bash",
             "hooks": [{
               "type": "command",
               "command": "jq -r '.tool_input.command[:80]' | nihil --title 'Command finished'"
             }]
           }
         ]
       }
     }
     ```

   Framing: "nihil turns your AI agent into a respectful collaborator that tells you when it's done."

   **Note**: Action buttons are **not** shown in hooks examples. Button callbacks re-launch nihil independently — there's no mechanism for the hook to communicate the user's button choice back to Claude Code. Action buttons are shown in the CLI reference instead.

4. **Generic agent hooks** — Brief: any agent that runs shell commands can use nihil. One-liner pattern.

5. **CLI reference** — Collapsible `<details>` block with full flag table from SPEC.md, exit codes, subcommands, stdin behavior.

6. **Installation** —
   ```sh
   git clone https://github.com/ragabor/nihil.git && cd nihil
   make build && make install
   ```
   Requirements: macOS 13+, Xcode (not just CLT). Note Homebrew cask planned.

7. **Contributing** — One-liner link to CONTRIBUTING.md.

8. **License** — GPLv3 badge + one-liner.

---

## Subtasks for TODOs.md

```
- [ ] #011a Add GPLv3 LICENSE file                            ([plan](docs/plans/open-source-release.md))
- [ ] #011b Add CODE_OF_CONDUCT.md (Contributor Covenant)   ([plan](docs/plans/open-source-release.md))
- [ ] #011c Create assets/logo.svg pixel-art logo           ([plan](docs/plans/open-source-release.md))
- [ ] #011d Write CONTRIBUTING.md                            ([plan](docs/plans/open-source-release.md))
- [ ] #011e Write README.md                                  ([plan](docs/plans/open-source-release.md))
```

Order rationale: LICENSE and CODE_OF_CONDUCT are zero-dependency boilerplate. Logo before README (README references it). CONTRIBUTING before README (README links to it). README last.

---

## Verification

- [ ] README renders correctly on GitHub (logo SVG, code blocks, collapsible details)
- [ ] All three quick-start commands produce real notifications
- [ ] Claude Code hook JSON is valid and fires nihil correctly
- [ ] LICENSE is detected by GitHub as GPLv3 (community health checklist)
- [ ] CODE_OF_CONDUCT appears in GitHub's community health checklist
- [ ] Logo SVG renders at both 32px and 256px without artifacts
- [ ] `make build && make install` still passes (no existing files modified)

---

## Design decisions (resolved)

- **README tone**: Dry and understated. Minimal prose, let code examples speak. Professional with personality in the margins.
- **Hook examples**: Use `jq` inline (`jq -r '.message' | nihil ...`). Note jq as a soft dependency — no wrapper script.
- **GitHub URL**: `https://github.com/ragabor/nihil.git`
