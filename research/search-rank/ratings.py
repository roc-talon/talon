"""Compare the orders Relevance and Name of the website search before and after the ratings (slice 321) on the data of the live registry (read only).
A copy of the rules S-22 to S-27, S-64 and S-66 of site/lib/Search.roc, only to choose the rule: the site is the truth.
Usage: python3 -I ratings.py <stars.json> <word> ...
<stars.json> is {"owner/repo": count}. When the file does not exist, the script asks GitHub one time for each repository (`gh api repos/<name>`, read only) and writes it.
For each word it prints 3 orders: now (rank, main, newest), A (rank, rating, main, newest), B (rank, main, rating, newest)."""
import json, os, subprocess, sys, urllib.request
BASE = "https://registry.roc-talon.org"
def get(path, body=None):
    r = urllib.request.Request(BASE + path, data=json.dumps(body).encode() if body else None, headers={"content-type": "application/json", "user-agent": "search-rank"})
    return json.load(urllib.request.urlopen(r, timeout=30))
rel = get("/v1/releases?after=0")
about = {r["name"]: r for r in get("/v1/repos")["repos"]}
moved = {r["name"] for r in rel["repos"] if r["state"] == "moved"}
new = {}
for r in rel["releases"] + rel["apps"]:
    if r["repo"] and r["repo"] not in moved and not r["yanked"] and not r["withdrawn"] and (r["group"] not in new or r["published_at"] > new[r["group"]]["published_at"]): new[r["group"]] = r
file = sys.argv[1]
if not os.path.exists(file):
    out = {}
    for name in sorted({r["repo"] for r in new.values()}):
        a = subprocess.run(["gh", "api", f"repos/{name}", "--jq", ".stargazers_count"], capture_output=True, text=True, timeout=30)
        if a.returncode == 0: out[name] = int(a.stdout)
        else: print(f"no count: {name}", file=sys.stderr)
    json.dump(out, open(file, "w"), indent=1)
stars = json.load(open(file))
arts, hs = {}, [r["hash"] for r in new.values()]
for i in range(0, len(hs), 20):
    for a in get("/v1/closure", {"groups": [], "hashes": hs[i:i + 20]})["artifacts"]: arts[a["hash"]] = a
P = {}
for g, r in new.items():
    _, own, repo, *_ = g.split("/"); shown = g.rsplit("/", 1)[1].rstrip("-").removeprefix("roc-"); name = f"{own}/{repo}".lower(); a = about.get(name, {})
    key = name + (f"/{shown.lower()}" if shown else "")
    if key in P and P[key]["t"] >= r["published_at"]: continue
    P[key] = dict(key=key, repo=repo.lower(), short=repo.lower().removeprefix("roc-"), shown=shown.lower(), kind=r["kind"], t=r["published_at"], n=stars.get(name, 0),
        mods=[m.lower() for m in arts.get(r["hash"], {}).get("exposed", [])], tags=[t.lower() for t in a.get("tags", [])], words=(a.get("description") or "").lower().split())
P = list(P.values())
def rank(p, w):
    n = [x for x in (p["key"], p["repo"], p["short"], p["shown"]) if x]
    if w in n: return 1
    if any(x.startswith(w) for x in n): return 2
    if w in p["key"]: return 3
    tag = w in p["tags"]; desc = any(w in x for x in p["words"]); eq = w in p["mods"]
    return 4 if eq and (tag or desc) else 5 if tag else 6 if desc else 7 if eq else 8 if any(m.startswith(w) for m in p["mods"]) else 0
def table(title, orders, width=44, top=10):
    print(f"\n== {title}")
    for i, row in enumerate(zip(*orders)):
        if i < top: print(" | ".join(f"{p.get('r', '')!s:<1} {p['key'][:width - 8]:<{width - 8}} {p['n']:>4}" for p in row))
if __name__ == "__main__":
    print(f"{len(P)} packages, {len({p['key'].rsplit('/', 1)[0] if p['shown'] else p['key'] for p in P})} repositories, {sum(p['short'] != p['repo'] for p in P)} packages with a leading roc-")
    for w in sys.argv[2:]:
        hit = [{**p, "r": rank(p, w)} for p in P if rank(p, w)]
        orders = [sorted(hit, key=k) for k in (
            lambda p: (p["r"], bool(p["shown"]), -p["t"], p["key"]),
            lambda p: (p["r"], -p["n"], bool(p["shown"]), -p["t"], p["key"]),
            lambda p: (p["r"], bool(p["shown"]), -p["n"], -p["t"], p["key"]))]
        table(f"{w}: now | A rating, main | B main, rating", orders)
    table("no search text: now (newest) | rating, newest | rating, main, newest", [sorted(P, key=k) for k in (
        lambda p: (-p["t"], p["key"]), lambda p: (-p["n"], -p["t"], p["key"]), lambda p: (-p["n"], bool(p["shown"]), -p["t"], p["key"]))], top=24)
    table("Name: now (key) | repo, shown, rating | repo without roc-, repo, shown, rating", [sorted(P, key=k) for k in (
        lambda p: p["key"], lambda p: (p["repo"], p["shown"], -p["n"], p["key"]), lambda p: (p["short"], p["repo"], p["shown"], -p["n"], p["key"]))], top=200)
    same = {}
    for p in P: same.setdefault((p["short"], p["shown"]), []).append(f"{p['key']} ({p['n']})")
    print("\n== names of more than one owner (without roc-)"); [print("  ", v) for v in same.values() if len(v) > 1]
