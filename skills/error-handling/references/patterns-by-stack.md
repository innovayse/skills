# Error handling patterns by stack

Open at procedure steps 2, 3, 5 and 6. Match the project's existing style first.

## TypeScript / JavaScript
Base error:
```ts
export class AppError extends Error {
  constructor(public code: string, message: string, public status = 500, options?: { cause?: unknown }) {
    super(message, options); this.name = new.target.name;
  }
}
export class NotFoundError extends AppError { constructor(what: string, o?: {cause?: unknown}) { super('not_found', `${what} not found`, 404, o); } }
```
- Wrap: `throw new UpstreamError('payment charge failed', { cause: err })`.
- Narrow unknown: `catch (e) { if (e instanceof AppError) ...; throw e; }`.
- Async: `await` every promise; fire-and-forget gets `.catch(logger.error)`; use `Promise.allSettled` when partial failure is fine.
- Express: 4-arg middleware `(err, req, res, next)` registered last; wrap async handlers (Express 4) or rely on native support (Express 5).
- Process: `process.on('unhandledRejection', e => { log(e); process.exit(1) })`.
- React: `ErrorBoundary` around route trees; async errors need `try/catch` in handlers or the data library's error state.

## Python
```python
class AppError(Exception):
    code = "internal"
    def __init__(self, message, *, cause=None): super().__init__(message); self.__cause__ = cause
```
- Wrap: `raise UpstreamError("charge failed") from exc`.
- Catch specific types, never bare `except:`; `except Exception` only at a boundary that logs with `logger.exception`.
- Resources: `with` statements; `contextlib.closing`.
- FastAPI: `@app.exception_handler(AppError)`. Django: middleware or DRF `EXCEPTION_HANDLER`. Flask: `@app.errorhandler`.
- asyncio: keep task references and check results; `asyncio.gather(return_exceptions=True)` when partial failure is fine.

## PHP / Laravel
- Throw domain exceptions extending `RuntimeException`; chain with `new X($msg, 0, $previous)`.
- Laravel: map in `bootstrap/app.php` `withExceptions` (or `Handler::register`) using `render`/`report`; `$dontReport` for expected 4xx types.
- Never use `@` suppression; catch `Throwable` only at the boundary.
- Wrap multi-write operations in `DB::transaction`.

## Go
- Return errors; wrap with `fmt.Errorf("charge order %d: %w", id, err)`; test with `errors.Is/As`.
- Sentinel or typed errors for categories: `var ErrNotFound = errors.New("not found")`.
- Never `_ = f()` for a fallible call unless commented why; `defer` closes and check close errors on writes.
- HTTP: one `handle(func(w, r) error)` adapter that translates errors; `recover()` middleware for panics.
- Goroutines: use `errgroup.Group`; pass `context.Context`.

## Rust
- Libraries: `thiserror` enums; applications: `anyhow::Result` + `.context("...")`.
- Replace `unwrap()/expect()` outside tests and provable invariants with `?`.
- Web: implement `IntoResponse` (axum) / `ResponseError` (actix) for the app error.

## Java / Kotlin / C#
- Java: checked exceptions only for recoverable cases; chain `new X(msg, cause)`; Spring `@ControllerAdvice` + `@ExceptionHandler`; try-with-resources.
- Kotlin: `runCatching` only where the result is handled; do not catch `CancellationException`.
- C#: `catch (X ex) when (...)`, rethrow with `throw;` (not `throw ex;`), `using`/`await using`; ASP.NET `UseExceptionHandler` / `IExceptionHandler`.

## Retry wrapper rules (all stacks)
Bounded attempts (3), exponential backoff with jitter, only transient error types, total deadline, log each attempt at warn and the final failure once at error.
