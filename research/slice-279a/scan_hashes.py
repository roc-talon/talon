# Slice 279a: which hash texts in the test fixtures fail the new hash rule (A2: at least 32 chars, roc text only).
# Reads tests/ and lists each file that has a release URL whose last segment stem fails the rule.
# Usage: python3 -I research/slice-279a/scan_hashes.py [--detail]
import os, re, sys
A = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

def roc(n):
    s = ""
    while n:
        n, r = divmod(n, 58); s = A[r] + s
    return s or "1"

def rule(t):
    if len(t) < 32: return "Short"
    if len(t) > 44: return "NotHash"
    if any(c not in A for c in t): return "NotHash"
    n = 0
    for c in t: n = n * 58 + A.index(c)
    if n >= 2 ** 256: return "NotHash"
    if roc(n) != t: return "Padded"
    return "Ok"

# A release URL: .../<version-ish>/<stem>.tar.zst. Interpolated stems (${...}) are reported apart.
url = re.compile(r'https?://[^\s"\'`<>]*?/([^/\s"\'`<>]*)\.tar\.zst')
root = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "tests"
detail = "--detail" in sys.argv
bad = {}
interp = set()
for d, _, fs in os.walk(root):
    for f in fs:
        p = os.path.join(d, f)
        try: text = open(p, encoding="utf-8").read()
        except Exception: continue
        for m in url.finditer(text):
            stem = m.group(1)
            if "${" in stem or "$" in stem: interp.add(p); continue
            r = rule(stem)
            if r != "Ok": bad.setdefault(p, {}).setdefault(stem, r)
for p in sorted(bad):
    print(p, len(bad[p]), " ".join(f"{s}:{r}" for s, r in sorted(bad[p].items())) if detail else "")
print("files with a failing literal stem:", len(bad))
print("files with an interpolated stem:", len(interp))
if detail:
    for p in sorted(interp): print("interp", p)
