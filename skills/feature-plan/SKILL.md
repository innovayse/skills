---
name: feature-plan
description: Produce a concrete implementation plan for a feature or multi-file change before writing code. Use when a request is ambiguous, spans several files, or the user says "plan", "design", "how should we build". Not for explaining existing code (explain-code) or executing small edits.
---

# Feature plan

Deliver an ordered, verifiable plan grounded in the actual codebase, with scope, risks and acceptance criteria, ready for an engineer or agent to execute.

## Inputs to collect
- The request, who it is for, and what done looks like. Ask the user only for decisions that change the design (data model, public API, scope boundary, breaking changes). Batch all questions in one message.
- Run `git status --short`, `git log --oneline -10`, `ls`.
- Detect the stack and its test/lint/build commands: run `scripts/detect-stack.sh`. Read the README and any `SONIK.md`/`AGENTS.md`/contributing doc.
- Find similar existing features: run `scripts/map-touchpoints.sh <keyword>` (lists matching paths, content hits, tests, migrations, routes, UI, config) and read the closest one end to end.

## Procedure
1. Restate the goal in one sentence and list acceptance criteria as testable bullets (given/when/then).
2. Define scope: in scope, out of scope, and explicit non-goals.
3. Map the touchpoints (typical locations per stack: `references/stack-patterns.md`): read the entry points, routes, models, services, UI, config, and migrations the feature interacts with. Record each as `path: why it changes`.
4. Identify the pattern the codebase already uses for this kind of change and reuse it. List reusable helpers and components by path.
5. Design the change (walk `references/design-checklist.md` layer by layer): data model changes, interfaces and signatures, request/response shapes, state flow, error cases, permissions, and i18n or analytics needs.
6. If more than one viable approach exists → list at most three with trade-offs and pick one with a one-line reason. If the choice depends on user preference → ask.
7. Break the work into ordered steps. Each step: files touched, the change, and how to verify it. Each step must leave the project buildable.
8. List risks and unknowns: migrations on live data, backward compatibility, performance, security, third-party limits. Give a mitigation for each.
9. Define the test and rollout plan: tests to add, manual checks, feature flag or staged release, rollback method.
10. Check the plan: save it to a scratch file and run `scripts/check-plan-paths.py <plan-file>`; fix every MISSING path. Every acceptance criterion maps to at least one step; every step names real paths that exist or are explicitly marked "new".

## Bundled files
- `scripts/detect-stack.sh [dir]` - run during input collection. Read-only.
- `scripts/map-touchpoints.sh <keyword> [dir]` - run at input collection and step 3. Read-only.
- `scripts/check-plan-paths.py [plan-file] [--root dir]` - run at step 10. Exit 1 if a path is MISSING.
- `references/stack-patterns.md` - open at step 3.
- `references/design-checklist.md` - open at steps 5, 6 and 8 (layers, approach choice, step sizing, risk and acceptance formats).
- `assets/plan-template.md` - copy as the skeleton when the user wants the plan saved as a file.

## Verification
- Every file path in the plan was confirmed with `ls` or grep, or is marked "new".
- Every acceptance criterion is covered by a step and a verification.
- Open questions are listed, not silently assumed.

## Output
```
Goal: <one sentence>
Acceptance criteria:
- <testable item>
Scope: in: <...> | out: <...>
Approach: <chosen design and why>
Steps:
1. <title> - files: <paths> - verify: <command or check>
Risks: <risk -> mitigation>
Tests/rollout: <tests, flag, rollback>
Open questions: <list or "none">
```

## Rules
- MUST ground the plan in files you read; no invented paths, APIs, or libraries.
- MUST NOT write or modify code while planning, except when the user asks to proceed.
- NEVER expand scope beyond the stated request; list extras as follow-ups.
- NEVER hide uncertainty; mark unknowns as open questions.
- NEVER propose new dependencies without justification and an existing-alternative check.
- Keep steps small enough to review independently.

## Common mistakes
- Planning from the request text only → read the code first.
- Vague steps like "update backend" → name the file, function, and change.
- Ignoring migrations, permissions, or error states → cover them in step 5.
- Reinventing an existing helper → search before designing new code.
- Giant single step → split so each step is buildable and testable.
