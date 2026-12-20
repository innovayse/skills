# Test patterns and per-stack syntax

Open this file at Procedure steps 3 to 7 when choosing cases or unsure of syntax. Always prefer the repo's own style over the examples here.

## Case design checklist
For each unit, list cases in this order, then drop the ones that cannot happen:
1. Happy path with typical input.
2. Each branch (`if`, `switch` arm, early return, ternary).
3. Boundaries: 0, 1, max, max+1, empty string/array, whitespace, null/undefined, first/last element.
4. Invalid input: wrong type, missing field, malformed format; expect the documented error.
5. External failure: dependency throws, times out, returns empty.
6. State and ordering: repeated call (idempotence), concurrent call, call after error.
7. Regression: the exact input from the bug report.
Equivalence classes: one test per class, plus both sides of each boundary.

## Naming
Name by behavior: `returns 404 when user is missing`, `rejects negative amounts`, `test_total_includes_tax`. A failing test name should tell what broke.

## Arrange, act, assert
- Arrange: build input and fakes with factories; only fields that matter to the case.
- Act: one call to the unit.
- Assert: return value, thrown error, persisted state, outgoing request, emitted event. Not private calls or call counts, unless the call IS the behavior (sending an email).

## What to mock
| Mock | Keep real |
|---|---|
| network, third-party APIs, payment, email | project logic and modules |
| clock/time, random | pure helpers |
| filesystem or use a temp dir | the DB when the repo has a test DB or in-memory option |
| environment-specific services | validation, mapping, formatting |

## Determinism
Fixed clock (fake timers, `freezegun`/`time-machine`, injected clock), seeded random, unique data per test, cleanup in teardown, no dependence on test order, no `sleep` (wait for a condition), no real network (block it if the framework allows).

## Syntax by stack
JavaScript/TypeScript (vitest/jest):
```ts
describe("applyDiscount", () => {
  it("returns the price unchanged for quantity below 10", () => {
    expect(applyDiscount({ price: 100, qty: 9 })).toBe(100);
  });
  it("throws on negative quantity", () => {
    expect(() => applyDiscount({ price: 100, qty: -1 })).toThrow("invalid quantity");
  });
});
```
Python (pytest):
```python
@pytest.mark.parametrize("qty,expected", [(9, 100), (10, 90)])
def test_apply_discount(qty, expected):
    assert apply_discount(price=100, qty=qty) == expected

def test_apply_discount_rejects_negative_quantity():
    with pytest.raises(ValueError):
        apply_discount(price=100, qty=-1)
```
PHP (phpunit / pest):
```php
public function test_returns_404_when_user_is_missing(): void {
    $this->getJson('/api/users/999')->assertStatus(404);
}
// pest
it('returns 404 when user is missing', fn () => $this->getJson('/api/users/999')->assertNotFound());
```
Go (table-driven):
```go
func TestApplyDiscount(t *testing.T) {
    cases := []struct{ name string; qty int; want int }{{"below", 9, 100}, {"at", 10, 90}}
    for _, c := range cases {
        t.Run(c.name, func(t *testing.T) {
            if got := ApplyDiscount(100, c.qty); got != c.want { t.Fatalf("got %d want %d", got, c.want) }
        })
    }
}
```
Rust: `#[cfg(test)] mod tests { #[test] fn rejects_negative() { assert!(apply(-1).is_err()); } }` in the same file; integration tests under `tests/`.
.NET (xUnit): `[Theory] [InlineData(9, 100)] public void ApplyDiscount(int qty, int expected) => Assert.Equal(expected, Calc.Apply(100, qty));`
Java (JUnit 5): `@Test void rejectsNegative() { assertThrows(IllegalArgumentException.class, () -> calc.apply(-1)); }`

## API and UI tests
- HTTP: assert status, body shape and key fields, headers that matter; test auth: no token (401), wrong role (403), other user's resource (403/404).
- UI components: query by role/label/text as a user would, not by class or test internals; assert visible results after user events.
- E2E: few, for critical flows; stable selectors; wait on conditions, not timers.
