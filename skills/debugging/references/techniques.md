# Debugging techniques

Open this file at step 4 (testing a hypothesis) or step 5 (regression) of the procedure.

## Choose a technique

| Situation | Technique | Command or action |
|---|---|---|
| Error with a stack trace | Read top project frame, then callers | Open each `file:line` in the trace |
| Wrong value, no error | Print the value at each stage, bisect the data flow | Log input, mid-point, output; narrow to the stage where it turns wrong |
| Worked before, broken now | `git bisect` | `git bisect start; git bisect bad; git bisect good <sha>; git bisect run <cmd>` then `git bisect reset` |
| Only some inputs fail | Minimize the input | Halve the input until the smallest failing case remains |
| Fails only in one environment | Diff the environments | Compare versions, env var names, OS, locale, timezone, data |
| Intermittent | Find the nondeterminism | Look for timing, shared state, ordering, randomness, network; loop the test 20 times |
| Slow or hanging | Find where it waits | Stack dump of the hung process, check locks, network calls, unbounded loops |
| Memory growth | Find what retains objects | Heap snapshot or profiler for the runtime; look for caches, listeners, globals |
| Async or race | Make order explicit | Log with timestamps and ids; add a deterministic delay to expose the order |

## Hypothesis loop

1. Write the hypothesis as a falsifiable statement: "Value X is null at `file:line` because Y."
2. Choose the cheapest observation that would disprove it.
3. Run it. Record the result.
4. If disproved, write the next hypothesis from the new evidence. Do not stack guesses.
5. Stop when you can predict the output for a changed input and the prediction is right.

## Per-stack tools

| Stack | Run one test | Debugger / inspect | Verbose output |
|---|---|---|---|
| Node (npm/pnpm/yarn) | `npm test -- -t "name"` / `pnpm test -t "name"` / `yarn test -t "name"` | `node --inspect-brk file.js` | `NODE_DEBUG=http,net`, `DEBUG=*` |
| PHP / Laravel | `vendor/bin/phpunit --filter name` / `php artisan test --filter name` | Xdebug, `dump()`, `ray()` | `php artisan -v`, `storage/logs/laravel.log` |
| Python | `pytest path::test -x -vv` | `python -m pdb file.py`, `breakpoint()` | `python -X dev -W error`, `pytest -s` |
| Go | `go test -run Name -v ./pkg/...` | `dlv test`, `dlv debug` | `go test -race`, `GODEBUG=...` |
| Rust | `cargo test name -- --nocapture` | `rust-lldb`, `dbg!()` | `RUST_BACKTRACE=1` (or `full`), `RUST_LOG=debug` |
| .NET | `dotnet test --filter Name` | `dotnet-dump`, IDE debugger | `--logger "console;verbosity=detailed"` |

## Temporary instrumentation rules

- Tag every temporary line with a marker such as `DBG-TMP` so it can be grepped out.
- Log values with their names and types, not bare values.
- Never log secrets, tokens, or full request bodies with credentials.
- Before finishing run `scripts/find-debug-leftovers.sh` and `grep -rn "DBG-TMP" .`.

## Evidence standard

A root cause claim has three parts: the failing line, the actual value or state observed there, and the upstream place where that value was produced. Missing any part means the cause is unconfirmed.
