---
name: seo-audit
description: Runs a technical and on-page SEO audit of a site or page and applies prioritized fixes. Use when asked to audit SEO, fix indexing, meta tags, sitemap, robots.txt, structured data or canonical. Not for UI accessibility (accessibility-audit) or general speed work (performance).
---

# SEO Audit

Outcome: crawlability, indexability, metadata, structured data and page speed signals are checked, fixes are applied or listed by priority, and results are verified against real output.

## Inputs to collect
- Target: URL(s) from the user, or the local project. Run `ls` and read `package.json` / `composer.json` to detect the framework (Next.js, Nuxt, Astro, Laravel, static) and rendering mode (SSR, SSG, CSR).
- Locate SEO files: `git ls-files | grep -Ei 'robots|sitemap|layout|head|seo|metadata'`.
- Ask the user only for the canonical production domain and target markets/languages if they cannot be found in config.

## Procedure
1. Run `python3 scripts/seo-check.py <url>` first. It follows redirects hop by hop and reports status, title and description length, canonical, `h1` count, robots meta and header, hreflang, Open Graph, JSON-LD types and validity, image alt counts, robots.txt, and a raw-HTML size warning. Use `--json` for structured output. Then confirm details manually. Fetch the page as a crawler: `curl -sIL <url>` for status, redirects and headers; `curl -sL -A "Googlebot" <url>` for HTML. If main content is missing from the raw HTML → flag client-side rendering as a critical issue.
2. Check status and redirects: final status 200; no redirect chains longer than 1 hop; http redirects to https; one canonical host (www or apex).
3. Check `robots.txt` (`curl -s <origin>/robots.txt`): no accidental `Disallow: /`, sitemap line present, CSS/JS not blocked.
4. Check `sitemap.xml`: valid XML, only canonical 200 URLs, no `noindex` URLs, `lastmod` accurate.
5. Check indexing signals per page: `<meta name="robots">` and `X-Robots-Tag` do not block indexable pages; `<link rel="canonical">` is absolute and self-referencing; no staging `noindex` leaking to production or the reverse.
6. Check metadata: unique `<title>` (about 30-60 chars) and `meta description` (about 70-160 chars) per page; one `h1`; logical heading order; `<html lang>`; Open Graph and Twitter tags (`og:title`, `og:description`, `og:image` absolute URL).
7. Check multilingual: `hreflang` set is reciprocal, includes self and `x-default`, URLs are canonical.
8. For types, required properties, a template, and validation steps read `references/structured-data.md`. Check structured data: find JSON-LD (`grep -r "application/ld+json"`); confirm valid JSON and correct types (Organization, WebSite, Article, Product, BreadcrumbList); content matches visible page.
9. Check content signals: descriptive internal link text, images have `alt`, `width`/`height` set, modern formats, no broken internal links (check with `curl -s -o /dev/null -w "%{http_code}"` on sampled links).
10. Check performance signals: if `npx lighthouse <url> --only-categories=seo,performance --output=json --quiet --chrome-flags="--headless"` works → run it and record LCP, INP, CLS. If unavailable, mark as not measured.
11. Rank findings using the severity table and framework fix locations in `references/seo-checklist.md`. Rank findings: Critical (blocks indexing), High (wrong canonical, missing titles), Medium, Low. Apply fixes for items in the repo, smallest diff first. Fix at the template/layout level, not per page, where possible.
12. Re-run the failed checks from steps 1-9.

## Verification
- Re-run the relevant `curl` or Lighthouse commands; each fixed item must now pass.
- Run the project build (`npm run build` or equivalent) and confirm it succeeds.
- Validate each changed JSON-LD block parses: `node -e "JSON.parse(require('fs').readFileSync('<file>','utf8'))"` for standalone files, or inspect rendered output via `curl`.

## Output
```
SEO audit: <url or project>
Critical (N): <issue> - <evidence> - <fix applied or proposed>
High (N): ...
Medium/Low (N): ...
Not measured: <items and why>
Verification: <commands and results>
```

## Rules
- MUST base every finding on observed output (curl response, file content, tool result); cite it.
- MUST work at the template level for site-wide tags.
- NEVER promise rankings or traffic outcomes.
- NEVER change `robots.txt` or add `noindex`/`Disallow` without stating the effect to the user first.
- NEVER keyword-stuff or add hidden text.
- NEVER overwrite production content or URLs without asking; URL changes require 301 redirects.

## Common mistakes
- Auditing the browser-rendered DOM only → also check raw HTML from `curl`.
- Canonical pointing to a redirecting or noindex URL → point to the final 200 indexable URL.
- Same title/description on every page → generate from page data in the layout.
- Adding schema that does not match visible content → remove or align it.
- Claiming Core Web Vitals pass without measurement → mark "not measured".
