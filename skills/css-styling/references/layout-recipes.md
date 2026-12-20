# Layout recipes and bug fixes

Open this file at step 4 of the procedure (layout) or when a layout bug reproduces. Find the symptom in the table first.

## Symptom to cause

| Symptom | Likely cause | Fix |
|---|---|---|
| Horizontal scroll at 360px | A child wider than the viewport: long word, table, image, fixed width, or negative margin | Find it: run the snippet below. Then `max-width: 100%`, `overflow-wrap: anywhere`, wrap tables in a scroll container |
| Flex child overflows its parent | Flex items default to `min-width: auto` | `min-width: 0` on the child |
| Text does not truncate | Missing width constraint on the flex/grid child | `min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap` |
| Grid column blows out | `1fr` is `minmax(auto, 1fr)` | Use `minmax(0, 1fr)` |
| Sticky does not stick | An ancestor has `overflow` set, or no `top` value | Remove ancestor overflow or set `top` |
| Element hidden under another | Stacking context created by `transform`, `opacity < 1`, `filter`, `position` + `z-index` | Compare stacking contexts; use a z-index token scale; do not raise numbers blindly |
| Full-height section jumps on mobile | `100vh` includes browser chrome | `min-height: 100vh; min-height: 100dvh;` |
| Image stretches or shifts layout | No intrinsic size | `width`/`height` attributes plus `height: auto`, or `aspect-ratio` |
| Margin collapses unexpectedly | Adjacent vertical margins | Use `gap` in a flex/grid parent instead of child margins |
| Last row of grid items misaligned | `justify-content: space-between` on wrap | Use grid with `repeat(auto-fill, minmax(...))` |

Find the overflowing element in the browser console:
```js
[...document.querySelectorAll('*')].filter(e => e.getBoundingClientRect().right > document.documentElement.clientWidth).map(e => e.tagName + '.' + e.className)
```

## Patterns

Responsive card grid without media queries:
```css
.grid { display: grid; gap: var(--space-4); grid-template-columns: repeat(auto-fill, minmax(min(16rem, 100%), 1fr)); }
```

Stack that becomes a row (mobile-first):
```css
.row { display: flex; flex-direction: column; gap: var(--space-3); }
@media (min-width: 48rem) { .row { flex-direction: row; align-items: center; } }
```

Centered content with side padding:
```css
.container { width: min(100% - 2rem, 70rem); margin-inline: auto; }
```

Fluid type with bounds:
```css
h1 { font-size: clamp(1.75rem, 1.2rem + 2.5vw, 3rem); }
```

Visually hidden text (keep for assistive tech):
```css
.sr-only { position: absolute; width: 1px; height: 1px; margin: -1px; padding: 0; overflow: hidden; clip-path: inset(50%); white-space: nowrap; border: 0; }
```

Aspect ratio box: `aspect-ratio: 16 / 9; object-fit: cover; width: 100%;`

Logical properties (RTL-safe): prefer `margin-inline-start`, `padding-block`, `inset-inline-end`, `text-align: start` over left/right.

## Tailwind equivalents

| CSS | Tailwind |
|---|---|
| `min-width: 0` | `min-w-0` |
| `minmax(0, 1fr)` | `grid-cols-[repeat(3,minmax(0,1fr))]` (or `grid-cols-3`, which already uses it) |
| `100dvh` | `min-h-dvh` (v3.4+) |
| hover only on pointer devices | enable `hover:` variants with `@media (hover: hover)` (default in v4) |
| reduced motion | `motion-reduce:transition-none motion-reduce:animate-none` |
| dark mode | `dark:` variant; set strategy (`class` or `media`) in config to match the project |

## Breakpoints

Use the project's existing values (`grep -rn "screens" tailwind.config.*` or the SCSS map). If none exist, a neutral set is 40rem, 48rem, 64rem, 80rem; do not introduce it into a project that already has its own.
