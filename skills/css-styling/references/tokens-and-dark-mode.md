# Tokens, dark mode, motion, states

Open this file at step 2 (tokens), step 6 (dark mode), step 7 (states), or step 9 (motion).

## Token layers

1. Primitive: raw values (`--blue-600: #2563eb`). Defined once; not used in components.
2. Semantic: role-based (`--color-surface`, `--color-text`, `--color-border`, `--color-accent`). Components use only these.
3. Component (optional): `--button-bg: var(--color-accent)` for local overrides.

Add a new token only when no existing token has the role. Name by role, not by value (`--color-danger`, not `--color-red`).

## Dark mode by swapping semantic tokens

Class or attribute strategy (match what the project already uses):
```css
:root { --color-surface: #ffffff; --color-text: #111827; }
[data-theme="dark"], .dark { --color-surface: #0f172a; --color-text: #e5e7eb; }
```
System preference strategy:
```css
:root { color-scheme: light dark; --color-surface: #ffffff; --color-text: #111827; }
@media (prefers-color-scheme: dark) { :root { --color-surface: #0f172a; --color-text: #e5e7eb; } }
```
Rules:
- Set `color-scheme` so native controls and scrollbars follow the theme.
- Do not invert images blindly; supply a dark variant or lower brightness with a token-driven filter.
- Shadows lose contrast on dark surfaces: use a border or a lighter surface step for elevation.
- Check contrast in both themes: 4.5:1 body text, 3:1 large text and UI component borders.

## State styles

```css
.btn { transition: background-color 150ms ease, border-color 150ms ease; }
@media (hover: hover) { .btn:hover { background: var(--color-accent-hover); } }
.btn:focus-visible { outline: 2px solid var(--color-focus); outline-offset: 2px; }
.btn:active { transform: translateY(1px); }
.btn:disabled, .btn[aria-disabled="true"] { opacity: 0.5; cursor: not-allowed; }
.field[aria-invalid="true"] { border-color: var(--color-danger); }
```
- Focus ring color must have 3:1 contrast against both the element and the page background.
- Do not signal state with color alone: add an icon, text, or border style.

## Motion

```css
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after { animation-duration: 0.01ms !important; animation-iteration-count: 1 !important; transition-duration: 0.01ms !important; scroll-behavior: auto !important; }
}
```
The `!important` here is the one accepted exception; keep the comment `/* reduced-motion reset */` next to it. Prefer animating `transform` and `opacity`; avoid animating `width`, `height`, `top`, `left`.

## Z-index scale

Define once, reference by name:
```css
:root { --z-dropdown: 10; --z-sticky: 20; --z-overlay: 30; --z-modal: 40; --z-toast: 50; }
```

## SCSS notes

- Prefer CSS custom properties over SCSS variables for anything that changes per theme or at runtime.
- Use `@use` not `@import`. Keep nesting at most 3 levels deep; avoid `&-suffix` chains that hide the final selector from grep.
- Do not generate dozens of utility classes with loops unless the project already does.

## Vue scoped / CSS modules

- Vue `<style scoped>`: reach child roots with `:deep()` sparingly; prefer passing a prop or class.
- CSS modules: reference tokens through `var(--...)`; do not duplicate token values.
