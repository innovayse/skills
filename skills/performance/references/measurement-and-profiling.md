# Measurement and profiling by stack

Open this file at Procedure steps 2 and 3. Use `scripts/bench.sh` for repeatable wall-time numbers.

## Measurement protocol
1. Fix the scenario: same command, same data size, same machine state, production build/flags.
2. Warm up once (JIT, caches, connections), then take at least 3 to 5 runs; report the median and spread: `scripts/bench.sh -n 5 -- <command>`.
3. Record: metric, value, unit, command, data size, date, commit (`git rev-parse --short HEAD`).
4. After the change, run the identical command. Improvement below the run-to-run spread is noise: revert.
5. For services, measure latency percentiles (p50, p95), not only the average.

## Wall-time and resource basics
- Whole command: `scripts/bench.sh -n 5 -- <cmd>`; memory and CPU: `/usr/bin/time -l <cmd>` (macOS) or `/usr/bin/time -v <cmd>` (Linux).
- HTTP endpoint: `scripts/bench.sh -n 10 -- curl -s -o /dev/null <local-url>`; `ab -n 200 -c 10 <url>` or `hey`/`wrk` if installed. Local or staging only.

## Profilers
| Stack | CPU / time | Memory | Notes |
|---|---|---|---|
| Node | `node --cpu-prof app.js`, open `.cpuprofile` in browser devtools; `clinic doctor` if installed | `node --heap-prof`, heap snapshot | use production env vars |
| Browser | DevTools Performance tab; Lighthouse; `web-vitals` | Memory tab heap snapshot | throttle CPU 4x and network for realistic numbers |
| PHP | Xdebug profiler, Blackfire, `php -d xdebug.mode=profile` | `memory_get_peak_usage()` | Laravel: query log or Debugbar for counts |
| Python | `python -m cProfile -o out.prof script.py`; `py-spy top --pid N` | `tracemalloc`, `memray` | view with `snakeviz` or `pstats` |
| Go | `go test -bench . -cpuprofile cpu.out`; `go tool pprof -top cpu.out` | `-memprofile mem.out`; `go test -bench . -benchmem` | `pprof` http endpoint for services |
| Rust | `cargo bench`, `cargo flamegraph` (release profile) | `valgrind --tool=massif`, `dhat` | never profile debug builds |
| Java | JFR (`-XX:+FlightRecorder`), async-profiler | heap dump with `jmap` | |
| .NET | `dotnet-trace`, `dotnet-counters` | `dotnet-gcdump` | |

## Database
- Count queries per request first (query log, ORM debug, `pg_stat_statements`). Many similar queries = N+1: run `scripts/find-n-plus-one.sh <path>` for candidates.
- Single slow query: `EXPLAIN ANALYZE <query>` (PostgreSQL), `EXPLAIN FORMAT=JSON` or `EXPLAIN ANALYZE` (MySQL 8), `EXPLAIN QUERY PLAN` (SQLite). Look for sequential scan on a large table, rows examined vs returned, sort or temp-file spill, nested loop on big inputs.
- Run EXPLAIN on production-like data volume; the planner picks different plans on tiny tables.
- Only run against a local or staging database, or with the user's approval.

## Frontend bundle and build
- Bundle size: `npx vite-bundle-visualizer`, `npx webpack-bundle-analyzer`, `npx source-map-explorer dist/*.js`, `npx next build` output table.
- Build time: run the build 3 times with a cold cache and a warm cache; compare like with like.
- Lighthouse: `npx lighthouse <url> --only-categories=performance --output=json` against a production build.

## Reading a profile
- Sort by self time, then by total time. Fix the top contributor only.
- A function with high total but low self time points to its callees.
- Many small equal slices (a flat profile) means the problem is structural: fewer calls, batching, caching.
- GC pressure or allocation spikes: look at allocations inside loops.
