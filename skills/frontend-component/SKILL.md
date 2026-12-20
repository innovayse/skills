---
name: frontend-component
description: Builds or edits UI components and views in Vue/Nuxt or React with typed props, accessible markup, and full state coverage. Use when asked to "create a component", "add a button/modal/form/page section", or fix component behavior. Not for pure CSS work (css-styling) or accessibility-audit.
---

# Frontend Component

Deliver a working, typed, accessible, responsive component that reuses the project's existing components, tokens, and conventions.

## Inputs to collect
- Detect the framework and tooling: read `package.json` (vue, nuxt, react, next, typescript, tailwind, storybook) and the lockfile to pick the package manager (`pnpm-lock.yaml`, `yarn.lock`, `package-lock.json`).
- Run `ls src components app 2>/dev/null` and find existing components: `grep -rli "<keyword>" --include=*.vue --include=*.tsx --include=*.jsx . | grep -v node_modules | head`.
- Read 2-3 neighboring components for naming, file layout, props style, emits, and styling approach.
- Locate design tokens and i18n files (`tailwind.config.*`, `tokens`, `locales/`, `i18n`).
- Ask the user only if required behavior or data shape is missing and cannot be inferred.

## Procedure
Before step 1, run `scripts/detect-frontend.sh` (read-only). It prints package manager, framework, styling, i18n, component directories, and which lint/typecheck/build scripts exist. Use its output instead of guessing commands.

1. Search for an existing component that already fits. If found → extend or compose it; do not duplicate.
2. Choose the file path and name following the neighbors (PascalCase components, same folder convention).
3. Define the contract first (copy the Vue or React shape from `references/component-patterns.md`): typed props with defaults, emitted events (Vue `defineEmits`) or callback props (React), and slots or children.
4. Write semantic markup: `button` for actions, `a` for navigation, `label` bound to inputs, headings in order, landmarks where needed.
5. Style using existing tokens and utilities only, mobile-first; no hardcoded colors, spacing, or strings.
6. Keep state minimal: derive values (Vue `computed`, React plain expressions or `useMemo` when costly); lift shared state; no side effects in render or template.
7. Implement all states: loading, empty, error, disabled, and success where relevant. Use the state table in `references/component-patterns.md`; for dialogs, tabs, menus, and comboboxes use its keyboard map and dialog checklist.
8. Handle events: never mutate props; emit or call back. Clean up listeners, timers, and subscriptions on unmount.
9. Accessibility: visible `:focus-visible`, keyboard operation (Enter, Space, Escape, arrows for composite widgets), focus management for dialogs, ARIA only when no native element fits, text contrast at least 4.5:1.
10. Move user-facing strings to i18n if the project has it.
11. Reserve space for images and async content (width/height or aspect-ratio) to avoid layout shift; lazy-load heavy parts.
12. Register or export the component per project convention (barrel file, auto-import in Nuxt, story file only if the repo already uses them).

## Verification
- Walk through `references/review-checklist.md` and tick every line before writing the Output block.
- Run the project scripts that exist in `package.json`: lint, typecheck (`vue-tsc --noEmit` or `tsc --noEmit`), build.
- Run the dev server and view the component at about 360px and 1280px widths; test with keyboard only (Tab, Shift+Tab, Enter, Escape).
- Check the browser console for warnings and hydration errors.
- Run `git diff --stat` and confirm only intended files changed.
- Do not write or edit test files unless the user asks.

## Output
```
Component: <path>
Contract: props <list>; events <list>; slots <list>
States covered: <list>
Reused: <existing components/tokens>
Verified: <commands and viewport/keyboard checks>
Not verified: <items or "none">
```

## Rules
- NEVER mutate props; NEVER put side effects in render or computed.
- NEVER hardcode colors, spacing, or text when tokens or i18n exist.
- NEVER use `v-html` or `dangerouslySetInnerHTML` with unsanitized data.
- NEVER add a dependency without asking.
- ALWAYS use stable keys in lists (ids, not array index for dynamic lists).
- Keep each component single-purpose; split when it exceeds about 200 lines.
- Keep the diff minimal.

## Common mistakes
- Creating a new button or modal when one exists → search first and reuse.
- Using `div` with click handlers → use `button` or `a`.
- Copying props into local state and drifting out of sync → derive or use `v-model` / controlled inputs.
- Skipping error and empty states → render each explicitly.
- Declaring done after the build passes → also run it in the browser at two widths.
