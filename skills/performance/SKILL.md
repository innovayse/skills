---
name: performance
description: Find and fix slowness in code, queries, pages, bundles or builds by measuring before and after. Use when something is slow, laggy, heavy, memory-hungry, or the user asks to optimize speed or size. Not for general cleanup (refactor) or SQL authoring (sql-query).
---

# Performance

Identify the real bottleneck with a measurement, fix it, and show a measured improvement against a target.

## Inputs to collect
- The slow action, current timing or size, and target. Ask the user only if the slow path is not identifiable from the repo.
- Detect the stack: `package.json`, `composer.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`.
- Find existing tooling: scripts named `bench`, `perf`, `analyze`, `build`; DB slow query log; profiler config.
- Run `git diff --stat` to see whether recent changes relate.

## Procedure
1. Write down the symptom, the metric (ms, MB, req/s, bundle KB, query count), and the target.
2. Create a repeatable measurement (`scripts/bench.sh -n 5 -- <command>` gives min/median/max; tool choices in `references/measurement-and-profiling.md`): a timed command, benchmark, profiler run, `EXPLAIN ANALYZE`, Lighthouse, or bundle analyzer. Run it 3 times and record the median as the baseline.
3. Profile to locate the hotspot (for suspected N+1 run `scripts/find-n-plus-one.sh <path>`, then confirm with a query count). Use the stack's profiler (`node --prof`/`--cpu-prof`, `py-spy`/`cProfile`, `go tool pprof`, `cargo flamegraph`, Xdebug/Blackfire, browser Performance tab).
4. Classify the hotspot:
   - Database → missing index, N+1, `SELECT *`, unbounded result, no pagination.
   - CPU → algorithm complexity, repeated computation, work inside loops.
   - I/O or network → serial calls that can be parallel, missing cache, large payloads.
   - Frontend → large bundle, unneeded re-renders, unoptimized images, blocking scripts, layout thrash.
   - Memory → retained references, unbounded caches, loading full files.
5. Change one thing at the hotspot only; open `references/optimization-playbook.md` for fixes per bottleneck type. Prefer in order: remove the work, reduce the work, batch it, cache it, parallelize it.
6. If adding a cache → define key, TTL, and invalidation in the same change.
7. If adding an index → write it through the project's migration mechanism and check write-cost impact.
8. Re-run the measurement from step 2 under the same conditions. If no improvement → revert the change and return to step 3.
9. Run the project's tests to confirm behavior is unchanged.

## Bundled files
- `scripts/bench.sh [-n runs] [-w warmup] -- <cmd>`: run at step 2 and again at step 8 with the identical command.
- `scripts/find-n-plus-one.sh [paths]`: run at step 3 for database suspicion; candidates only.
- `references/measurement-and-profiling.md`: open at steps 2 and 3; protocol, profilers by stack, EXPLAIN, bundle tools.
- `references/optimization-playbook.md`: open at steps 4 to 7; fixes by symptom, caching requirements, tradeoffs.

## Verification
- Before and after numbers from the same command, same data, median of 3 runs.
- Output or results are identical to before (tests pass; same response body).
- For queries: `EXPLAIN` shows the index used or fewer rows scanned.

## Output
```
Symptom: <action, metric>
Baseline: <number+unit>  Target: <number+unit>
Bottleneck: <file:line or query, evidence>
Change: <what was done>
After: <number+unit> (<percent change>)
Verified: <commands, tests>
Tradeoffs: <memory, staleness, write cost, or "none">
```

## Rules
- MUST measure before and after; no claimed gain without numbers.
- MUST profile before optimizing; no guessing the hotspot.
- NEVER change behavior or output to gain speed.
- NEVER add a cache without an invalidation plan.
- NEVER run load tests or profilers against production without asking.
- NEVER micro-optimize code outside the measured hotspot.
- Keep the diff minimal.

## Common mistakes
- Optimizing the first suspicious code → profile and fix the largest contributor.
- Measuring once on a cold start → warm up, then take the median of runs.
- Testing on tiny data → use production-sized data.
- Fixing an N+1 with a larger query that loads unused columns → select only needed columns.
- Reporting improvement from dev-mode builds → measure the production build.
