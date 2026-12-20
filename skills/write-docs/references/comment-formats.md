# Inline comment and doc comment formats

Open this file at step 5 of the procedure when adding JSDoc, PHPDoc, docstrings, Go doc comments, or rustdoc.

## What to document

- Document: public API (exported functions, classes, methods, types), non-obvious why, constraints, side effects, thrown errors, units, ranges, and invariants.
- Skip: comments that restate the code (`// increment i`), private trivial helpers, and anything the type signature already says.
- Never change program logic while adding comments. After editing, run the project's lint and tests, and check `git diff` shows only comment lines changed.

## Format by language

### TypeScript / JavaScript (TSDoc / JSDoc)

```ts
/**
 * Converts a price in cents to a display string.
 *
 * @param cents - Amount in minor units; must be an integer.
 * @param currency - ISO 4217 code, for example "USD".
 * @returns Locale formatted string such as "$12.50".
 * @throws {RangeError} When `cents` is not a finite integer.
 * @example
 * formatPrice(1250, "USD"); // "$12.50"
 */
```

In TypeScript omit `{type}` in tags; the signature carries the type. In plain JavaScript include `{type}`.

### PHP (PHPDoc)

```php
/**
 * Find active users created after the given date.
 *
 * @param  \DateTimeInterface  $since  Lower bound, inclusive.
 * @return \Illuminate\Support\Collection<int, \App\Models\User>
 *
 * @throws \InvalidArgumentException When $since is in the future.
 */
```

Add generics and array shapes only when the native type cannot express them.

### Python (docstrings)

Match the repo's style: Google, NumPy, or reST. Check with `grep -rn "Args:\|Parameters\|:param" --include=*.py . | head`.

```python
def retry(fn, attempts=3):
    """Call fn until it succeeds or attempts are exhausted.

    Args:
        fn: Zero-argument callable to run.
        attempts: Maximum number of calls; must be at least 1.

    Returns:
        The value returned by the first successful call.

    Raises:
        ValueError: If attempts is less than 1.
        Exception: The last error raised by fn.
    """
```

### Go

Comment starts with the symbol name, full sentence, directly above the declaration.

```go
// Parse reads a duration such as "1h30m" and returns it.
// It returns an error if the string has no unit.
func Parse(s string) (time.Duration, error)
```

Package comment goes above `package name` in one file.

### Rust (rustdoc)

```rust
/// Splits `input` on commas and trims each part.
///
/// # Errors
/// Returns `ParseError::Empty` when `input` is empty.
///
/// # Examples
/// ```
/// assert_eq!(split("a, b"), vec!["a", "b"]);
/// ```
```

### C# (XML docs)

```csharp
/// <summary>Calculates the tax for an order.</summary>
/// <param name="order">The order to evaluate.</param>
/// <returns>Tax amount in the order currency.</returns>
```

## Good and bad comments

Bad: `// loop over users` above `for (const u of users)`.
Good: `// Skip suspended users: billing rejects them with a 409 and retries forever.`

Bad: `@param id the id`.
Good: `@param id - Database primary key, not the public slug.`

## Linters that validate comments

| Stack | Command (run only if configured) |
|---|---|
| JS/TS | `npx eslint . --rule 'jsdoc/require-jsdoc: warn'` when `eslint-plugin-jsdoc` is installed; `npx typedoc --emit none` |
| PHP | `vendor/bin/phpcs`, `vendor/bin/phpstan analyse` |
| Python | `pydocstyle`, `ruff check --select D`, `interrogate` |
| Go | `go vet ./...`, `golint`/`revive` if configured |
| Rust | `cargo doc --no-deps`, `cargo test --doc` |
