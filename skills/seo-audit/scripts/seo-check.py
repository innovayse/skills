#!/usr/bin/env python3
"""Fetch a URL as a crawler and report SEO signals found in the raw HTML. Read-only (GET/HEAD only)."""
import argparse
import json
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from html.parser import HTMLParser

UA = "Mozilla/5.0 (compatible; SeoCheck/1.0)"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


def fetch(url, method="GET", follow=True, ua=UA, timeout=20):
    req = urllib.request.Request(url, method=method, headers={"User-Agent": ua})
    opener = urllib.request.build_opener() if follow else urllib.request.build_opener(NoRedirect)
    try:
        r = opener.open(req, timeout=timeout)
        return r.status, dict(r.headers), r.read() if method == "GET" else b"", r.geturl()
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), b"", url
    except Exception as e:  # network errors
        return 0, {"error": str(e)}, b"", url


class Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.title = ""
        self._in_title = False
        self.metas, self.links, self.h, self.ld = [], [], [], []
        self.imgs = self.imgs_noalt = self.imgs_nosize = 0
        self.lang = None
        self._cur = None
        self._buf = []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "html":
            self.lang = a.get("lang")
        elif tag == "title":
            self._in_title = True
        elif tag == "meta":
            self.metas.append(a)
        elif tag == "link":
            self.links.append(a)
        elif tag in ("h1", "h2", "h3", "h4", "h5", "h6"):
            self._cur, self._buf = tag, []
        elif tag == "img":
            self.imgs += 1
            if "alt" not in a:
                self.imgs_noalt += 1
            if not (a.get("width") and a.get("height")):
                self.imgs_nosize += 1
        elif tag == "script" and a.get("type") == "application/ld+json":
            self._cur, self._buf = "ld", []

    def handle_endtag(self, tag):
        if tag == "title":
            self._in_title = False
        elif tag == self._cur:
            text = "".join(self._buf).strip()
            (self.ld if tag == "script" else self.h).append(text if tag == "script" else (tag, text))
            self._cur = None
        elif tag == "script" and self._cur == "ld":
            self.ld.append("".join(self._buf).strip())
            self._cur = None

    def handle_data(self, data):
        if self._in_title:
            self.title += data
        if self._cur:
            self._buf.append(data)


def meta(p, key, val):
    for m in p.metas:
        if m.get(key, "").lower() == val:
            return m.get("content")
    return None


def main():
    ap = argparse.ArgumentParser(description="Report SEO signals for a URL from raw HTML (no JS execution).")
    ap.add_argument("url", help="page URL, e.g. https://example.com/")
    ap.add_argument("--json", action="store_true", help="print JSON instead of text")
    args = ap.parse_args()
    url = args.url
    if not re.match(r"^https?://", url):
        sys.exit("error: url must start with http:// or https://")

    r = {"url": url, "issues": []}
    iss = r["issues"].append

    # redirect chain, one hop at a time
    chain, cur = [], url
    for _ in range(6):
        st, hd, _, _ = fetch(cur, "HEAD", follow=False)
        chain.append((cur, st))
        loc = hd.get("Location") or hd.get("location")
        if st in (301, 302, 303, 307, 308) and loc:
            cur = urllib.parse.urljoin(cur, loc)
        else:
            break
    r["redirect_chain"] = chain
    if len(chain) > 2:
        iss("redirect chain longer than 1 hop")
    if chain[-1][1] != 200:
        iss(f"final status {chain[-1][1]}")

    st, hd, body, final = fetch(url)
    r["final_url"], r["status"] = final, st
    r["x_robots_tag"] = hd.get("X-Robots-Tag")
    if r["x_robots_tag"] and "noindex" in r["x_robots_tag"].lower():
        iss("X-Robots-Tag contains noindex")
    p = Page()
    p.feed(body.decode("utf-8", "replace"))
    r["title"] = p.title.strip()
    r["title_len"] = len(r["title"])
    desc = meta(p, "name", "description")
    r["description_len"] = len(desc) if desc else 0
    r["robots_meta"] = meta(p, "name", "robots")
    r["lang"] = p.lang
    canon = [l.get("href") for l in p.links if (l.get("rel") or "").lower() == "canonical"]
    r["canonical"] = canon
    r["h1_count"] = sum(1 for t, _ in p.h if t == "h1")
    r["headings"] = [f"{t}: {x[:60]}" for t, x in p.h[:15]]
    r["og"] = {k: meta(p, "property", k) for k in ("og:title", "og:description", "og:image", "og:url")}
    r["twitter_card"] = meta(p, "name", "twitter:card")
    r["hreflang"] = [(l.get("hreflang"), l.get("href")) for l in p.links if (l.get("rel") or "").lower() == "alternate" and l.get("hreflang")]
    r["images"] = {"total": p.imgs, "no_alt": p.imgs_noalt, "no_size": p.imgs_nosize}
    r["body_bytes"] = len(body)

    bad_ld = 0
    types = []
    for blob in p.ld:
        try:
            d = json.loads(blob)
            for node in (d if isinstance(d, list) else d.get("@graph", [d])):
                types.append(node.get("@type") if isinstance(node, dict) else None)
        except Exception:
            bad_ld += 1
    r["jsonld_types"], r["jsonld_invalid"] = types, bad_ld

    if not r["title"]:
        iss("missing title")
    elif not 30 <= r["title_len"] <= 65:
        iss(f"title length {r['title_len']} outside ~30-60")
    if not desc:
        iss("missing meta description")
    elif not 70 <= r["description_len"] <= 170:
        iss(f"description length {r['description_len']} outside ~70-160")
    if r["h1_count"] != 1:
        iss(f"h1 count is {r['h1_count']}, expected 1")
    if not canon:
        iss("missing canonical")
    elif len(canon) > 1:
        iss("multiple canonical links")
    elif not canon[0].startswith("http"):
        iss("canonical is not absolute")
    if r["robots_meta"] and "noindex" in r["robots_meta"].lower():
        iss("meta robots contains noindex")
    if not p.lang:
        iss("html lang missing")
    if not r["og"]["og:title"] or not r["og"]["og:image"]:
        iss("Open Graph title or image missing")
    if bad_ld:
        iss(f"{bad_ld} JSON-LD block(s) fail to parse")
    if len(body) < 2000 or (not p.h and p.imgs == 0):
        iss("raw HTML has very little content: possible client-side rendering")
    if p.imgs_noalt:
        iss(f"{p.imgs_noalt} img without alt")

    origin = "{0.scheme}://{0.netloc}".format(urllib.parse.urlparse(final))
    rs, _, rb, _ = fetch(origin + "/robots.txt")
    rtxt = rb.decode("utf-8", "replace")
    r["robots_txt"] = {"status": rs, "has_sitemap": bool(re.search(r"(?im)^sitemap:", rtxt)),
                       "disallow_all": bool(re.search(r"(?im)^disallow:\s*/\s*$", rtxt))}
    if rs != 200:
        iss(f"robots.txt status {rs}")
    if r["robots_txt"]["disallow_all"]:
        iss("robots.txt contains 'Disallow: /' (check which user-agent block)")
    if rs == 200 and not r["robots_txt"]["has_sitemap"]:
        iss("robots.txt has no Sitemap line")

    if args.json:
        print(json.dumps(r, indent=2, default=str))
    else:
        for k, v in r.items():
            if k != "issues":
                print(f"{k}: {v}")
        print("ISSUES:" if r["issues"] else "ISSUES: none")
        for i in r["issues"]:
            print(f"  - {i}")


if __name__ == "__main__":
    main()
