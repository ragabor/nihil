---
name: reflection
description: End-of-feature reflection. Compares what was implemented against the feature plan, flags deviations and scoping surprises, assesses adherence to the CLAUDE.md operating procedure, and proposes concrete learnings. Invoke manually at the end of every feature before committing.
---

Compare what was implemented in this session against the relevant feature plan in `docs/plans/`.

1. Read the feature plan that applies to this session (ask the user which one if unclear).
2. List each deviation from the plan — what differed and why it occurred.
3. Flag any `TODOs.md` subtasks that were harder or easier to scope than expected.
4. Summarise feedback the user gave during the session (corrections, direction changes, stated preferences).
5. Assess adherence to the agent operating procedure in `CLAUDE.md`:
   - Was the Interview step performed before planning?
   - Were tests written before implementation (TDD-red)?
   - Were `make check` and `make lint` run after each subtask?
   - Was the commit gate (all relevant tests green) respected?
6. Output exactly 3–5 concrete, actionable learnings as bullet points.
7. Propose any changes to `CLAUDE.md` or other repo files as **exact unified diffs** — not prose descriptions.
   Do NOT apply them. Present them for user approval only.
