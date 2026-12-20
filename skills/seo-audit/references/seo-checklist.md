# SEO audit checklist and fix recipes

Open this file at step 5 (indexing signals) and step 11 (ranking and fixing). Findings must cite observed output.

## Severity

| Level | Definition | Examples |
|---|---|---|
| Critical | Page cannot be crawled or indexed | `Disallow: /` in production, `noindex` on live pages, 5xx, content only after JS, canonical to another site |
| High | Wrong URL is indexed or snippet is wrong | canonical to redirect/404, missing or duplicate titles, redirect chains, mixed www/apex, hreflang not reciprocal |
| Medium | Weaker signals | missing description, no OG image, multiple `h1`, missing `alt`, images without dimensions |
| Low | Polish | long title, no `x-default`, trailing slash inconsistency |

## Commands

| Goal | Command |
|---|---|
| Status, redirects, headers | `curl -sIL <url>` |
| Raw HTML as crawler | `curl -sL -A "Googlebot" <url>` |
| One-shot signal report | `python3 scripts/seo-check.py <url>` (add `--json` for machine output) |
| robots.txt | `curl -s <origin>/robots.txt` |
| Sitemap URLs status | `curl -s <origin>/sitemap.xml \| grep -o '<loc>[^<]*' \| sed 's/<loc>//' \| head -20` then `curl -s -o /dev/null -w "%{http_code} %{redirect_url}\n" <loc>` per URL |
| Lighthouse | `npx lighthouse <url> --only-categories=seo,performance --output=json --quiet --chrome-flags="--headless"` |

## Where to fix by framework

| Stack | Site-wide tags |
|---|---|
| Nuxt 3 | `useHead` / `useSeoMeta` in `app.vue` or layouts; `nuxt.config` `app.head`; sitemap and robots via modules already in the project |
| Next.js (app router) | `metadata` / `generateMetadata` in `layout.tsx` and `page.tsx`; `app/sitemap.ts`, `app/robots.ts` |
| Next.js (pages) | `next/head` in `_app` and pages; `next-sitemap` if present |
| Astro | shared `<head>` component in the base layout; `@astrojs/sitemap` |
| Laravel | Blade layout `<head>` with `@yield`/`@stack`; `routes` or package for sitemap; `public/robots.txt` |
| Static HTML | template include or build step; do not edit each page by hand |

Generate titles and descriptions from page data in the layout, with a fallback; never one string for all pages.

## Rules of thumb

- Canonical: absolute URL, self-referencing on indexable pages, same host and scheme as the final 200 URL. Parameter and pagination variants canonicalize to the clean URL unless each is meant to rank.
- Pagination: each page self-canonical; do not canonicalize page 2 to page 1.
- Redirects: use 301 (permanent). Changing a URL requires a 301 from old to new in the same change.
- `noindex` pages must not be in the sitemap and must not be blocked in robots.txt (the crawler must fetch the page to see the tag).
- robots.txt blocks crawling, not indexing; use `noindex` to keep a URL out of results.
- Titles: about 30-60 characters, primary topic first, brand last. Descriptions: about 70-160 characters, accurate summary.
- One `h1` that matches page intent; headings describe content, not styling.
- Internal links use crawlable `<a href>`; link text describes the target.
- Images: `alt`, explicit `width`/`height`, `loading="lazy"` below the fold, never lazy-load the LCP image, modern formats (AVIF, WebP).
- Core Web Vitals targets (75th percentile): LCP <= 2.5 s, INP <= 200 ms, CLS <= 0.1. Report only if measured.

## Multilingual (hreflang)

```html
<link rel="alternate" hreflang="en" href="https://example.com/en/page">
<link rel="alternate" hreflang="hy" href="https://example.com/hy/page">
<link rel="alternate" hreflang="x-default" href="https://example.com/en/page">
```
- Each language version lists all versions including itself; every target returns the reciprocal tag.
- Use codes `language` or `language-REGION` (`en`, `pt-BR`). Each version has a self-canonical.
