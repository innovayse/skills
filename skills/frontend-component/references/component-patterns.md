# Component patterns (Vue 3 / Nuxt and React)

Open this file at step 3 of the procedure (contract) and step 7 (states). Copy the shape, adapt names to the neighbors you read.

## Contract first

Define props, events, and slots before writing markup.

### Vue (script setup, TypeScript)
```vue
<script setup lang="ts">
interface Props {
  label: string
  variant?: 'primary' | 'secondary'
  loading?: boolean
  disabled?: boolean
}
const props = withDefaults(defineProps<Props>(), { variant: 'primary', loading: false, disabled: false })
const emit = defineEmits<{ (e: 'click', event: MouseEvent): void }>()
</script>

<template>
  <button type="button" :disabled="props.disabled || props.loading" :aria-busy="props.loading" @click="emit('click', $event)">
    <slot>{{ props.label }}</slot>
  </button>
</template>
```
- v-model on a custom component: `defineModel<string>()` (Vue 3.4+) or `modelValue` prop + `update:modelValue` emit.
- Never assign to `props.x`. Copy only when you need an editable draft, and reset it with `watch` on the prop.

### React (TypeScript)
```tsx
type Props = {
  label: string
  variant?: 'primary' | 'secondary'
  loading?: boolean
  onClick?: (e: React.MouseEvent<HTMLButtonElement>) => void
} & Omit<React.ButtonHTMLAttributes<HTMLButtonElement>, 'onClick'>

export function Button({ label, variant = 'primary', loading = false, onClick, disabled, ...rest }: Props) {
  return (
    <button type="button" disabled={disabled || loading} aria-busy={loading} onClick={onClick} {...rest}>
      {label}
    </button>
  )
}
```
- Forward the native attributes (`...rest`) so callers can set `aria-*`, `id`, `data-*`.
- Controlled input: `value` + `onChange`. Do not mix with `defaultValue`.

## State coverage table

Render every row that applies. Each state needs distinct markup, not only a color change.

| State | What to render | Accessibility |
|---|---|---|
| loading | skeleton or spinner sized like the final content | `aria-busy="true"` on the region; spinner text via visually hidden label |
| empty | message + next action (button or link) | plain text, not an image alone |
| error | message that says what failed and how to retry | `role="alert"` for new errors; link to field with `aria-describedby` |
| disabled | native `disabled` attribute | do not rely on opacity alone |
| success | confirmation text | `role="status"` for transient messages |

## Async data

- Vue/Nuxt: `useAsyncData` or `useFetch` returns `status`, `error`, `data`; branch the template on them. Give a stable key.
- React: use the project's data library (React Query, SWR, framework loaders) before hand-writing `useEffect` fetches. If you must use `useEffect`, abort in the cleanup (`AbortController`) and ignore stale responses.

## Cleanup pairs

| Setup | Cleanup |
|---|---|
| `addEventListener` | `removeEventListener` in `onBeforeUnmount` / effect return |
| `setInterval`, `setTimeout` | `clearInterval`, `clearTimeout` |
| `IntersectionObserver`, `ResizeObserver` | `.disconnect()` |
| subscriptions, websockets | unsubscribe / `.close()` |

## Dialog and overlay checklist

1. Use native `<dialog>` with `showModal()` when browser support in the project allows; it gives focus trap and Escape for free.
2. Otherwise: `role="dialog"`, `aria-modal="true"`, `aria-labelledby` pointing to the title.
3. Move focus inside on open; restore focus to the trigger on close.
4. Escape closes; clicking the backdrop closes only when no unsaved input exists.
5. Lock body scroll while open; unlock in cleanup.

## Keyboard map for composite widgets

| Widget | Keys |
|---|---|
| tabs | Left/Right move, Home/End jump; selected tab `aria-selected="true"` |
| menu / listbox | Up/Down move, Enter select, Escape close, type-ahead optional |
| combobox | Down opens, Escape closes, Enter commits, `aria-activedescendant` for the highlighted option |
| accordion | Enter/Space toggles `aria-expanded` on the header button |

## List keys

Use a stable id from the data: Vue `:key="item.id"`, React `key={item.id}`. Index keys are acceptable only for static, never-reordered lists.
