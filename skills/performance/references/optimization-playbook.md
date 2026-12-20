# Optimization playbook

Open this file at Procedure steps 4 to 7, after the hotspot is measured. Pick the first applicable lever from the order: remove, reduce, batch, cache, parallelize.

## Database
| Symptom | Fix | Check |
|---|---|---|
| N+1 queries | eager load (`with()`, `include`, `select_related`/`prefetch_related`, `JOIN`, `WHERE id IN (...)`) | query count per request drops to a constant |
| Seq scan with selective filter | index on filter and sort columns, composite index in query order (equality columns first, then range/sort) | `EXPLAIN` uses the index; rows examined falls |
| `SELECT *` / large rows | select needed columns only | payload and time drop |
| Unbounded result | pagination; keyset pagination (`WHERE id > :last ORDER BY id LIMIT n`) beats big `OFFSET` | |
| `COUNT(*)` on huge table on every request | cached or approximate count, or drop the total | |
| Function on indexed column (`WHERE lower(email)=`) | expression index or store normalized value | |
| Row-by-row writes | batch insert/update in one statement or transaction | |
Indexes: add through the project's migration tool; mention write cost and disk; avoid duplicates of existing indexes (list them first).

## CPU / algorithm
- Nested loops over two collections -> build a map/set from one (O(n*m) -> O(n+m)).
- Repeated sort/filter/regex compile inside a loop -> hoist outside.
- String concatenation in a loop -> builder/join.
- Repeated pure computation with same inputs -> memoize with bounded size.
- Serialization (JSON/YAML) in hot path -> reduce payload or use a faster format only if measured.

## I/O and network
- Independent awaits in sequence -> run concurrently (`Promise.all`, `asyncio.gather`, goroutines, `errgroup`) with a concurrency limit.
- Many small requests -> batch endpoint or DataLoader pattern.
- Large payloads -> compression, field selection, pagination, streaming.
- Reading a whole file into memory -> stream line by line / chunks.
- Missing timeouts and connection reuse -> keep-alive, connection pool sized to the DB limit.

## Caching (only with a written invalidation plan)
State in the change: key format, TTL, what invalidates it (write path, event, TTL expiry), maximum size, behavior on cache failure (fall back to source), stampede protection for hot keys (lock or stale-while-revalidate).
Never cache per-user data under a shared key. Never cache errors without a short TTL.
HTTP caching: `Cache-Control`, `ETag`, CDN for static assets with hashed file names.

## Frontend
- Bundle: code-split routes, lazy-load heavy components, replace large libraries (check with analyzer), tree-shake (named imports), remove unused dependencies.
- Rendering: avoid re-rendering lists (stable keys, memoize expensive components only when profiler shows cost), virtualize long lists, debounce input handlers.
- Images: modern formats (WebP/AVIF), correct dimensions, `loading="lazy"` below the fold, `width`/`height` set to avoid layout shift.
- Scripts: `defer`/`async`, move third-party scripts after load, preload critical font and hero image.
- Layout thrash: batch DOM reads then writes; avoid reading layout inside loops.
- Fonts: `font-display: swap`, subset.

## Memory
- Unbounded maps/arrays/caches -> size limit or LRU.
- Listeners, timers, subscriptions never released -> cleanup on teardown.
- Loading entire datasets -> stream or paginate.
- Holding large objects in closures longer than needed.

## Build and CI speed
- Cache dependency directory keyed by lockfile; parallelize independent jobs; incremental TypeScript (`incremental`), skip unchanged packages in monorepos, avoid rebuilding unchanged Docker layers (copy lockfile and install before copying source).

## After the change
- Re-run the identical measurement; report percent change.
- Run tests; compare outputs with the pre-change outputs for the measured scenario.
- Document tradeoffs: memory used, staleness window, extra write cost, added complexity.
- If gain is below noise or below target: revert and return to profiling.
