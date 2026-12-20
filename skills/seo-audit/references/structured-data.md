# Structured data (JSON-LD)

Open this file at step 8 of the procedure. Use JSON-LD in a `<script type="application/ld+json">` block rendered in the HTML (not injected after load). Markup must describe content visible on the page.

## Choose the type

| Page | Type | Required properties to include |
|---|---|---|
| Home | `Organization` + `WebSite` | `name`, `url`, `logo`, `sameAs` (real profile URLs) |
| Article / blog post | `Article` or `BlogPosting` | `headline`, `datePublished`, `dateModified`, `author` (`Person` with `name`), `image` |
| Product | `Product` + `Offer` | `name`, `image`, `offers.price`, `offers.priceCurrency`, `offers.availability` |
| Any nested page | `BreadcrumbList` | `itemListElement` with `position`, `name`, `item` |
| FAQ visible on page | `FAQPage` | `mainEntity` of `Question` with `acceptedAnswer` (the Q&A must be visible) |
| Local business | `LocalBusiness` | `name`, `address` (`PostalAddress`), `telephone`, `openingHoursSpecification` |
| Software | `SoftwareApplication` | `name`, `applicationCategory`, `operatingSystem` |

## Template

```json
{
  "@context": "https://schema.org",
  "@graph": [
    { "@type": "Organization", "@id": "https://example.com/#org", "name": "Example", "url": "https://example.com/", "logo": "https://example.com/logo.png", "sameAs": ["https://github.com/example"] },
    { "@type": "WebSite", "@id": "https://example.com/#site", "url": "https://example.com/", "name": "Example", "publisher": { "@id": "https://example.com/#org" } },
    { "@type": "BreadcrumbList", "itemListElement": [
      { "@type": "ListItem", "position": 1, "name": "Home", "item": "https://example.com/" },
      { "@type": "ListItem", "position": 2, "name": "Guides", "item": "https://example.com/guides" }
    ] }
  ]
}
```

## Validation steps

1. Extract the rendered block: `curl -sL <url> | grep -o '<script type="application/ld+json">.*</script>'` (multi-line blocks: use `python3 scripts/seo-check.py <url>`, which reports `jsonld_types` and `jsonld_invalid`).
2. Parse JSON: `node -e "JSON.parse(require('fs').readFileSync('<file>','utf8'))"`.
3. Confirm every URL is absolute and returns 200; dates are ISO 8601; prices are numbers as strings without currency symbols.
4. Compare values with the visible page: name, price, rating, dates must match.
5. If external validators (Rich Results Test, Schema Markup Validator) cannot be run, say "not validated externally".

## Do not

- Mark up content that is not on the page (hidden FAQ, fake ratings, invented reviews).
- Add `aggregateRating` without real, visible, first-party reviews.
- Duplicate the same entity with conflicting data in several blocks; use `@id` references.
- Hand-write per-page JSON in many files when a layout component can build it from page data. Escape `<` as `\u003c` when serializing user-controlled strings into the script tag.

## Open Graph and social tags (companion)

```html
<meta property="og:title" content="..."><meta property="og:description" content="...">
<meta property="og:image" content="https://example.com/og.png"><meta property="og:url" content="https://example.com/page">
<meta name="twitter:card" content="summary_large_image">
```
Image: absolute URL, about 1200x630, under about 5 MB.
