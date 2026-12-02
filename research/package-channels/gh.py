#!/usr/bin/env python3
"""Cached, unauthenticated GitHub API reads.  gh.py <path> [<path> ...]
Follows rel=next. Cache: .tmp/package-channels/api/<path>.json + .etag; a cached page is not asked again
unless --refresh (then If-None-Match is sent). Stops when fewer than KEEP requests are left."""
import json, pathlib, re, sys, time, urllib.request, urllib.error
root = pathlib.Path(__file__).resolve().parents[2]
api = root / ".tmp/package-channels/api"; api.mkdir(parents=True, exist_ok=True)
KEEP = 3
def get(path, refresh=False):
    out, url = [], "https://api.github.com/" + path
    while url:
        key = re.sub(r"[^A-Za-z0-9._-]+", "__", url.removeprefix("https://api.github.com/"))
        f, m = api / (key + ".json"), api / (key + ".meta")
        meta = json.loads(m.read_text()) if m.exists() else {}
        if not f.exists() or refresh:
            h = {"User-Agent": "research", "Accept": "application/vnd.github+json"}
            if meta.get("etag") and f.exists(): h["If-None-Match"] = meta["etag"]
            try:
                r = urllib.request.urlopen(urllib.request.Request(url, headers=h), timeout=60)
                f.write_bytes(r.read())
                left = int(r.headers.get("x-ratelimit-remaining", 99))
                nxt = re.search(r'<([^>]+)>; rel="next"', r.headers.get("Link") or "")
                meta = {"etag": r.headers.get("ETag"), "next": nxt and nxt[1], "left": left, "at": int(time.time())}
                m.write_text(json.dumps(meta))
                print(url, "200 left", left, file=sys.stderr)
                if left <= KEEP and meta["next"]: sys.exit("limit reached")
            except urllib.error.HTTPError as e:
                if e.code == 304: pass
                else:
                    print(url, e.code, file=sys.stderr)
                    if e.code in (403, 429): sys.exit("limit reached")
                    return None
        d = json.loads(f.read_text())
        if isinstance(d, list): out += d
        else: return d
        url = meta.get("next")
    return out
if __name__ == "__main__":
    for p in [a for a in sys.argv[1:] if a != "--refresh"]:
        d = get(p, "--refresh" in sys.argv)
        print(p, len(d) if d is not None else None)
