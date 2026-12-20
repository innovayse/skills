# Major upgrade playbook

Open this file at Procedure steps 3, 4, 7 of SKILL.md whenever a major version bump, a framework core bump, or a runtime minimum change is involved.

## Per-major workflow
1. Record baseline: build, type check, lint, tests all green (or list the pre-existing failures).
2. Find the target version and its notes: `npm view <pkg> versions --json | tail`, `npm view <pkg> homepage repository.url`; for PHP/Python read the package's UPGRADE.md, CHANGELOG or GitHub releases.
3. Extract breaking changes into a list. For each, run a grep that proves whether this codebase uses the affected API, for example `grep -rn "oldFunctionName" src`. Keep only the entries that hit.
4. Check peers and engines: `npm info <pkg>@<ver> peerDependencies engines`. Required companions go in the same step.
5. Check for a codemod (`npx <pkg>-codemod`, `rector`, `pyupgrade`, `go fix`, `cargo fix --edition`). Run it on a clean tree and review the diff.
6. Upgrade, then run: install, build, type check, lint, tests.
7. Fix failures with the smallest edit that matches the documented migration; do not refactor unrelated code.
8. If the same error remains after two targeted attempts, or the fix spans many files with unclear intent, revert the group and report it as blocked with the exact error.

## Order of operations for a mixed upgrade
1. Security patches (any level).
2. Patch and minor of everything else, together.
3. Dev tooling majors (linters, formatters, test runners), one at a time.
4. Library majors, one at a time, leaf libraries first.
5. Framework core with its companions as one group.
6. Runtime or language version bump last, after dependencies support it.

## Known companion groups
| Core | Upgrade together |
|---|---|
| react | react-dom, @types/react, @types/react-dom, testing-library |
| next | react, react-dom, eslint-config-next |
| vue | vue-router, pinia, @vitejs/plugin-vue, vue-tsc |
| eslint | its plugins, parser, shared configs, typescript-eslint |
| typescript | @types/* that require it, ts-node, typescript-eslint |
| vite | plugins, vitest |
| jest | ts-jest, babel-jest, @types/jest, jest-environment-* |
| laravel/framework | laravel/* first-party packages, php constraint, phpunit |
| symfony/* | all symfony components to the same minor |
| django | djangorestframework, django-* extensions |
| sqlalchemy | alembic, drivers |
| prisma | @prisma/client |

## Risk triage
| Signal | Risk | Handling |
|---|---|---|
| Patch, changelog fixes only | low | batch |
| Minor, adds features, deprecations noted | low-medium | batch, read deprecations |
| Major, API removed that you grep as used | high | isolate, fix, test |
| Major, changes default behavior (serialization, module format ESM/CJS, strictness) | high | read notes, add checks on affected paths |
| Package unmaintained or archived | structural | report, propose replacement, do not swap silently |
| Runtime minimum raised | cross-cutting | update CI matrix, engines, Dockerfile base, docs; tell the user |

## Lockfile and runtime hygiene
- Commit the lockfile with the manifest in the same change; never hand-edit it.
- After the run, `git diff --stat` should show manifests, lockfiles, and code fixes only. Unexpected files mean something else ran (formatter, postinstall).
- If the lockfile churns heavily on a patch bump, the lockfile version or manager version differs from the team's; check `packageManager` field or `.tool-versions` before proceeding.
- When engines change, update: `engines`, `.nvmrc`/`.node-version`, CI `node-version`/`php-version`/`python-version`, Dockerfile `FROM` tag, README prerequisites.

## Common blockers
| Symptom | Cause | Move |
|---|---|---|
| ERESOLVE peer conflict | companion not yet on the new range | upgrade the companion, or hold the major; do not use `--force` or `--legacy-peer-deps` without telling the user |
| Types break after bump | `@types/*` mismatch | align versions of types and runtime package |
| Tests fail only on timing/snapshots | upstream output changed | verify the new output is correct before updating; never blanket-update snapshots |
| Build passes, runtime fails | ESM/CJS or polyfill change | run the app and one real flow, not just the build |
| composer conflict | platform php constraint | `composer why-not`, upgrade the blocking package first |

## Report format for blocked items
```
Blocked: <pkg old -> new>
Command: <what was run>
Error: <first relevant lines>
Breaking change involved: <link or note>
Proposed next step: <specific>
```
