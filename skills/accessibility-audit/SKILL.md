---
name: accessibility-audit
description: Audits UI code and rendered pages against WCAG 2.2 AA and fixes the findings. Use when asked to check accessibility, a11y, screen reader, keyboard, contrast or ARIA issues in components, forms or pages. Not for building new components (frontend-component) or styling (css-styling).
---

# Accessibility Audit

Outcome: every in-scope page or component is checked against WCAG 2.2 AA, violations are fixed or listed with file and line, and the result is verified.

## Inputs to collect
- Scope: run `git diff --stat` for changed UI files; otherwise use the files or URL the user named.
- Stack: read `package.json` / `composer.json` for framework (React, Vue, Svelte, Blade, plain HTML) and existing a11y tooling (`eslint-plugin-jsx-a11y`, `axe-core`, `pa11y`, `lighthouse`).
- Ask the user only if scope is ambiguous (whole app vs one page) or if the audit must be report-only (no edits).

## Procedure
1. List target files: `git ls-files '*.tsx' '*.jsx' '*.vue' '*.svelte' '*.html' '*.blade.php'` filtered to the scope.
2. Run `scripts/a11y-scan.sh <paths>` for a heuristic grep baseline (missing alt, clickable div, positive tabindex, outline removal, zoom lock, missing lang). Treat each hit as a candidate and confirm by reading the file. Then run existing automated checks. If a lint script with a11y rules exists → run it. If a dev URL is available and `npx` works → run `npx @axe-core/cli <url>` or `npx pa11y <url>`. If none exist, skip and rely on manual review; do not install packages unless asked.
3. For the per-criterion checklist with detection methods, read `references/wcag-checklist.md`. Check semantics: one `h1` per page, no skipped heading levels, landmarks (`header`, `nav`, `main`, `footer`), `button` for actions, `a` with `href` for navigation, lists for lists, `table` with `th scope` for data.
4. Check names: every control has an accessible name (label, `aria-label`, or visible text); every `img` has `alt` (empty `alt=""` only for decorative); icon-only buttons have `aria-label`; inputs use `<label for>` not placeholder alone.
5. Check keyboard: all interactive elements reachable by Tab in visual order; no positive `tabindex`; no `div`/`span` with `onClick` without role, `tabindex="0"` and Enter/Space handlers; focus is visible (no bare `outline: none`); modals trap focus and restore it on close; Esc closes overlays.
6. Check color and motion: text contrast >= 4.5:1 (3:1 for large text and UI borders); information is not color-only; honor `prefers-reduced-motion`; no autoplay media without controls.
7. Check forms and dynamic content: errors are text linked via `aria-describedby`, invalid fields have `aria-invalid`; status updates use `role="status"` or `aria-live="polite"`; required fields marked with `required` or `aria-required`.
8. For roles, required companions, focus management and form patterns, read `references/aria-patterns.md`. Check ARIA: prefer native elements; if ARIA is used, role/state/properties are valid and complete (`aria-expanded` on toggles, `aria-controls` targets exist); remove redundant ARIA (`role="button"` on `button`).
9. Check page basics: `<html lang>`, unique `<title>`, zoom not disabled in the viewport meta, target size >= 24x24 CSS px.
10. Fix each violation with the smallest change. If a fix needs a design decision (new color, copy) → list it under "Needs decision" and do not guess.
11. Re-run step 2 tools and re-inspect each edited file.

## Verification
- Re-run the lint/axe/pa11y command from step 2; it must show no new violations versus the baseline.
- Run the project build or typecheck (`npm run build`, `npx tsc --noEmit`, or equivalent); it must pass.
- State explicitly which checks were automated and which were manual review only.

## Output
```
Accessibility audit: <scope>
Standard: WCAG 2.2 AA
Fixed (N): <file:line> - <rule> - <change>
Needs decision (N): <file:line> - <issue> - <options>
Not checked: <items requiring a browser, screen reader or real contrast sampling>
Verification: <commands and results>
```

## Rules
- MUST cite WCAG criterion (for example 1.4.3) or the rule id for every finding.
- MUST prefer native HTML over ARIA.
- NEVER claim full compliance; automated tools catch only part of the issues.
- NEVER remove focus outlines without a visible replacement.
- NEVER edit test files or unrelated code; keep the diff minimal.
- NEVER invent contrast values; measure from actual CSS or mark as unchecked.

## Common mistakes
- Adding `aria-label` to a `div` button → replace it with a real `button`.
- Using `placeholder` as the label → add a visible `label`.
- Fixing only reported lines → search the repo for the same pattern with grep and fix all instances in scope.
- Setting `outline: none` for looks → use `:focus-visible` with a visible style.
- Reporting tool output as the audit → add manual keyboard and semantics checks.
