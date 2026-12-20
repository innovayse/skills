# Logger setup per stack

Open this file at Procedure steps 1-9 of SKILL.md. Reuse the project's existing logger if there is one; otherwise use the idiomatic choice below. One shared module, configured once.

Common contract: JSON to stdout in production, human-readable in dev, level from `LOG_LEVEL` (default `info`), redaction list applied, request id on every request log line.

## Node
pino (preferred):
```ts
// src/logger.ts
import pino from "pino";
export const logger = pino({
  level: process.env.LOG_LEVEL ?? "info",
  redact: { paths: ["req.headers.authorization", "req.headers.cookie", "*.password", "*.token", "*.secret"], censor: "[redacted]" },
  ...(process.env.NODE_ENV !== "production" && { transport: { target: "pino-pretty" } }),
});
```
Express/Fastify: `pino-http` supplies the access log and `req.log` child logger; set `genReqId` to read `x-request-id` or generate a UUID, and set the response header. winston: `format.combine(format.timestamp(), format.json())` plus a `format` that strips redacted keys.

Request id with AsyncLocalStorage (framework-agnostic):
```ts
import { AsyncLocalStorage } from "node:async_hooks";
export const ctx = new AsyncLocalStorage<{ requestId: string }>();
// middleware: ctx.run({ requestId }, next); logger mixin: () => ({ requestId: ctx.getStore()?.requestId })
```

## PHP
Laravel: `config/logging.php` channel `stderr` with `Monolog\Handler\StreamHandler` and `JsonFormatter` for production; middleware adds `Log::withContext(['request_id' => $id])` and `$response->headers->set('X-Request-Id', $id)`. Redact via a Monolog processor that masks listed keys in `context`. Plain Monolog: `StreamHandler('php://stderr')` + `JsonFormatter`.

## Python
structlog:
```python
import logging, os, structlog
logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"), format="%(message)s")
structlog.configure(processors=[
    structlog.contextvars.merge_contextvars,
    structlog.processors.add_log_level,
    structlog.processors.TimeStamper(fmt="iso"),
    structlog.processors.JSONRenderer(),
])
```
Middleware: `structlog.contextvars.bind_contextvars(request_id=rid)`, clear at end of request. Django/Flask/FastAPI: add the middleware at the app factory. Stdlib only: `logging.Formatter` that dumps `json.dumps` of a dict, plus a `logging.Filter` for redaction.

## Go
`log/slog` (1.21+):
```go
h := slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{Level: level, ReplaceAttr: redact})
slog.SetDefault(slog.New(h))
```
`redact` returns `slog.String(a.Key, "[redacted]")` for keys in a set. Request id: middleware stores it in `context`, handlers use `slog.InfoContext(ctx, ...)` with a handler wrapper that adds it, or `logger.With("request_id", id)`.

## Rust
`tracing` + `tracing-subscriber` with `fmt().json()` and `EnvFilter::from_env("LOG_LEVEL")`; `tower-http::TraceLayer` for access logs; span field `request_id`.

## .NET
Serilog with `CompactJsonFormatter` to console, `UseSerilogRequestLogging()`, `LogContext.PushProperty("RequestId", id)`; destructuring policies to mask secrets.

## Level guide
| Level | Use | Example |
|---|---|---|
| error | operation failed, needs a human | payment capture failed |
| warn | degraded but handled | retry 2 of 3 on upstream timeout |
| info | lifecycle and business events | server listening, order created |
| debug | diagnostics, off in production | cache key computed |

## Good and bad
```
bad : logger.info("User " + id + " logged in with " + password)
good: logger.info({ userId: id, method: "password" }, "login ok")
bad : catch (e) { logger.error(e); throw e }     // logs at every layer
good: log once at the boundary that handles it, with requestId and ids
```
