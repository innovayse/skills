---
name: css-styling
description: Writes and fixes CSS, SCSS, and Tailwind with design tokens, mobile-first breakpoints, flex/grid layout, and dark mode. Use when styling a component, fixing layout or overflow bugs, adding responsive or dark styles. Not for component logic (frontend-component).
---

# CSS Styling

Deliver styles that render correctly at all widths and in both themes, using existing tokens, low specificity, and no magic numbers.

## Inputs to collect
- Detect the styling system: read `package.json` and look for `tailwindcss`, `sass`, `postcss`, `styled-components`, `unocss`; run `ls tailwind.config.* postcss.config.* 2>/dev/null`.
- Locate tokens: `grep -rn "^\s*--" --include=*.css --include=*.scss . | grep -v node_modules | head -40` and the Tailwind `theme` section.
- Read the target component and one neighbor to match conventions (BEM, utility classes, scoped styles, CSS modules).
- Find the dark mode mechanism: `grep -rnE "prefers-color-scheme|dark:|data-theme|\.dark" . --include=*.css --include=*.vue --include=*.tsx --include=*.js | grep -v node_modules | head`.
- Ask the user only if the target design (Figma, screenshot, spec) is missing and the change is visual.

## Procedure
Before step 1, run `scripts/css-lint.sh <paths>` to get a baseline list of `!important`, hex colors, outline removal, `100vh`, high z-index, fixed widths, and desktop-first queries. Re-run it after your edit and confirm your changes added no new hits.

1. Reproduce the problem or inspect the current render in the browser at 360px, 768px, and 1280px.
2. For token layers and naming, read `references/tokens-and-dark-mode.md`. Reuse existing tokens for color, spacing, radius, type scale, shadow, z-index. If none fits → add a new token in the tokens file and reference it by name.
3. Write base styles for the smallest viewport; add `min-width` media queries (or Tailwind `sm:`/`md:`/`lg:`) upward. Use the project's existing breakpoints only.
4. If a layout or overflow bug reproduces, find the symptom in `references/layout-recipes.md` before changing code. Lay out with flex or grid and `gap`; use `min-width: 0` on flex/grid children that overflow; avoid fixed widths and absolute positioning for normal flow.
5. Use `rem`, `em`, `%`, and `clamp()` for type and spacing; use `px` only for borders and hairlines.
6. Implement dark mode (patterns in `references/tokens-and-dark-mode.md`) through semantic tokens whose values swap per theme (for example `--color-surface`), never per-element color overrides.
7. Style states: `:hover` (inside `@media (hover: hover)`), `:focus-visible` with a visible outline, `:active`, `:disabled`, `[aria-invalid]`.
8. Keep selectors flat (one or two classes). If a style does not apply → fix order or specificity; do not add `!important`.
9. Add `@media (prefers-reduced-motion: reduce)` handling for transitions and animations over 200ms.
10. In Tailwind, move repeated utility groups into a component or `@apply` rule, and avoid arbitrary values (`w-[137px]`) when a token exists.
11. Delete styles made dead by the change: `grep -rn "<class-name>" src` to confirm no remaining use.

## Verification
- Run the project scripts that exist: stylelint (`npx stylelint "**/*.{css,scss}"`), lint, build.
- Check at 360px, 768px, 1280px in light and dark: no horizontal scroll (`document.documentElement.scrollWidth <= innerWidth`), no clipped or overlapping content.
- Tab through interactive elements and confirm a visible focus ring.
- Confirm text contrast is at least 4.5:1 (3:1 for large text) in both themes.
- Run `git diff --stat` and confirm only style-related files changed.

## Output
```
Files: <list>
Tokens: reused <list>; added <list or "none">
Breakpoints checked: <widths>; themes: light, dark
Fixes: <what changed and why>
Verified: <commands and visual checks>
Not verified: <items or "none">
```

## Rules
- NEVER use `!important` unless overriding third-party CSS, and comment why.
- NEVER hardcode hex colors or pixel values when a token exists.
- NEVER remove `outline` without a `:focus-visible` replacement.
- NEVER use inline styles except for truly dynamic values (use CSS variables for those).
- NEVER add a CSS dependency without asking.
- Keep the diff minimal; do not reformat unrelated styles.

## Common mistakes
- Styling desktop first and patching mobile with `max-width` → write mobile base, add `min-width`.
- Fixing overflow with `overflow: hidden` → find the element that is too wide, usually a flex child missing `min-width: 0`.
- Per-element dark overrides → swap semantic token values once.
- Stacking `z-index: 9999` → use a z-index token scale.
- Using `100vh` on mobile → use `100dvh` with a fallback.
