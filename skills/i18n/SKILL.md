---
name: i18n
description: Adds or updates translations and localization across all supported locales, replacing hardcoded strings. Use when adding user-facing text, adding a new language, fixing missing keys, or formatting dates, numbers and plurals. Not for general copy editing (write-docs).
---

# Internationalization

Outcome: every user-facing string goes through the project's i18n system, all supported locales have identical key sets, and the build passes.

## Inputs to collect
- Detect the library: read `package.json` / `composer.json` for `next-intl`, `react-i18next`, `i18next`, `vue-i18n`, `@nuxtjs/i18n`, `svelte-i18n`, `laravel-lang`, `gettext`, `flutter_localizations`.
- Locate locale files: `git ls-files | grep -Ei 'locales?/|i18n|lang/|messages|translations'`.
- Read the config for default locale, supported locales and fallback.
- Read the change scope with `git diff --stat` if editing existing work.
- Ask the user only for: translations of a new language when no source exists, or which locales are in scope when config is ambiguous. Never ask for the key naming convention; copy the existing one.

## Procedure
1. Use `references/library-cheatsheet.md` to map the detected library to its file format, call syntax, interpolation and plural syntax. Open one existing locale file and note format (JSON, YAML, PHP array, PO, ARB), nesting style and key naming (for example `feature.component.label`).
2. Run `scripts/find-hardcoded.sh <paths>` for candidates (heuristic; review each hit). Then grep manually for more. Find hardcoded strings in scope: grep JSX/templates for text between tags and for `placeholder=`, `title=`, `alt=`, `aria-label=`, toast and error messages.
3. For each string, create a key following the existing convention; place it in the default locale file first. Use interpolation (`{name}`) instead of concatenation.
4. For counts use the library's plural syntax (ICU or `_one`/`_other`); never build plurals with `s`.
5. Add the same key to every supported locale file. If you can translate reliably → translate. If not → copy the default text and list the key under "Needs translation".
6. Replace the hardcoded string with the library call (`t('key')`, `$t('key')`, `__('key')`); keep the file's existing import style.
7. Format dates (snippets in `references/formatting-and-checks.md`), numbers, currency and lists with `Intl` APIs or the library's formatters and the active locale; never hardcode separators or date patterns.
8. If adding a new locale, follow the checklist in `references/formatting-and-checks.md`: add it to the config list, create the file with all keys, register routing/switcher entries, set `<html lang>` and `dir` for RTL languages (ar, he, fa).
9. Compare key sets: for JSON run `python3 scripts/i18n-diff.py <default.json> [other.json ...]` (reports missing, extra, empty, untranslated-copy and placeholder mismatches; exit 1 on failure). For other formats see the table in `references/formatting-and-checks.md`. Otherwise use the project's check script (`npm run i18n:check` if present). Remove unused keys only if grep shows zero references.
10. Review long-text layout risk (German, Russian, Armenian expand) and ensure containers do not use fixed widths for translated text.

## Verification
- Key parity: every locale file contains exactly the same keys as the default locale (script output or manual diff shown).
- No leftover hardcoded strings in the changed files (re-run grep from step 2).
- Run the project build and typecheck (`npm run build`, `npx tsc --noEmit`, or equivalent); both must pass.
- Valid syntax in each edited locale file (JSON parses, YAML loads).

## Output
```
i18n change: <scope>
Locales: <list>, default: <locale>
Keys added/changed: <count> in <files>
Needs translation: <locale: keys> or none
Verification: <key parity result, build result>
```

## Rules
- MUST keep key sets identical across all supported locales.
- MUST preserve placeholders and HTML tags exactly in translations.
- MUST use UTF-8 and keep each file's existing formatting and key order.
- NEVER leave a key present in one locale and missing in another.
- NEVER translate brand names, code identifiers, URLs or keys themselves.
- NEVER edit test files.
- NEVER machine-fill a locale silently; report untranslated copies.

## Common mistakes
- Concatenating translated fragments → use one key with interpolation.
- Adding the key only to the default locale → add it to all locales.
- Hardcoding `en-US` date or currency format → use the active locale with `Intl`.
- Renaming keys without updating all usages → grep the old key across the repo.
- Translating dynamic placeholders (`{count}`) → keep them unchanged.
