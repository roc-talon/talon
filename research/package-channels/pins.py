#!/usr/bin/env python3
"""Header `roc:` pin of every indexed artifact (GET /v1/artifacts/{hash}), 5 requests a second. Writes .tmp/package-channels/pins.json."""
import json, pathlib, urllib.request, time, sys
root = pathlib.Path(__file__).resolve().parents[2] / ".tmp/package-channels"
out = root / "pins.json"; P = json.loads(out.read_text()) if out.exists() else {}
R = json.loads((root / "registry.json").read_text())["releases"]
new = {}
for r in R: new[r["repo"]] = max(new.get(r["repo"], r), r, key=lambda x: x["published_at"])
todo = R if "--all" in sys.argv else list(new.values())
for r in todo:
    if r["hash"] in P: continue
    try: P[r["hash"]] = json.load(urllib.request.urlopen(urllib.request.Request("https://registry.roc-talon.org/v1/artifacts/" + r["hash"], headers={"User-Agent": "research"}), timeout=30))["artifact"]
    except Exception as e: print(r["hash"], e)
    time.sleep(.2)
out.write_text(json.dumps(P))
for n, r in sorted(new.items()):
    a = P.get(r["hash"], {}); print(n, r["tag"], a.get("kind"), "pin", a.get("roc_pin"), ".roc-version", r["roc_version"])
