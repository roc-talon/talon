"""The two orders that the user proposed on 2026-12-21 (slice 321), on live data. Usage: python3 -I tiers.py <stars.json> <word> ...
Popular: group 1 (a name, a module with a tag or the description, a tag: ranks 1 to 5) before group 2 (description, module only: ranks 6 to 8); in each group stars high to low, then rank, main before sub-packages, key.
Best match: rank, main before sub-packages, key. No search text: Popular is stars, then key; Best match is key."""
import sys
sys.argv = [sys.argv[0]] + sys.argv[1:]
import ratings as R
def popular(p): return (p["r"] > 5, -p["n"], p["r"], bool(p["shown"]), p["key"])
def match(p): return (p["r"], bool(p["shown"]), p["key"])
for w in sys.argv[2:]:
    hit = [{**p, "r": R.rank(p, w)} for p in R.P if R.rank(p, w)]
    R.table(f"{w}: Popular | Best match", [sorted(hit, key=popular), sorted(hit, key=match)], width=50, top=8)
R.table("no search text: Popular | Best match", [sorted(R.P, key=lambda p: (-p["n"], p["key"])), sorted(R.P, key=lambda p: p["key"])], width=50, top=10)
