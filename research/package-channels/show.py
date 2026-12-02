#!/usr/bin/env python3
"""Table of one cached release list: show.py <owner/repo> [--body]"""
import sys, re, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent)); import gh
b = re.compile(r"^[1-9A-HJ-NP-Za-km-z]{40,44}\.tar\.(zst|gz|br)$")
for a in [x for x in sys.argv[1:] if "/" in x]:
    L = gh.get(f"repos/{a}/releases?per_page=100")
    for r in L:
        body = r["body"] or ""
        t = lambda k: (r.get(k) or "")[:16]
        print(r["tag_name"], "PRE" if r["prerelease"] else "-", "DRAFT" if r["draft"] else "", "imm" if r.get("immutable") else "", t("created_at"), t("published_at"), "upd", t("updated_at"), r["target_commitish"][:12], "by", r["author"]["login"], [x["name"][-8:] for x in r["assets"] if b.match(x["name"])], "|", r["name"] if r["name"] != r["tag_name"] else "", re.findall(r"nightly-\d{4}-\w+-\d+(?:-\w+)?|alpha\d\S*|0\.1\.0\S*", body)[:3])
        if "--body" in sys.argv: print("   ", body[:1500].replace("\n", "\n    "))
