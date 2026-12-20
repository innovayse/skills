---
name: write-docs
description: Writes or updates README files, API reference, usage guides, and code comments (JSDoc, PHPDoc, docstrings) verified against the real code. Use when asked to "document this", "write a README", "add docstrings", or "update the docs". Not for explain-code or release-changelog.
---

# Write Docs

Produce accurate, runnable documentation that matches the current code and fits the repo's existing doc style.

## Inputs to collect
- Identify the doc type: README, API reference, guide, or inline comments.
- Identify the reader: new user, contributor, or API consumer. Ask the user only if the type or reader cannot be inferred from the request or repo.
- Run `scripts/detect-doc-context.sh`: it lists existing docs, the package manager with install/run commands, manifest scripts, license, and `.env.example` variable names.
- Read config files for any configuration options not covered by `.env.example`.
- Run `git log --oneline -10` to see recent changes that docs may lag behind.

## Procedure
1. Read the code to document: public functions, routes, CLI commands, components, config keys.
2. If docs exist → edit them in place and keep their headings, tone, and format. If not → create the file at the conventional path.
3. README (skeleton: `assets/README-template.md`; per-type rules, API reference and guide formats: `references/doc-types.md`), in this order: name and one-sentence purpose, requirements, install, quick start, configuration (table of env vars with defaults), common tasks (dev, build, test, lint), project layout (only if non-obvious), contributing, license.
4. API reference: per endpoint or function give purpose, parameters (name, type, required, default), return value, errors, one short working example. Take parameters from code, not memory.
5. Inline comments (full per-language examples and linters: `references/comment-formats.md`): use the language format (JSDoc, PHPDoc, Python docstrings, Go doc comments, rustdoc). Document public API and non-obvious why; do not restate what the code says.
6. Detect the package manager from the lockfile (map of commands per lockfile: `references/doc-types.md`) (`pnpm-lock.yaml`, `yarn.lock`, `package-lock.json`, `composer.lock`, `poetry.lock`, `go.sum`, `Cargo.lock`) and write commands for that tool only.
7. Run each documented command (install, build, test, example) in a clean-as-possible way. If a command cannot run here → mark it in the report as "not executed".
8. If code and existing docs disagree → trust the code, fix the docs, list the discrepancy in the report.
9. Remove placeholders (`TODO`, `<your-...>`, `lorem`) unless they are genuine user-supplied values with a clear explanation.
10. Keep sentences short, use active voice, one idea per paragraph, code fences with a language tag.

## Bundled files
- `scripts/detect-doc-context.sh [dir]` - run first. Read-only.
- `scripts/check-docs.py <files-or-dirs>` - run at verification. Reports broken relative links, unlabeled code fences, placeholders, secret-like values. Exit 1 on problems.
- `references/doc-types.md` - open at steps 3, 4, 6.
- `references/comment-formats.md` - open at step 5.
- `assets/README-template.md` - copy when no README exists.

## Verification
- Run `scripts/check-docs.py` on every doc file you touched and fix each reported problem.
- Run every command and snippet you documented; compare output to what the doc claims.
- Run `grep -nE 'TODO|FIXME|lorem|xxx' <doc files>`; expect no unintended hits.
- Check relative links: `grep -oE '\]\(\.?/?[^)#]+' <doc> ` then `ls` each target.
- Run the repo's markdown or comment linter if configured (`markdownlint`, `eslint`, `phpcs`, `pydocstyle`).
- Run `git diff --stat` and confirm only doc files and comments changed.

## Output
```
Docs: <files created/updated>
Covered: <sections or symbols>
Verified: <commands run and result>
Not executed: <commands or "none">
Discrepancies fixed: <list or "none">
```

## Rules
- NEVER document behavior, flags, or endpoints that do not exist in the code.
- NEVER include real secrets, tokens, or internal hostnames; use `.env.example` names with dummy values.
- NEVER change program logic while adding comments.
- ALWAYS match the existing doc language, tone, and format.
- ALWAYS keep examples copy-paste runnable.
- Keep the diff minimal; do not reformat untouched sections.

## Common mistakes
- Documenting from memory → read the code and run the command.
- Using npm commands in a pnpm or yarn repo → detect the lockfile first.
- Comments that restate code → explain the reason, constraint, or edge case.
- Leaving outdated sections beside new ones → update or remove them.
- Copying a full config file with real values → list keys with placeholders.
