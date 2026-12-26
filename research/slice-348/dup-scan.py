#!/usr/bin/env python3
"""Slice 348 (Q749): list the expected calls.log bodies of L2 cases whose closure body has one group text 2 or more times."""
import json, os, sys
root = sys.argv[1] if len(sys.argv) > 1 else "tests/commands/cases"
for dp, dn, fn in os.walk(root):
    for f in fn:
        if f != "calls.log":
            continue
        p = os.path.join(dp, f)
        lines = open(p, encoding="utf-8").read().split("\n")
        for i, line in enumerate(lines):
            s = line.strip()
            if not s.startswith("<body> {"):
                continue
            text = s[len("<body> "):].replace("\\\\", "\\")
            try:
                body = json.loads(text)
            except Exception:
                continue
            gs = body.get("groups")
            if not isinstance(gs, list):
                continue
            names = [g.get("group") for g in gs]
            dups = sorted({n for n in names if names.count(n) > 1})
            if dups:
                print(f"{p}:{i+1}: {[g for g in gs if g.get('group') in dups]}")
