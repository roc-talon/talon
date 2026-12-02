#!/usr/bin/env python3
"""Counts over .tmp/package-channels/html.json (release pages) and registry.json."""
import json, pathlib, re, collections
root = pathlib.Path(__file__).resolve().parents[2] / ".tmp/package-channels"
D = json.loads((root / "html.json").read_text()); reg = {r["repo"] for r in json.loads((root / "registry.json").read_text())["releases"]}
SKIP = {"roc-lang/nightlies", "roc-lang/roc"}
def cls(r):
    t = r["tag"]
    if re.search(r"link(er)?-inputs|macos-interface|runtime-|bootstrap|deps-|sysroot|sdk", t): return "build inputs"
    if re.search(r"\d[-_.]?rc", t, re.I): return "rc"
    if re.search(r"alpha|beta|preview|spike|dev|wip|experimental", t, re.I): return "alpha/wip"
    if re.fullmatch(r"v?\d+\.\d+(\.\d+)?", t): return "plain X.Y.Z"
    if re.search(r"nightly", t): return "nightly"
    return "other"
live = {k: v for k, v in D.items() if v and k not in SKIP}
print("repos read", len(D), "with releases", len(live), "releases", sum(map(len, live.values())), "truncated at 110:", [k for k, v in live.items() if len(v) >= 100])
pre = [(k, r) for k, v in live.items() for r in v if r["pre"]]
print("prereleases", len(pre), "in repos", len({k for k, _ in pre}), collections.Counter(cls(r) for _, r in pre))
new = [(k, r) for k, r in pre if r["at"] and r["at"] >= "2026-06-15"]
print("since 2026-06-15:", len(new), collections.Counter(cls(r) for _, r in new))
for name, S in (("registry", reg), ("all", set(live))):
    v = [(k, r) for k, r in pre if k in S]
    zst = [(k, r) for k, r in v if any(a.endswith(".zst") for a in r.get("assets", []))]
    print(name, "repos", len(S & set(live)), "with a prerelease", len({k for k, _ in v}), "prereleases", len(v), "with a .tar.zst bundle (hidden by R-DI3 only)", len(zst), "in", len({k for k, _ in zst}), collections.Counter(cls(r) for _, r in zst), "exactly one bundle", sum(len([a for a in r["assets"] if a.endswith(".zst")]) == 1 for _, r in zst))
onlypre = [k for k, v in live.items() if all(r["pre"] for r in v if cls(r) != "build inputs") and any(any(a.endswith(".zst") for a in r.get("assets", [])) for r in v)]
print("repos whose bundle releases are all prereleases:", onlypre)
print("\nnot flagged, tag looks like a prerelease:")
for k, v in live.items():
    for r in v:
        if not r["pre"] and cls(r) in ("rc", "alpha/wip"): print("  ", k, r["tag"], r["at"], "latest" if r["latest"] else "", r.get("assets"))
print("\nflagged, tag plain / other:")
for k, r in pre:
    if cls(r) in ("plain X.Y.Z", "other", "alpha/wip", "nightly"): print("  ", k, r["tag"], r["at"], [a[-8:] for a in r.get("assets", [])], "|", r["title"][:60])
print("\nper repo: n, pre by class, newest, notes naming a nightly, naming 0.1.0")
for k, v in sorted(live.items()):
    c = collections.Counter(cls(r) for r in v if r["pre"]); z = [r for r in v if r["at"] and r["at"] >= "2026-06-15"]
    print(f"{k:45} {'R' if k in reg else ' '} n={len(v):3} since-06-15={len(z):3} pre={dict(c)} newest={v[0]['tag'][:30]} {v[0]['at'][:10]} nightly-notes={sum('nightly-20' in r['body'] for r in z)} 0.1.0-notes={sum(bool(re.search(r'[Rr]oc.{0,20}0\.1\.0', r['body'])) for r in z)} imm={sum(r['immutable'] for r in z)}")
print("\nafter 0.1.0 (2026-11-30T02:25Z):")
for k, v in live.items():
    for r in v:
        if r["at"] and r["at"] >= "2026-11-30T02:25": print("  ", k, r["tag"], r["at"], "PRE" if r["pre"] else "", repr(r["body"][:300]))

# Final counts used in EVIDENCE.md: roc-fuzz is the old name of roc-star (same list), reify-nightlies is a compiler.
for x in ("lukewilliamboswell/roc-fuzz", "karakatiza666/roc-reify-nightlies"): live.pop(x, None)
P = [(k, r) for k, v in live.items() for r in v if r["pre"]]
print("\nFINAL repos", len(live), "releases", sum(map(len, live.values())), "pre", len(P), "in", len({k for k, _ in P}), collections.Counter(cls(r) for _, r in P))
N = [(k, r) for k, r in P if r["at"] >= "2026-06-15"]
print("since 2026-06-15", len(N), "in", len({k for k, _ in N}), collections.Counter(cls(r) for _, r in N), "of all releases since", sum(1 for v in live.values() for r in v if r["at"] >= "2026-06-15"))
own = collections.defaultdict(lambda: [0, 0, 0])
for k, v in live.items():
    o = own[k.split("/")[0]]; o[0] += 1; o[1] += any(r["pre"] for r in v); o[2] += sum(r["pre"] and cls(r) == "rc" for r in v)
print({k: tuple(v) for k, v in own.items()})
suff = [(k, r) for k, v in live.items() for r in v if cls(r) == "rc"]
print("rc tags", len(suff), "flagged", sum(r["pre"] for _, r in suff))
z = [(k, r) for k, r in P if any(a.endswith(".zst") for a in r.get("assets", []))]
one = [(k, r) for k, r in z if len([a for a in r["assets"] if a.endswith(".zst")]) == 1 and re.search(r"(?<![\d.])\d+\.\d+\.\d+(?![\d.])", r["tag"])]
print("with zst", len(z), "in", len({k for k, _ in z}), "| one bundle and a version:", len(one), "in", len({k for k, _ in one}), collections.Counter(k for k, _ in one))
print("  of these in the registry's repos", len([1 for k, _ in one if k in reg or k == "lukewilliamboswell/roc-star"]), "tags that are X.Y.Z only:", sum(bool(re.fullmatch(r"v?\d+\.\d+\.\d+", r["tag"])) for _, r in one))
print("  which have a later final of the same X.Y.Z:", sum(any(not q["pre"] and q["tag"].lstrip("v") == re.search(r"\d+\.\d+\.\d+", r["tag"])[0] for q in live[k]) for k, r in one))
