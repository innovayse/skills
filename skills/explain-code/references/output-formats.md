# Output formats by depth

Open this file at step 9 to shape the answer, and at step 10 if a diagram is warranted.

## One-line / short summary ("what does X do")

One paragraph, 2-4 sentences: what it takes, what it does, what it returns or changes, where it is used. One or two `path:line` references.

Example:
> `computeTotal` (`src/cart/total.ts:12`) sums line item prices times quantity, applies the coupon from `cart.coupon` (`src/cart/coupon.ts:30`), and returns an integer in cents. It is called from the checkout handler at `src/routes/checkout.ts:55`.

## Step flow ("how does X work")

Numbered list, 5-10 steps, execution order, each with `path:line`.

```
Summary: <1-2 sentences>

Flow:
1. Request reaches POST /orders (src/routes/orders.ts:14)
2. Body validated against OrderSchema (src/schemas/order.ts:8); invalid input returns 422
3. ...

Key details: <config, state, side effects, gotchas>
Not determined: <items or "none">
```

## Project overview

Sections in this order, each short:
1. Purpose (one or two sentences from README and code, not marketing text).
2. Stack (language, framework, package manager, runtime versions from manifests).
3. Directory map (table: directory, role).
4. Entry points (files and commands).
5. Main data flow (one path from input to storage/output, with `path:line`).
6. External dependencies (databases, APIs, queues), named from config.
7. How to run, test, build (commands from manifest scripts; label as executed or not executed).
8. Not read / unknown.

## Diagram guidance

Use a diagram only when four or more components interact. Keep it to about 10 nodes. Label edges with the data or action. Use Mermaid when the reader's tool renders it, otherwise ASCII.

```mermaid
flowchart LR
  Client -->|POST /orders| Router
  Router --> Validator
  Validator --> OrderService
  OrderService -->|insert| DB[(orders table)]
  OrderService -->|enqueue| Queue
```

```
Client -> Router -> Validator -> OrderService -> DB
                                      \-> Queue -> Worker -> Email
```

## Audience adjustments

| Audience | Adjust |
|---|---|
| New developer | Define project terms on first use, include how to run and where to start reading |
| Reviewer | Focus on behavior changes, side effects, invariants, error paths |
| Non-technical | Describe outcomes and rules in plain words, minimal identifiers, still cite files at the end |

## Observations block (only when asked)

Keep separate from the explanation:

```
Observations:
- <issue or risk> (path:line) - <why it matters>
```

## Wording rules

- Present tense, active voice, one idea per sentence.
- Name things as they appear in code; do not invent synonyms.
- Separate fact (read in code) from inference; label inference as "likely" with the evidence.
- Quote at most 10 lines of code per snippet, and only when the exact text carries the meaning.
- Before sending, run `scripts/verify-refs.py` on the draft and fix every BROKEN reference.
