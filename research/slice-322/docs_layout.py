#!/usr/bin/env python3
"""Slice 322: which docs layout answers for the newest release of each package.
Read only. Inputs: the public registry, the GitHub `homepage` of each repository
(a file `homepages.txt`: `owner/repo url` per line). For each package (group) it
tries, with HEAD: A `<homepage><version>/<Module>/`, B `<homepage><Module>/`,
C `<homepage><shown>/<Module>/`, and a control `<homepage><version>/NoSuchModuleX9/`.
Usage: docs_layout.py <work dir with homepages.txt>"""
import json, sys, urllib.request, urllib.error, os

work = sys.argv[1]
REG = "https://registry.roc-talon.org"

def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "docs-survey"}), timeout=20) as r:
        return json.load(r)

def head(url):
    req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": "docs-survey"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code
    except Exception:
        return 0

homes = {}
for line in open(os.path.join(work, "homepages.txt")):
    name, url = line.split()
    homes[name.lower()] = url if url.endswith("/") else url + "/"

rel = get(REG + "/v1/releases?after=0")
rows = rel["releases"] + rel.get("apps", [])
newest = {}
for r in rows:
    if r.get("yanked") or "-" in r["version"]:
        continue
    g = r["group"]
    if g not in newest or r["log_index"] > newest[g]["log_index"]:
        newest[g] = r
counts = {"A": 0, "B": 0, "C": 0, "none": 0, "catchall": 0, "nohome": 0}
for g, r in sorted(newest.items()):
    parts = g.split("/")
    repo = f"{parts[1]}/{parts[2]}".lower()
    prefix = parts[6]
    home = homes.get(repo)
    if not home:
        counts["nohome"] += 1
        continue
    d = get(f"{REG}/v1/artifacts/{r['hash']}")
    mods = d["artifact"].get("exposed", [])
    if not mods:
        continue
    m = mods[0]
    v = r["version"]
    shown = prefix.rstrip("-").removeprefix("roc-") if prefix else ""
    a = head(f"{home}{v}/{m}/")
    b = head(f"{home}{m}/")
    c = head(f"{home}{shown}/{m}/") if shown else 0
    ctl = head(f"{home}{v}/NoSuchModuleX9/")
    tag = "A" if a == 200 else "B" if b == 200 else "C" if c == 200 else "none"
    if ctl == 200:
        counts["catchall"] += 1
    counts[tag] += 1
    print(f"{tag:4} {a} {b} {c} ctl={ctl} {repo} {prefix or '-'} {v} {m}")
print(counts)
