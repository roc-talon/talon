#!/usr/bin/env python3
"""For each indexed repo: is its newest final (not prerelease) X.Y.Z release page in the index? If not, how many .tar.zst bundles has it?"""
import json, pathlib, re, time, urllib.request, urllib.error
root = pathlib.Path(__file__).resolve().parents[2] / ".tmp/package-channels"
D = json.loads((root / "html.json").read_text()); R = json.loads((root / "registry.json").read_text())["releases"]
idx = {(r["repo"], r["tag"]) for r in R}
for k in sorted({r["repo"] for r in R}):
    f = [r for r in D.get(k, []) if not r["pre"] and re.fullmatch(r"v?\d+\.\d+\.\d+", r["tag"])]
    if not f: print(k, "no final"); continue
    n = max(f, key=lambda r: r["at"])
    if (k, n["tag"]) in idx: continue
    c = root / "html" / f"{k.replace('/', '__')}__exp__{n['tag']}"
    if not c.exists():
        time.sleep(1); c.write_text(urllib.request.urlopen(urllib.request.Request(f"https://github.com/{k}/releases/expanded_assets/{n['tag']}", headers={"User-Agent": "research"}), timeout=60).read().decode())
    b = set(re.findall(r"/releases/download/[^/\"]+/([^\"/]*\.tar\.zst)\"", c.read_text()))
    print(k, "newest final", n["tag"], n["at"][:10], "indexed newest", max((r for r in R if r["repo"] == k), key=lambda r: r["published_at"])["tag"], "bundles:", len([x for x in b if re.fullmatch(r"[1-9A-HJ-NP-Za-km-z]{40,44}\.tar\.zst", x)]), "other zst:", [x[:30] for x in b if not re.fullmatch(r"[1-9A-HJ-NP-Za-km-z]{40,44}\.tar\.zst", x)][:3])
