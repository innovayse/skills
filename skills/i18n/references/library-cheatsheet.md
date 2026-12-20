# i18n library cheatsheet

Open this file at step 1 (detect library) and step 6 (replace strings). Use the library already in the project; never add a second one.

## Detection

| Dependency | Library | Locale file format | Call |
|---|---|---|---|
| `@nuxtjs/i18n` | Nuxt i18n (vue-i18n) | JSON/YAML in `locales/` or `i18n/locales/` | `$t('key')`, `const { t } = useI18n()` |
| `vue-i18n` | vue-i18n | JSON | `$t('key')`, `t('key')` |
| `next-intl` | next-intl | JSON in `messages/` | `useTranslations('ns')` then `t('key')` |
| `react-i18next` / `i18next` | i18next | JSON in `public/locales/<lng>/<ns>.json` or bundled | `const { t } = useTranslation()` |
| `svelte-i18n` | svelte-i18n | JSON | `$_('key')` |
| Laravel (no package) | `lang/` | PHP arrays `lang/<loc>/<file>.php` or `lang/<loc>.json` | `__('file.key')`, `@lang('file.key')`, `trans_choice` |
| gettext | PO/MO | `.po` | `_('text')` / `gettext('text')` |
| Flutter | ARB | `lib/l10n/app_<loc>.arb` | `AppLocalizations.of(context)!.key` |

## Interpolation and plurals

| Library | Interpolation | Plural |
|---|---|---|
| vue-i18n | `"hello": "Hi {name}"` and `t('hello', { name })` | `"item": "no items \| one item \| {count} items"` and `t('item', count)` |
| next-intl (ICU) | `"hello": "Hi {name}"` | `"items": "{count, plural, =0 {No items} one {# item} other {# items}}"` |
| i18next | `"hello": "Hi {{name}}"` | keys `item_one`, `item_other` (add `_few`, `_many` where the language requires) and `t('item', { count })` |
| Laravel | `"hello": "Hi :name"` and `__('hello', ['name' => $n])` | `trans_choice('items', $n)` with `"{0} none\|{1} one\|[2,*] :count items"` |
| gettext | `%s`, named via `sprintf` | `ngettext(singular, plural, n)` |

Plural categories differ per language (English: one, other; Russian: one, few, many, other; Armenian: one, other; Arabic has six). Supply every category the target language needs when the library requires explicit forms.

## Rich text

Keep markup out of strings when possible. If needed use the library's component form: vue-i18n `<i18n-t keypath="terms" tag="p"><template #link><a href="/terms">...</a></template></i18n-t>`, next-intl `t.rich('terms', { link: (c) => <a href="/terms">{c}</a> })`, react-i18next `<Trans>`. Do not use `v-html` with translated strings unless the source is trusted and the project already does so.

## Key conventions

- Copy the existing scheme (for example `feature.component.label`). Group by feature or page, not by language of origin.
- Name by meaning, not by wording: `checkout.submit`, not `checkout.placeOrderNow`.
- One key per sentence; never assemble sentences from fragments.
- Reuse a common key (`common.save`, `common.cancel`) when the project has a `common` namespace.

## Routing and switcher

- Nuxt i18n: locales array in `nuxt.config` (`code`, `iso`, `file`, `dir`), `strategy` (`prefix`, `prefix_except_default`, `no_prefix`); use `localePath()` and `switchLocalePath()` for links.
- next-intl: `routing` config + `Link` from the navigation helpers; middleware matcher.
- Laravel: `config/app.php` `locale` and `fallback_locale`; middleware to set `App::setLocale`.
- Add the new locale to the switcher component, sitemap and `hreflang` output if the project generates them.
