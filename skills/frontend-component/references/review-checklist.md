# Component review checklist

Open this file at the Verification step. Tick every line before writing the Output block. Mark a line "n/a" only with a reason.

## Contract
- [ ] Props are typed; optional props have defaults.
- [ ] Event or callback names follow neighbors (`update:modelValue`, `onChange`, ...).
- [ ] No prop is mutated; no prop is copied into state without a sync rule.
- [ ] Public surface is minimal: nothing exported that callers do not need.

## Markup and accessibility
- [ ] `button` for actions, `a href` for navigation; no clickable `div`/`span`.
- [ ] Every input has a bound `label`; icon-only controls have an accessible name.
- [ ] Heading levels do not skip; landmarks are not duplicated.
- [ ] Tab order follows visual order; no positive `tabindex`.
- [ ] Focus ring is visible via `:focus-visible`.
- [ ] Dialogs trap and restore focus; Escape closes.
- [ ] Text contrast >= 4.5:1; meaning is not color-only.

## Styling
- [ ] Only existing tokens/utilities; no hex, no magic pixel values.
- [ ] Mobile-first; checked at 360px and 1280px.
- [ ] Images and async areas reserve space (width/height or aspect-ratio).

## Behavior
- [ ] Loading, empty, error, disabled (and success) states render.
- [ ] Listeners, timers, observers cleaned up on unmount.
- [ ] No side effects in render, template, or `computed`.
- [ ] Lists use stable keys.

## Text
- [ ] User-facing strings use i18n when the project has it (including `aria-label`, `title`, `placeholder`, `alt`).
- [ ] No `v-html` / `dangerouslySetInnerHTML` with unsanitized input.

## Project hygiene
- [ ] Lint, typecheck, build pass (commands from `scripts/detect-frontend.sh` output).
- [ ] No console warnings or hydration mismatches in the browser.
- [ ] `git diff --stat` shows only intended files; no new dependency.
- [ ] No test or story files created unless asked.

## Hydration pitfalls (Nuxt / Next)
- Server and client must render the same first output. Move `window`, `localStorage`, `Math.random()`, `Date.now()` into `onMounted` / `useEffect`.
- In Nuxt wrap client-only widgets with `<ClientOnly>`; in Next use dynamic import with `ssr: false` only when unavoidable.
- Use `useId()` (React) or `useId()` (Vue 3.5+) for generated ids, not random strings.
