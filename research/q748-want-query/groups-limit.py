#!/usr/bin/env python3
# Slice 347: writes main.roc and talon.toml of tests/commands/cases/registry/q748-groups-limit/given/project/p1:
# 300 header entries acme/g001 .. acme/g300 at 1.0.0, each with the talon.toml range "^2" (outside: a free group of `install`, R-I3),
# and the want `known = "acme/known@^1"` (no header entry). So the header groups alone are 300 (at the limit of R-AP46), with the want 301.
# Usage: groups-limit.py <p1 dir>
import hashlib, sys, os, re
A = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
def b58(b):
    n = int.from_bytes(b, "big"); s = ""
    while n: n, r = divmod(n, 58); s = A[r] + s
    return "1" * (len(b) - len(b.lstrip(b"\0"))) + s
d = sys.argv[1]
rows = []
for i in range(1, 301):
    h = b58(hashlib.sha256(f"q748-groups-limit {i}".encode()).digest())
    rows.append((f"g{i:03}", h))
main = ['app [main!] {', '\tpf: platform "https://github.com/acme/pfx/releases/download/0.1.0/6ELEWECd4np7xs4pF1M2Acyy9ZXcKsJN36LKrNFDuoBL.tar.zst",']
main += [f'\t{a}: "https://github.com/acme/{a}/releases/download/1.0.0/{h}.tar.zst",' for a, h in rows]
main += ['\troc: "nightly-2026-10-14-38a3029",', '}', '', 'main! = |_args| Ok({})', '']
open(os.path.join(d, "main.roc"), "w").write("\n".join(main))
toml = ["[dependencies]", 'known = "acme/known@^1"'] + [f'{a} = "^2"' for a, _ in rows]
open(os.path.join(d, "talon.toml"), "w").write("\n".join(toml) + "\n")
# The kept guard answer (R-RG4) of each acme/gNNN, as the given acme/pfx has it: the closure query reads them, and the network is not asked.
home = os.path.join(d, "..", "..", "home", ".cache", "roc", "talon", "index", "github", "acme")
pfx = open(os.path.join(home, "pfx", "repo.json")).read()
for i, (a, _) in enumerate(rows, 2):
    os.makedirs(os.path.join(home, a), exist_ok=True)
    open(os.path.join(home, a, "repo.json"), "w").write(re.sub(r'"id":\d+,', f'"id":{100 + i},', pfx.replace('"acme/pfx"', f'"acme/{a}"')))
