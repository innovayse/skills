# Formatting, RTL, expansion, and parity checks

Open this file at step 7 (formatting), step 8 (new locale), step 9 (parity checks), and step 10 (layout).

## Intl formatting

```js
new Intl.DateTimeFormat(locale, { dateStyle: 'medium' }).format(date)
new Intl.NumberFormat(locale, { style: 'currency', currency: 'EUR' }).format(12.5)
new Intl.NumberFormat(locale, { notation: 'compact' }).format(12500)
new Intl.PluralRules(locale).select(n)            // 'one' | 'few' | 'many' | 'other' ...
new Intl.ListFormat(locale, { type: 'conjunction' }).format(['a', 'b', 'c'])
new Intl.RelativeTimeFormat(locale, { numeric: 'auto' }).format(-1, 'day')
```
- Pass the active locale, not a literal. Currency code comes from data, not from the locale.
- Store dates as ISO 8601 or timestamps; format only at render time. Specify `timeZone` when the server and client differ.
- Library helpers (`$d`, `$n`, `useFormatter`, `Carbon::translatedFormat`, `number_format` with locale config) are acceptable when the project uses them.

## Parity checks

| Format | Command |
|---|---|
| JSON locale files | `python3 scripts/i18n-diff.py locales/en.json` (compares every other `*.json` in the folder) or pass files explicitly |
| JSON, ad hoc | `node -e "const f=(o,p='')=>Object.entries(o).flatMap(([k,v])=>typeof v==='object'&&v?f(v,p+k+'.'):[p+k]);const a=new Set(f(require('./en.json')));const b=new Set(f(require('./de.json')));console.log([...a].filter(k=>!b.has(k)),[...b].filter(k=>!a.has(k)))"` |
| YAML | convert with `python3 -c "import yaml,json,sys;print(json.dumps(yaml.safe_load(open(sys.argv[1]))))" file.yml` then diff keys |
| Laravel PHP arrays | `php -r '$a=require "lang/en/x.php";$b=require "lang/de/x.php";print_r(array_diff_key($a,$b));print_r(array_diff_key($b,$a));'` |
| PO | `msgcmp --use-untranslated de.po messages.pot` (gettext tools) |
| Unused keys | for each key `grep -rn "<key>" src app resources --include=*.vue --include=*.ts --include=*.tsx --include=*.php`; remove only at zero hits and no dynamic key building (`t(\`prefix.${x}\`)`) |

Find hardcoded text with `scripts/find-hardcoded.sh <paths>`; it is heuristic, so read each hit.

## Adding a locale: checklist

1. Add the code to the config list (and `iso`, `dir`, `file` fields if the library uses them).
2. Create the locale file with every key from the default; translate or copy and list as "Needs translation".
3. Register the locale in the switcher, routing, sitemap/hreflang, and date/number formatter setup.
4. Set `<html lang="xx">`; set `dir="rtl"` for ar, he, fa, ur. Use logical CSS properties (`margin-inline-start`) so layout mirrors.
5. Load a font that covers the script (Armenian, Cyrillic, Arabic, CJK) and confirm the fallback stack renders it.
6. Check that the default-locale fallback is configured so a missing key shows text instead of the raw key.

## Text expansion

| Language vs English | Typical length change |
|---|---|
| German, Finnish, Russian | +20% to +40% |
| French, Spanish, Armenian | +15% to +30% |
| Chinese, Japanese, Korean | -30% width, taller glyphs |

Avoid fixed widths and heights on buttons, tabs, and table headers; allow wrapping or use `min-width`. Test with the longest locale at 360px.

## Translation rules

- Keep placeholders and tags byte-identical: `{name}`, `{{count}}`, `:attribute`, `%s`, `<b>`, `<0>`.
- Keep brand names, code, URLs, and keys untranslated.
- Preserve punctuation conventions of the target language (spacing before `:` in French, guillemets, Armenian `։`).
- If unsure of a translation, copy the default text and report the key; do not silently machine-fill.
