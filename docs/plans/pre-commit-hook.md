# Plan: pre-commit-hook.md

<!-- Intended filename: docs/plans/pre-commit-hook.md -->
<!-- Also covers Goal 2 (reflection skill) and Goal 3 (TODO audit). -->
<!-- Execution model: three parallel general-purpose subagents, one per goal. -->

---

## Execution model

Three `general-purpose` subagents launched in **parallel** in a single message.
All three goals touch disjoint files so there are no write conflicts.

| Agent | Goal | Files touched |
|---|---|---|
| Agent A | Pre-commit hook | `scripts/pre-commit`, `Makefile`, `docs/build.md`, `docs/plans/pre-commit-hook.md` |
| Agent B | Reflection skill | `.claude/commands/reflection.md` |
| Agent C | TODO audit | `TODOs.md` (read + possible moves to In Progress) |

---

## Agent A — Pre-commit hook

### What to build

1. **Create `scripts/pre-commit`** (bash, `chmod +x`):
   - Three checks in sequence: `swift build` → `swiftlint --strict` → swift-format per-file diff.
   - Format check: for each staged `.swift` file, run `swift-format format <file>` (stdout)
     and diff against the on-disk file. Collect failures, print them, exit 1 with `Run: make format`.
   - On all-pass: `echo "✓ All pre-commit checks passed"`.

2. **Add `make hooks` to `Makefile`**:
   ```makefile
   ## hooks: Install pre-commit hook into .git/hooks/.
   hooks:
       @chmod +x scripts/pre-commit
       @ln -sf "$(PWD)/scripts/pre-commit" .git/hooks/pre-commit
       @echo "✓ Installed pre-commit hook"
   ```

3. **Update `docs/build.md`**: add a "Git hooks" section explaining `make hooks` and that it
   must be run once after cloning.

4. **Rename plan file**: `docs/plans/misty-roaming-crown.md` → `docs/plans/pre-commit-hook.md`.

5. **Run `make hooks`** to install the symlink, then verify with `ls -la .git/hooks/pre-commit`.

6. **Run `make check && make lint`** to confirm the clean state before finishing.

### Script sketch

```bash
#!/usr/bin/env bash
set -euo pipefail

echo "pre-commit: swift build"
if ! swift build 2>&1; then
    echo "✗ Build failed — commit aborted"; exit 1
fi

echo "pre-commit: swiftlint --strict"
if ! swiftlint --strict; then
    echo "✗ SwiftLint failed — commit aborted"; exit 1
fi

echo "pre-commit: swift-format check"
STAGED=$(git diff --cached --name-only --diff-filter=ACM | grep '\.swift$' || true)
if [ -n "$STAGED" ]; then
    NEEDS_FORMAT=()
    while IFS= read -r f; do
        if ! swift-format format "$f" | diff --brief - "$f" > /dev/null 2>&1; then
            NEEDS_FORMAT+=("$f")
        fi
    done <<< "$STAGED"
    if [ ${#NEEDS_FORMAT[@]} -gt 0 ]; then
        printf '  needs formatting: %s\n' "${NEEDS_FORMAT[@]}"
        echo "✗ Format check failed — run: make format"; exit 1
    fi
fi

echo "✓ All pre-commit checks passed"
```

---

## Agent B — Reflection skill

**Create `.claude/commands/reflection.md`** with the following skill prompt:

```markdown
Compare what was implemented in this session against the relevant feature plan in `docs/plans/`.

1. Read the feature plan that applies to this session.
2. List each deviation from the plan (what differed and why).
3. Flag any TODOs.md subtasks that were harder or easier to scope than expected.
4. Summarise feedback the user gave during the session (corrections, direction changes, preferences).
5. Assess adherence to the agent operating procedure in CLAUDE.md:
   - Was the Interview step performed?
   - Were tests written before implementation?
   - Were `make check` and `make lint` run after each subtask?
   - Was the commit gate respected?
6. Output 3–5 concrete, actionable learnings as bullet points.
7. Propose any changes to CLAUDE.md or other repo files as exact unified diffs (not prose).
   Do not apply them — present them for user approval only.
```

No code changes required. Pure prompt file.

---

## Agent C — TODO audit

For each `[x]` subtask in `TODOs.md`:

1. Locate the implementation in `Sources/NihilCore/`.
2. Confirm it is non-stub: no `throw NihilError.notImplemented`, no empty body, no placeholder.
3. Grep for related `// TODO` / `// FIXME` comments in `Sources/` and `Tests/`.
4. If tests were called out in the plan, verify test functions exist in `Tests/NihilCoreTests/`.
5. If any check fails: move the subtask from `## Done` back to `## In Progress` with a
   parenthetical note explaining what is missing.

Agent C should **read all relevant source files** before making any edits to `TODOs.md`.
It should run `make test` at the end to confirm the test suite state.
