# Tracing guide

Open this file at step 2-3 when the entry point is not obvious or the flow crosses several files, layers, or processes.

## Find the entry point by kind

| Target kind | Where to start | Search |
|---|---|---|
| HTTP endpoint | Router registration, then handler | `grep -rn "<path-segment>" routes src app` |
| Express / Fastify / Koa | `app.get(`, `router.post(`, `fastify.route(` | `grep -rn "\.\(get\|post\|put\|delete\)(" src` |
| Next.js | `app/**/route.ts`, `app/**/page.tsx`, `pages/api/**` | path mirrors the URL |
| Laravel | `routes/*.php`, then controller method | `php artisan route:list` if runnable |
| Django | `urls.py` include chain, then view | `grep -rn "path(" --include=urls.py` |
| FastAPI / Flask | decorators `@app.get`, `@router.post`, `@bp.route` | `grep -rn "@\(app\|router\|bp\)\." .` |
| Go net/http, gin, echo | `HandleFunc`, `r.GET(` registration | `grep -rn "HandleFunc\|\.GET(\|\.POST(" .` |
| CLI | `bin` in manifest, `main`, argument parser definitions | `grep -rn "argparse\|commander\|cobra\|clap" .` |
| Background job | queue consumer, scheduler, cron entry | `grep -rn "queue\|schedule\|cron\|worker" .` |
| Event handler | `on(`, `addEventListener`, `@Subscribe`, `Listener` classes | search the event name string |
| React / Vue component | where it is mounted, props it receives, hooks it calls | search `<ComponentName` |
| Database table | migrations, then models, then queries using it | search the table name |

## Trace order

For each hop record: `path:line`, what comes in, what is done, what goes out.

1. Entry: the first project line that receives input.
2. Input handling: parsing, validation, authentication, authorization (middleware, guards, decorators count as steps).
3. Core logic: follow each call into the project function it invokes. Stop descending at library boundaries.
4. State and side effects: database reads and writes, cache, files, queues, outgoing requests, emitted events.
5. Output: return value, response shape, rendered view, exit code.
6. Error paths: where exceptions are caught, mapped, logged, or swallowed.

## Following a call

- Use the repo search to find the definition: `grep -rn "function name\|def name\|func name\|name =" <dirs>`.
- For methods, find the class from the variable's construction or type annotation.
- For dependency injection, find the binding (container config, constructor wiring, provider list).
- For dynamic dispatch (maps of handlers, string-built names, reflection), list the candidates and say the choice is decided at runtime by `<value>`.
- For middleware chains, read the registration order; order is execution order.

## Async and concurrency

- Mark each `await`, promise chain, callback, goroutine, thread, or task spawn as an ordering boundary.
- State what runs in parallel and what is sequential.
- Note retries, timeouts, and what happens on failure.

## Config and environment

Search for variable reads: `process.env`, `import.meta.env`, `getenv`, `env(`, `os.environ`, `os.Getenv`, `std::env`. Report the variable name, its default, and which behavior it changes. Never print values from `.env` files.

## Project overview recipe

1. Run `scripts/project-overview.sh`.
2. Read the README top section and the manifest description.
3. Read the entry point and one representative feature end to end.
4. Produce: purpose, directory map (one line per important directory), entry points, main data flow, external systems, how to run and test (commands taken from manifest scripts).
5. Mark anything not read as "not read".

## When code is generated, minified, or vendored

Say so, name the source of truth (schema, template, generator config), and explain that instead.
