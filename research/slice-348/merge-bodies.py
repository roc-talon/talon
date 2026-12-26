#!/usr/bin/env python3
"""Slice 348 (Design Q749): a reference of the merge rule, for the expected calls.log of the L2 cases.
It rewrites each `<body>` line of a closure query in the given calls.log files: the items of one `group` text become one item, at the place of the first
(range: equal texts kept; one with no range gives no range; else `>=<low>, <<high>` or `>=<low>`; series: equal kept, else none). Not the code of the slice.
Only the range forms of the cases are read: `^X[.Y[.Z]]`, `~X.Y[.Z]`, `=X.Y.Z`, `>=X.Y.Z`, `<X.Y.Z`, joined with `, `.
Usage: merge-bodies.py [--check] <calls.log> ...   (--check: print the changes, write nothing)"""
import json, sys

def parts(t):
    p = [int(x) for x in t.split(".")]
    return p + [0] * (3 - len(p)), len(p)

def interval(c):
    c = c.strip()
    if c.startswith(">="):
        return tuple(parts(c[2:])[0]), None
    if c.startswith("<"):
        return (0, 0, 0), tuple(parts(c[1:])[0])
    if c.startswith("="):
        v = parts(c[1:])[0]; return tuple(v), (v[0], v[1], v[2] + 1)
    if c.startswith("~"):
        v, n = parts(c[1:]); return tuple(v), ((v[0] + 1, 0, 0) if n == 1 else (v[0], v[1] + 1, 0))
    if c.startswith("^"):
        v, n = parts(c[1:])
        if v[0] > 0 or n == 1: return tuple(v), (v[0] + 1, 0, 0)
        if v[1] > 0 or n == 2: return tuple(v), (0, v[1] + 1, 0)
        return tuple(v), (0, 0, v[2] + 1)
    raise SystemExit(f"range form not read: {c}")

def bounds(text):
    lo, hi = (0, 0, 0), None
    for c in text.split(","):
        l, h = interval(c)
        lo = max(lo, l)
        hi = h if hi is None else (hi if h is None else min(hi, h))
    return lo, hi

def v(t): return ".".join(str(x) for x in t)

def merged(items):
    first = items[0]
    out = {"group": first["group"]}
    ranges = [i.get("range") for i in items]
    if any(r is None for r in ranges):
        rng = None
    elif all(r == ranges[0] for r in ranges):
        rng = ranges[0]
    else:
        bs = [bounds(r) for r in ranges]
        lo = min(b[0] for b in bs)
        hi = None if any(b[1] is None for b in bs) else max(b[1] for b in bs)
        rng = f">={v(lo)}" if hi is None else f">={v(lo)}, <{v(hi)}"
    series = [i.get("series") for i in items]
    ser = series[0] if all(s == series[0] for s in series) else None
    if rng is not None: out["range"] = rng
    if ser is not None: out["series"] = ser
    return out

def merge_groups(gs):
    out, seen = [], []
    for g in gs:
        if g["group"] in seen: continue
        seen.append(g["group"])
        out.append(merged([x for x in gs if x["group"] == g["group"]]))
    return out

check = sys.argv[1] == "--check"
for path in sys.argv[2 if check else 1:]:
    lines = open(path, encoding="utf-8").read().split("\n")
    changed = False
    for i, line in enumerate(lines):
        pre, sep, text = line.partition("<body> ")
        if not sep or not text.startswith("{"): continue
        body = json.loads(text.replace("\\\\", "\\"))
        if not isinstance(body.get("groups"), list): continue
        again = json.dumps(body, separators=(",", ":"), ensure_ascii=False)
        if again != text: raise SystemExit(f"{path}:{i+1}: the body does not round-trip")
        body["groups"] = merge_groups(body["groups"])
        new = json.dumps(body, separators=(",", ":"), ensure_ascii=False)
        if new != text:
            changed = True
            print(f"{path}:{i+1}:\n  - {text}\n  + {new}")
            lines[i] = pre + sep + new
    if changed and not check:
        open(path, "w", encoding="utf-8").write("\n".join(lines))
