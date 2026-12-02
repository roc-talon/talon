#!/usr/bin/env python3
"""Read the public release PAGES (no API quota) of every repo in .tmp/package-channels/repos.txt: tag, badges, time, notes.
For a release with the badge Pre-release or a '-' after the version in the tag, also the asset names (expanded_assets).
Writes .tmp/package-channels/html.json. Pages are cached. 1 request a second."""
import json, pathlib, re, time, html as H, urllib.request, urllib.error, sys
root = pathlib.Path(__file__).resolve().parents[2] / ".tmp/package-channels"
cache = root / "html"; cache.mkdir(exist_ok=True)
def get(path):
    f = cache / re.sub(r"[^A-Za-z0-9._-]+", "__", path)
    if f.exists(): return f.read_text()
    time.sleep(1)
    try: t = urllib.request.urlopen(urllib.request.Request("https://github.com/" + path, headers={"User-Agent": "research"}), timeout=60).read().decode()
    except urllib.error.HTTPError as e:
        if e.code in (403, 429): sys.exit(f"stopped: {e.code} {path}")
        t = f"HTTP {e.code}"
    f.write_text(t); return t
bundle = re.compile(r"\b([1-9A-HJ-NP-Za-km-z]{40,44}\.tar\.(?:zst|gz|br))\b")
out = {}
for repo in (root / "repos.txt").read_text().split():
    rels, seen = [], set()
    for page in range(1, 12):
        h = get(f"{repo}/releases?page={page}")
        secs = re.split(r'data-release-anchor="', h)[1:]
        new = 0
        for s in secs:
            m = re.search(r"/releases/tag/([^\"?#]+)\"", s)
            if not m: continue
            tag = H.unescape(m[1])
            if tag in seen: continue
            seen.add(tag); new += 1
            t = re.search(r'released this\s*<relative-time[^>]*datetime="([^"]+)"', s) or re.search(r'datetime="([^"]+)"', s)
            body = re.search(r'markdown-body[^>]*>(.*?)</div>', s, re.S)
            r = {"tag": tag, "pre": "Label--warning" in s and ">Pre-release<" in s, "latest": bool(re.search(r">Latest</span>", s)),
                 "immutable": ">Immutable" in s or "Immutable release" in s, "at": t and t[1],
                 "title": (lambda x: H.unescape(x[1]).strip() if x else "")(re.search(r"/releases/tag/[^>]*>([^<]*)<", s)),
                 "body": H.unescape(re.sub(r"<[^>]+>", "", body[1]))[:1500] if body else ""}
            if r["pre"] or re.search(r"\d-[A-Za-z]", tag): r["assets"] = sorted(set(bundle.findall(get(f"{repo}/releases/expanded_assets/{tag}"))))
            rels.append(r)
        if not new: break
        if f"page={page+1}" not in h: break
    out[repo] = rels
    (root / "html.json").write_text(json.dumps(out, indent=1))
print(len(out), "repos", sum(map(len, out.values())), "releases")
