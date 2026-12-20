---
name: local-search
description: Finds places such as cafes, shops and services near a location without any map API key, using web search, page reads and the browser. Use when asked "where to eat/buy/find X near Y", "best X in <city>", opening hours or ratings. Not for routing or directions.
---

# Local search

Outcome: a short, verified table of real places near the requested location, with sources.

## Inputs to collect

- What: the kind of place (cafe, pharmacy, car service) and any filter (open now, vegan, price, rating).
- Where: city and district or landmark. If the request has no city, ask once: "Which city and area?" Do not guess.
- Language: answer in the person's language; search in English and in the local language when results are thin.
- Tools available: `web_search`, `web_read`, and `browser_open` only if a browser is available on this computer.

## Procedure

1. Build the query: `<what> near <landmark or district> <city> rating hours`. Example: `cafe near Cascade Yerevan rating hours`.
2. Run `web_search` with that query. If fewer than 3 relevant places come back, run a second query in the local language or with the district name instead of the landmark.
3. Run `web_read` on 2-3 of the best result pages, in this order of preference: Google Maps, Yandex Maps, 2GIS, TripAdvisor, the place's own site. Extract name, address, rating, review count, hours and URL.
4. If the person needs current data (open now, today's hours) and `browser_open` is available: open `https://www.google.com/maps/search/<what>+near+<place>+<city>` (URL-encode spaces as `+`) and read the result list.
5. Merge the candidates by name and address. Keep a place only when its address is confirmed by at least one source page.
6. Rank by relevance to the filter, then by rating weighted by review count (a 4.6 from 900 reviews beats a 5.0 from 4).
7. Keep 5-8 places unless the person asked for more.

## Bundled files

- `references/sources.md`: open when choosing which pages to read, or when a source blocks reading.

## Verification

- Every row has an address taken from a page you read, not from memory.
- Every rating shows its review count, or `n/a` when the source has none.
- Every row has a working link to the page the data came from.

## Output

```
| Name | Address | Rating (reviews) | Hours | Link |
|------|---------|------------------|-------|------|
| ...  | ...     | 4.6 (912)        | 09:00-23:00 | [Maps](...) |

Hours change often: check before you go. Sources: <site names>.
```

At most 5 columns. One line under the table at most, plus the sources.

## Rules

- NEVER invent a place, address, rating, phone number or hours. Missing data is `n/a`.
- NEVER keep a place whose address you could not confirm.
- NEVER ask for or use a map API key; this skill needs none.
- MUST say that hours should be checked before going.
- MUST cite the sources used.

## Common mistakes

- Searching without a city → ask for the city first.
- Copying ratings from a search snippet only → read the page and take the rating with its review count.
- Listing chains far from the landmark → check the address is in the requested area.
- Mixing data of two branches of one chain → keep the branch whose address matches the area.
