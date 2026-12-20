# ARIA and widget patterns

Open this file at step 8 (ARIA) or when fixing a custom widget. First rule: if a native element does the job, use it and add no ARIA.

## Native first

| Need | Use | Not |
|---|---|---|
| Action | `<button type="button">` | `<div role="button" tabindex="0">` |
| Navigation | `<a href>` | `<span onclick>` |
| Disclosure | `<details><summary>` | custom div with toggle |
| Modal | `<dialog>` + `showModal()` | div with `aria-modal` and hand-rolled trap |
| Checkbox / radio / select | native inputs | `role="checkbox"` divs |
| Progress | `<progress>` | div with width |

## Required companions

| Role or attribute | Must also have |
|---|---|
| `aria-expanded` | set on the control that toggles; value updates with state; `aria-controls` points to an existing id |
| `role="tab"` | parent `role="tablist"`; `aria-selected`; panel with `role="tabpanel"` and `aria-labelledby`; arrow-key navigation; roving `tabindex` (0 on selected, -1 on others) |
| `role="dialog"` | accessible name (`aria-labelledby` or `aria-label`); focus moved in on open and restored on close |
| `role="menu"` | `menuitem` children; arrow keys; use only for application menus, not site navigation |
| `role="combobox"` | `aria-expanded`, `aria-controls`, `aria-autocomplete` as relevant; `aria-activedescendant` for highlighted option |
| `aria-labelledby` / `aria-describedby` | every referenced id exists exactly once |
| `aria-hidden="true"` | never on or around focusable elements |
| `aria-current` | `page` for current nav link; `step` for steppers |
| `aria-live` | region exists in the DOM before content changes; `polite` by default, `assertive` only for errors |

## Forms

```html
<label for="email">Email</label>
<input id="email" type="email" autocomplete="email" required aria-describedby="email-hint email-err" aria-invalid="true">
<p id="email-hint">We never share it.</p>
<p id="email-err" role="alert">Enter an address like name@example.com.</p>
```
- Group radios and checkboxes with `<fieldset><legend>`.
- Set `aria-invalid` only after validation fails; remove it when valid.
- Move focus to the first invalid field or to an error summary on submit failure.
- Do not disable the submit button as the only way to show missing input.

## Focus management

| Event | Required focus behavior |
|---|---|
| Dialog opens | focus first focusable element or the dialog title (`tabindex="-1"`) |
| Dialog closes | focus returns to the trigger |
| Route change in SPA | move focus to the new `h1` or main region and update `document.title` |
| Item deleted from a list | focus the next item, or the list heading when empty |
| Inline error appears | do not steal focus unless submit was pressed |

## Names

Order of preference for an accessible name: visible text content, `<label>`, `aria-labelledby`, `aria-label`, `title`. The name must include the visible label text (2.5.3). Do not repeat the role in the name ("Close button").

## Screen-reader-only text

Use a `.sr-only` utility (clip-based, not `display: none`, which removes it from the accessibility tree). Use `aria-hidden="true"` on decorative icons that sit next to text.

## Anti-patterns to flag

- `role="button"` on `button`, `role="link"` on `a`, `role="list"` on `ul` with default styling.
- `aria-label` on a `div` or `span` with no role (ignored by many assistive technologies).
- `tabindex="0"` on non-interactive containers only to "make it focusable".
- `aria-hidden="true"` on a parent of a focused element.
- Placeholder as the only label.
