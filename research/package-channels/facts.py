#!/usr/bin/env python3
"""Registry compat runs of the newest indexed release of each repo. Writes .tmp/package-channels/facts.json and prints counts."""
import json, pathlib, urllib.request, time, collections
root = pathlib.Path(__file__).resolve().parents[2] / ".tmp/package-channels"
R = json.loads((root / "registry.json").read_text())["releases"]; new = {}
for r in R: new[r["repo"]] = max(new.get(r["repo"], r), r, key=lambda x: x["published_at"])
F = {}
for n, r in new.items():
    F[n] = json.load(urllib.request.urlopen(urllib.request.Request(f"https://registry.roc-talon.org/v1/artifacts/{r['hash']}/compat", headers={"User-Agent": "research"}), timeout=30)); time.sleep(.2)
(root / "facts.json").write_text(json.dumps(F))
print("with runs", sum(bool(f["runs"]) for f in F.values()), "of", len(F), "any non-nightly", sum(not x["from"].startswith("nightly") for f in F.values() for x in f["runs"]))
top = max((x["to"] for f in F.values() for x in f["runs"]), default=None); print("newest compiler with a run", top)
print("result at newest", collections.Counter(next((x["result"] for x in f["runs"] if x["to"] == top), "none") for f in F.values()))
