# Review examples: weak vs strong findings

Open this file when unsure how specific a finding must be, or how to word the output block.

## Finding format
`path:line - <what is wrong, with the failing input> | Impact: <who/what breaks> | Fix: <exact change>`

## Weak vs strong
Weak: `api.ts - improve error handling`
Strong: `src/api/orders.ts:88 - fetchOrder() result is used without a null check; getOrder() returns null for deleted orders (src/db/orders.ts:41) | Impact: TypeError -> HTTP 500 on GET /orders/:id for deleted orders | Fix: after line 88 add `if (!order) return res.status(404).json({ error: "not_found" });``

Weak: `This might have a race condition.`
Strong: `src/cart.ts:52-60 - reads stock, then writes stock-1 in a separate statement, no transaction or row lock | Impact: two concurrent checkouts both pass the check; stock goes negative | Fix: single `UPDATE items SET stock = stock - 1 WHERE id = ? AND stock > 0` and treat 0 affected rows as sold out`

Weak: `Consider adding tests.`
Strong: `src/pricing.ts:20-45 - new discount branch for quantity >= 10 has no test; the nearest test file tests/pricing.test.ts only covers the default branch | Impact: boundary quantity 9/10 unprotected | Fix: add cases for 9, 10 and 0`

## Evidence ladder (strongest first)
1. A command you ran that fails (typecheck, test, script) - paste the one relevant line.
2. A traced path: caller `a.ts:12` passes `undefined` -> callee `b.ts:30` dereferences it.
3. A grep showing an unupdated caller: `grep -rn "oldName(" src` returns 3 hits.
4. Reading only. Report as Minor, or drop it.

## Things to drop
- "Could be a problem if X" where X cannot happen given callers.
- Preferences not backed by repo rules (tabs vs spaces when a formatter exists).
- Pre-existing issues the change does not touch or worsen.
- Anything you could not locate with a real `path:line`.

## Full sample output
```
Review of: branch feature/refund vs origin/main (4 files, +120 -18)
Intent: add partial refunds to the orders API.
Verdict: request changes

Blockers
1. src/refund.ts:57 - amount is compared with `>` the order total, so a refund equal to the total is rejected, and a negative amount passes | Impact: valid full refunds fail; negative refund credits the customer | Fix: `if (amount <= 0 || amount > order.total - order.refunded) throw new RefundError("invalid_amount")`
Major
2. src/refund.ts:70-82 - payment API call and DB update are not atomic; if the DB write fails the money is already returned | Impact: ledger mismatch | Fix: write a pending refund row first, call the API, then mark it complete; retry on pending rows
Minor / Nits
- src/refund.ts:12 unused import `round`
Checks run: npm run lint -> pass; npm run typecheck -> pass; npm test -> not run (needs DB)
Not reviewed: generated file src/gen/schema.ts
```
