# Refactoring catalog

Open this file at Procedure step 3 when planning, and again when a step feels risky. Each entry: trigger, steps, safety check. Every step ends with the fast check (typecheck or build, lint).

## Rename
- Trigger: name misleads or conflicts with the domain term.
- Steps: `scripts/find-usages.sh <old>` -> rename the declaration -> update code usages -> update string/config/route/template/docs mentions -> re-run `find-usages.sh <old>`; expect zero.
- Danger: reflection, serialized names, DB column names, API field names, i18n keys, CSS class names used from templates. Public or persisted names are breaking changes: stop and ask.

## Extract function / method
- Trigger: block with a comment explaining it, or the same block twice, or a function over about 40 lines.
- Steps: select a block with one clear purpose -> list variables it reads (parameters) and writes (return values) -> create function with those -> replace block with call -> check.
- Safety: no hidden writes to outer variables; keep evaluation order and early returns equivalent.
- If more than 3 to 4 parameters are needed, extract a smaller block or introduce a parameter object.

## Extract module / split file
- Trigger: file mixes responsibilities, or exceeds what the repo treats as normal size.
- Steps: move one cohesive group at a time -> re-export from the old path if other code imports it (remove the re-export only after updating importers and only if not public) -> check after each move.
- Danger: circular imports; check the import graph after the move (`madge`, `go list -deps`, language server).

## Inline
- Trigger: wrapper that only forwards, variable used once with an obvious expression.
- Steps: replace each call with the body -> delete the wrapper after grep shows zero references.

## Remove dead code
- Evidence required: zero usages from `find-usages.sh`, no dynamic lookup (string-built names, plugin registries, framework conventions like controllers, routes, event listeners, serializers, DI containers), not exported as public API, not referenced in config.
- Remove commented-out code too, if the repo has history to recover it.

## Replace duplication with a helper
- Trigger: three or more near-identical blocks (two is often coincidence).
- Steps: diff the copies and list the differences -> those become parameters -> create helper -> replace one copy, check -> replace the rest.
- Do not unify code that changes for different reasons; leave it duplicated.

## Flatten nesting (guard clauses)
- Trigger: nesting over 3 levels, else-after-return.
- Steps: invert the condition, return/continue early, keep the happy path at the left margin.
- Safety: preserve the order of side effects; `finally` and cleanup still run.

## Simplify conditionals
- Combine conditions with the same result; extract a named boolean for a complex test; replace a chain of equality checks with a lookup table or `switch`; replace flag arguments with two functions only if callers are all in scope.
- Safety: watch truthiness differences (`0`, `""`, `[]`, `null`) and short-circuit side effects.

## Replace magic values
- Name numbers and strings used in 2+ places; place the constant next to its owner. Keep the value identical.

## Move
- Move a function to the module that owns the data it uses (feature envy). Update imports; check the dependency direction still matches the repo's layering.

## Changes that are NOT refactoring (report, do not do)
- Fixing a bug or changing an edge-case result.
- Changing a public signature, response shape, DB schema, log format, CLI output.
- Upgrading dependencies, changing build config.
- Adding features, caching or performance work (use the performance skill).
- Reformatting untouched code.

## Step size rule
If a step touches more than about 5 files or you cannot explain it in one sentence, split it.
