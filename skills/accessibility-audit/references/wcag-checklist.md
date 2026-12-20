# WCAG 2.2 AA checklist for code review

Open this file at steps 3-9 of the procedure. Each row is a check, how to detect it, and the criterion to cite in the Output.

## Perceivable

| Check | How to verify | Criterion |
|---|---|---|
| Every `img` has `alt`; decorative uses `alt=""` | grep `<img` without `alt`; read each alt for meaning | 1.1.1 |
| Icon-only controls have an accessible name | read button/link children; look for `aria-label`, visually hidden text, or `<title>` in svg | 1.1.1, 4.1.2 |
| Video has captions; audio has transcript | check `<track kind="captions">` | 1.2.1-1.2.3 |
| Heading, list, table, label structure is real markup | read the template; no bold `div` standing in for headings | 1.3.1 |
| Reading order matches DOM order | compare visual layout with source; flag CSS `order`, absolute positioning | 1.3.2 |
| Form inputs declare purpose with `autocomplete` for personal data | `autocomplete="email"`, `"given-name"`, `"current-password"` | 1.3.5 |
| Color is not the only signal | error and status states also have text or icon | 1.4.1 |
| Text contrast >= 4.5:1; large text (>= 24px or >= 18.66px bold) >= 3:1 | compute from the actual CSS values; else mark unchecked | 1.4.3 |
| UI component borders, icons, focus rings >= 3:1 | compute from CSS values | 1.4.11 |
| Page works at 320px width and 200% zoom without two-axis scroll | resize in browser | 1.4.4, 1.4.10 |
| Text spacing overrides do not clip content | no fixed heights on text containers | 1.4.12 |
| Hover or focus popups can be dismissed, hovered, persist | read tooltip code | 1.4.13 |

## Operable

| Check | How to verify | Criterion |
|---|---|---|
| All functions work with keyboard; no keyboard trap | Tab through; Escape exits overlays | 2.1.1, 2.1.2 |
| Single-character shortcuts can be turned off or remapped | grep `keydown` handlers on `document` | 2.1.4 |
| Skip link to main content exists on multi-section pages | first focusable element | 2.4.1 |
| Unique, descriptive `<title>` | read head | 2.4.2 |
| Focus order is logical; no positive `tabindex` | grep | 2.4.3 |
| Link text is meaningful out of context | no bare "click here" / "read more" without name | 2.4.4 |
| Visible focus indicator; not hidden by sticky headers | `:focus-visible` style; check `scroll-margin-top` | 2.4.7, 2.4.11 |
| Dragging has a single-pointer alternative | sortable lists, sliders have buttons or keys | 2.5.7 |
| Pointer targets >= 24x24 CSS px (spacing exemption applies) | read sizes in CSS | 2.5.8 |
| Pointer actions fire on up-event or can be cancelled | avoid `mousedown` actions | 2.5.2 |
| Accessible name contains the visible label text | compare `aria-label` with visible text | 2.5.3 |
| Timeouts warn and allow extension | grep session/idle timers | 2.2.1 |
| No content flashes more than 3 times per second | read animations | 2.3.1 |

## Understandable

| Check | How to verify | Criterion |
|---|---|---|
| `<html lang>` set; language changes marked with `lang` | read layout | 3.1.1, 3.1.2 |
| Focus or input does not trigger unexpected context change | read `onfocus` / `onchange` navigation | 3.2.1, 3.2.2 |
| Navigation and help are in consistent order across pages | compare layouts | 3.2.3, 3.2.6 |
| Errors identified in text, with suggestion | read validation messages | 3.3.1, 3.3.3 |
| Inputs have visible labels or instructions | label element present | 3.3.2 |
| Legal/financial submissions can be reviewed or reversed | read the flow | 3.3.4 |
| Do not require re-entering info already given in the same flow | read multi-step forms | 3.3.7 |
| Authentication does not require a cognitive test; paste allowed | no blocked paste on password fields | 3.3.8 |

## Robust

| Check | How to verify | Criterion |
|---|---|---|
| Valid role, state, property; required states present | see `references/aria-patterns.md` | 4.1.2 |
| Status messages announced without moving focus | `role="status"`, `role="alert"`, `aria-live` | 4.1.3 |
| Duplicate `id` values do not break label or aria references | grep ids; check `for` / `aria-*` targets | 4.1.2 |

## Contrast formula (use only with real values)

Relative luminance L = 0.2126 R + 0.7152 G + 0.0722 B, where each channel c is c/255, then c <= 0.03928 ? c/12.92 : ((c+0.055)/1.055)^2.4. Ratio = (L1 + 0.05) / (L2 + 0.05) with L1 the lighter. If the color comes from a gradient, image, or computed token you cannot resolve, mark it "not checked".
