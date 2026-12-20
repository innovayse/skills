---
name: explain-code
description: Explains how code, a function, module, flow, or whole project works, with file:line references, at the depth asked. Use when asked "what does this do", "how does X work", "walk me through", or for a codebase overview. Not for code-review, debugging, or write-docs.
---

# Explain Code

Deliver an accurate explanation of the requested code, grounded only in files you read, with `path:line` references.

## Inputs to collect
- Identify the target: file, symbol, route, command, or "the project". Resolve a symbol with `grep -rn "<name>" --include=* .` (or the repo search tool) before reading.
- Identify the depth: one-line summary, step-by-step flow, or architecture overview. If unstated, default to a short summary plus a step list.
- Identify the audience (new developer, reviewer, non-technical). Ask the user only if the audience changes the vocabulary level and cannot be inferred.
- For project overviews, run `scripts/project-overview.sh` (manifests, scripts, entry points, file counts, env var names), then read `README*` and the entry point it lists.

## Procedure
1. Read the target file fully. If it is over 500 lines, read the requested symbol plus its direct callers and callees.
2. Find the entry point of the flow (lookup table per target kind: `references/tracing-guide.md`): `main`, route handler, CLI command, exported function, event listener, or component mount.
3. Trace the flow in order: input, validation, processing, side effects, output. Open each referenced file; do not infer behavior from names alone.
4. Record for each step: file and line (`path:line`), what it does, what data it receives and returns.
5. List dependencies that shape behavior: config and env vars read, global or shared state, database tables, network calls, queues, caches, feature flags.
6. Note non-obvious behavior: side effects, mutation, implicit ordering, error swallowing, defaults, timing and async boundaries.
7. If a referenced piece is outside the repo (library, remote service) → name it and state only its documented role; do not describe its internals.
8. If a part is unclear after reading → mark it "not determinable from code read" and name the file you would need.
9. Match depth to the request (full templates, audience adjustments, diagram examples: `references/output-formats.md`):
   - "What does X do" → 1 short paragraph.
   - "How does X work" → numbered flow, 5-10 steps.
   - Project overview → purpose, directory map, entry points, main data flow, how to run it.
10. Add a small diagram (ASCII or Mermaid) only when 4+ components interact.

## Bundled files
- `scripts/project-overview.sh [dir]` - run for project overviews, before step 1. Read-only.
- `scripts/verify-refs.py [draft-file] [--root dir]` - run on the draft answer before sending. Exit 1 on broken references.
- `references/tracing-guide.md` - open at steps 2-3 for unfamiliar entry points, async flows, config, and the overview recipe.
- `references/output-formats.md` - open at step 9 and 10.

## Verification
- Save the draft to a scratch file and run `scripts/verify-refs.py <draft>`; it prints each cited line so you can compare it with the claim. Fix every BROKEN reference.
- Re-open every `path:line` you cite and confirm the line matches the claim: `sed -n '<line>p' <path>`.
- Confirm every symbol, file, and command mentioned exists: `ls <path>`, `grep -n "<symbol>" <path>`.
- Confirm the steps are in real execution order, not file order.
- If you state how to run it, run it or label it "not executed".

## Output
```
Summary: <1-2 sentences>

Flow:
1. <step> (path:line)
2. <step> (path:line)

Key details: <config, state, side effects, gotchas>
Not determined: <items or "none">
```

## Rules
- NEVER describe behavior you did not read in code or config.
- NEVER modify files while explaining.
- ALWAYS cite `path:line` for each concrete claim.
- ALWAYS state uncertainty explicitly instead of guessing.
- Do not paste large code blocks; quote at most 10 lines per snippet.
- Do not read or print secrets from `.env` or credential files; name the variable only.
- Do not critique or suggest changes unless asked; list them separately, labeled "Observations".

## Common mistakes
- Explaining from function names → open the body and trace calls.
- Stopping at the first layer → follow calls until data leaves the system (DB, HTTP, file).
- Ignoring config and env behavior → grep for `process.env`, `getenv`, `os.environ`, config loaders.
- Over-long answer to a simple question → match depth to the ask.
- Stale line numbers after viewing a different version → re-check lines against the current file.
