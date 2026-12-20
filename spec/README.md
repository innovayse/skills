# Skill format

A skill is a folder under `skills/` whose name is the skill's name.

```
skills/<name>/
├── SKILL.md          # required
├── references/       # optional: material read only when needed
├── scripts/          # optional: helper scripts the agent runs
└── assets/           # optional: templates the agent copies or fills in
```

## SKILL.md frontmatter

| Field | Required | Rule |
|-------|----------|------|
| `name` | yes | Lowercase letters, digits, single hyphens; equals the folder name |
| `description` | yes | 1-300 characters: what the skill does, `Use when ...`, and `Not for ...` when a sibling skill could be confused with it |
| `disable-model-invocation` | no | `true` = only the person can start the skill with `/name`; the agent never loads it on its own |
| `license` | no | A license other than the repository's, with `LICENSE.txt` in the folder |

## SKILL.md body

Sections, in this order:

1. `# Title` and one sentence: the outcome when the skill is done.
2. `## Inputs to collect`: what to read or run before acting; when to ask the person.
3. `## Procedure`: numbered, imperative steps with exact commands; branches as `If X → do Y`.
4. `## Bundled files` (when the skill has files): each file and when to open or run it.
5. `## Verification`: commands that prove success; required before reporting done.
6. `## Output`: the exact shape of the final report.
7. `## Rules`: hard MUST / NEVER constraints.
8. `## Common mistakes`: mistake → correct action.

Keep `SKILL.md` between 50 and 110 lines. Move long material into `references/`.

## Bundled files

- Every file in `references/`, `scripts/` and `assets/` is linked from `SKILL.md` by relative path, and every link resolves.
- Files are UTF-8 text.
- `references/*.md`: one topic per file.
- `scripts/*`: bash (`#!/usr/bin/env bash`, `set -euo pipefail`) or Python 3 standard library only; executable; print usage with `-h`; work on macOS and Linux; read-only unless the skill says otherwise; never push, delete or read secrets.
- `assets/*`: templates, named `*-template.*` or `*.template`.

## Writing for agents

- Imperative and specific: "Run `npm test`", not "consider running tests".
- Detect the stack from project files instead of assuming it.
- No names of AI vendors; project rule files are `SONIK.md` and `AGENTS.md`.

[`scripts/validate.py`](../scripts/validate.py) checks everything above that a script can check.
