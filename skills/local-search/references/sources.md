# Sources for local search

Read pages in this order. Take each field from the most reliable source that has it.

| Source | Good for | Notes |
|--------|----------|-------|
| Google Maps (`google.com/maps/place/...`) | Address, rating, review count, hours, category | Best coverage worldwide. Plain page reads can be thin; the browser gives the full list. |
| Google Maps search (`google.com/maps/search/<query>`) | List of nearby places | Open with `browser_open`; read names, ratings and addresses from the list. |
| Yandex Maps (`yandex.com/maps/...`) | Address, rating, hours | Strong in Armenia, Russia, Central Asia. |
| 2GIS (`2gis.com`) | Address, hours, phone | Strong in Russia, Kazakhstan and some other CIS cities. |
| TripAdvisor | Rating, reviews, price level | Mostly restaurants, cafes and attractions. |
| The place's own site or social page | Hours, menu, phone | Most current for hours; may lack ratings. |
| Local directories and city guides | Candidates | Use to find names, then confirm the address elsewhere. |

## Query patterns

- `<what> near <landmark> <city> rating hours`
- `<what> <district> <city> open now`
- `best <what> <city> <district> reviews`
- The same query in the local language, for example Russian or Armenian for Yerevan.

## When a source blocks reading

- Page returns a consent wall or empty content → try the next source in the table.
- Google Maps page is empty in `web_read` → use `browser_open` if available, otherwise rely on Yandex Maps, 2GIS or TripAdvisor.
- Only one source confirms a place → keep it, and name that source in the link column.

## Field rules

- Address: street and number as the source shows it; add the district when the source has it.
- Rating: one decimal, with review count in parentheses.
- Hours: today's hours when known, otherwise the weekly range; `n/a` when no source has them.
