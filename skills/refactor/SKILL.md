---
name: refactor
description: Restructure code to improve clarity or reduce duplication while preserving behavior, in small verified steps. Use when the user says "refactor", "clean up", "simplify", "extract", "rename", or "split this file". Not for fixing bugs (debugging), speed work (performance) or reviewing (code-review).
---

# Refactor

Outcome: the requested code is restructured with identical external behavior, the checks that passed before still pass, and the diff is minimal and focused.

## Inputs to collect
- Target and goal: the files/functions and what "better" means (duplication, size, naming, structure).
- Baseline: `git status --short` (must be clean or understood), `git log --oneline -5`.
- Stack and checks: read `package.json` scripts, `composer.json`, `pyproject.toml`, `Makefile`, `go.mod`, `Cargo.toml` to find build, lint, typecheck and test commands.
- Usages: `grep -rn "<symbol>" --exclude-dir={node_modules,vendor,.git} .` for every symbol you will move, rename or change.
Ask the user only if the goal is vague enough that two reasonable results would differ, or if the change would alter a public API.

## Procedure
1. Run `scripts/detect-checks.sh` to list the check commands, then run the baseline (build, lint, typecheck, existing tests) and record results. If they already fail → report it; do not proceed without telling the user.
2. If the target has no coverage of its behavior → note the risk; verify by build plus running the app or a script that exercises it. Do not write or edit tests unless the user asks.
3. Read the target fully and all its callers (`scripts/find-usages.sh <symbol>` lists code, string and config references). Write a short plan using `references/refactoring-catalog.md`: ordered list of small steps, each independently safe.
4. Execute one step at a time. Allowed step types: rename, extract function/component/module, inline, move, remove dead code (confirmed unused by grep), replace duplication with a shared helper, flatten nesting with early returns, simplify conditionals.
5. After each step run the fast checks (typecheck or build, lint; per-stack commands in `references/safety-and-verification.md`). If a check fails → fix or revert that step before continuing (`git diff` to inspect; `git restore <file>` only for your own edits).
6. Update every usage of changed symbols, including imports, docs/comments referring to them, and config or route registrations.
7. Follow existing conventions: naming, file layout, formatting tool (run the repo's formatter on touched files only).
8. Do not mix in behavior changes, new features, dependency upgrades or unrelated formatting. If you spot a bug → report it, do not fix it inside the refactor.
9. If the public API must change → stop, list the breaking impact, and ask before proceeding.
10. Run the full check set again and compare to the baseline, then go through the post-refactor checklist in `references/safety-and-verification.md`.

## Bundled files
- `scripts/detect-checks.sh [dir]`: run at step 1; prints build, lint, typecheck, test commands. Read-only.
- `scripts/find-usages.sh <symbol> [paths]`: run before rename, move or delete, and again at Verification (expect zero old-name hits).
- `references/refactoring-catalog.md`: open at step 3; steps and dangers per refactoring type, list of non-refactoring changes.
- `references/safety-and-verification.md`: open at steps 1, 2, 5, 10; baseline, no-coverage comparison methods, revert rules, checklist.

## Verification
- Build, lint, typecheck and existing tests give the same or better results than baseline (same command, same output status).
- `grep` shows no remaining references to removed or old names.
- `git diff --stat` touches only files within the stated scope.
- If behavior is user-facing → run the app or the relevant command and confirm the same output as before.

## Output
```
Refactored: <scope>
Goal: <what improved>
Changes:
- <step> (<files>)
Behavior: unchanged (verified by: <commands>)
Baseline vs after: <check -> before/after>
Diff: <n> files, +<added> -<removed>
Spotted but not changed: <bugs/follow-ups or "none">
```

## Rules
- NEVER change behavior; refactor means identical outputs for identical inputs.
- NEVER skip the baseline run or report success without the after run.
- NEVER write, edit or delete tests unless the user asks; report failing tests instead.
- NEVER delete code without grep evidence it is unused (check dynamic usage: strings, reflection, config).
- NEVER perform sweeping rewrites; keep the diff minimal and reviewable.
- NEVER commit or push unless asked.
- Do not mention AI tools or vendors in code or comments.

## Common mistakes
- Big-bang rewrite in one step → split into steps with a check after each.
- Renaming without updating dynamic references (strings, routes, configs, templates) → grep for the name as text.
- Mixing a bug fix into the refactor → report it separately.
- Reformatting whole files → format only touched lines/files per repo tooling.
- Changing exported function signatures silently → treat as breaking, ask first.
- Claiming "no behavior change" without any check → run the baseline commands before and after.
