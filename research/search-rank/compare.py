"""Compare two orders of the website search on the data of the live registry (read only).
A copy of the rules S-22 to S-25 and S-64 of site/lib/Search.roc, only to choose the rule: the site is the truth.
Usage: python3 -I compare.py <word> ..."""
import json, sys, urllib.request
B = "https://registry.roc-talon.org"
def get(path, body=None):
    r = urllib.request.Request(B + path, data=json.dumps(body).encode() if body else None, headers={"content-type": "application/json", "user-agent": "search-rank"})
    return json.load(urllib.request.urlopen(r, timeout=30))
rel = get("/v1/releases?after=0"); about = {r["name"]: r for r in get("/v1/repos")["repos"]}
new = {}
for r in rel["releases"] + rel["apps"]:
    if not r["yanked"] and not r["withdrawn"] and (r["group"] not in new or r["published_at"] > new[r["group"]]["published_at"]): new[r["group"]] = r
arts = {}
hs = [r["hash"] for r in new.values()]
for i in range(0, len(hs), 20):
    for a in get("/v1/closure", {"groups": [], "hashes": hs[i:i + 20]})["artifacts"]: arts[a["hash"]] = a
P = []
for g, r in new.items():
    _, own, repo, *_ = g.split("/"); shown = g.rsplit("/", 1)[1].rstrip("-"); a = about.get(f"{own}/{repo}".lower(), {})
    P.append(dict(key=f"{own}/{repo}".lower() + (f"/{shown}" if shown else ""), repo=repo.lower(), short=repo.lower().removeprefix("roc-"), shown=shown.lower(), kind=r["kind"], t=r["published_at"],
        mods=[m.lower() for m in arts.get(r["hash"], {}).get("exposed", [])], tags=[t.lower() for t in a.get("tags", [])], words=(a.get("description") or "").lower().split()))
def name(p, w):
    n = [x for x in (p["key"], p["repo"], p["short"], p["shown"]) if x]
    return 1 if w in n else 2 if any(x.startswith(w) for x in n) else 3 if w in p["key"] else 0
def old(p, w):
    return name(p, w) or (4 if w in p["tags"] else 5 if any(w in x for x in p["words"]) else 6 if any(m.startswith(w) for m in p["mods"]) else 0)
def new_(p, w):
    n = name(p, w); tag = w in p["tags"]; desc = any(w in x for x in p["words"]); eq = w in p["mods"]
    return n or (4 if eq and (tag or desc) else 5 if tag else 6 if desc else 7 if eq else 8 if any(m.startswith(w) for m in p["mods"]) else 0)
for w in sys.argv[1:]:
    print(f"\n== {w}")
    o, n = ([(f(p, w), p["key"], p["kind"][:4]) for p in sorted((p for p in P if f(p, w)), key=lambda p: (f(p, w), bool(p["shown"]), -p["t"], p["key"]))][:9] for f in (old, new_))
    for a, b in zip(o, n): print(f"{a[0]} {a[1]:<46} | {b[0]} {b[1]} {b[2]}")
