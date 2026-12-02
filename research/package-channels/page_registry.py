#!/usr/bin/env python3
"""Page GET /v1/releases?after=<log index> of the registry into .tmp/package-channels/registry.json."""
import json, pathlib, urllib.request, time
root = pathlib.Path(__file__).resolve().parents[2]
out = root / ".tmp/package-channels/registry.json"
after, rels, repos = 0, [], {}
for _ in range(50):
    req = urllib.request.Request(f"https://registry.roc-talon.org/v1/releases?after={after}", headers={"User-Agent": "research"})
    d = json.load(urllib.request.urlopen(req, timeout=60))
    if not d["releases"]: break
    rels += d["releases"]
    r = d.get("repos")
    repos.update(r if isinstance(r, dict) else {json.dumps(x): x for x in r or []})
    after = max(x["log_index"] for x in d["releases"])
    time.sleep(1)
out.write_text(json.dumps({"releases": rels, "repos": repos}, indent=1))
names = {}
for x in rels: names.setdefault(x["repo"], []).append(x)
print(len(rels), "releases", len(names), "repos")
for n, xs in sorted(names.items()):
    print(n, len(xs), "withdrawn", sum(bool(x["withdrawn"]) for x in xs), "newest", max(xs, key=lambda x: x["published_at"])["tag"], {x["roc_version"] for x in xs if x["roc_version"]} and len({x["roc_version"] for x in xs if x["roc_version"]}))
