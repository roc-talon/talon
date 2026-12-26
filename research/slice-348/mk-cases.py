#!/usr/bin/env python3
"""Slice 348 (Design Q749): writes given/, fx/, entry, rules of the new L2 cases q749-add-free-var, q749-want-free-var and q749-two-wants
(tests/commands/cases/registry/). The base world is registry/q748-want-not-in-answer (acme/known, the platform acme/pfx).
acme/known has 1.0.0, 1.1.0, 1.5.0 (series 1) and 3.0.0 (series 3). The closure answer is static (the same for each body) and holds all 4.
Usage (in the root of the repo): research/slice-348/mk-cases.py. It never touches expect/."""
import hashlib, json, os, shutil

A = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
def b58(b):
    n = int.from_bytes(b, "big"); s = ""
    while n: n, r = divmod(n, 58); s = A[r] + s
    return "1" * (len(b) - len(b.lstrip(b"\0"))) + s

CASES = "tests/commands/cases/registry"
BASE = f"{CASES}/q748-want-not-in-answer"
G = "github.com/acme/known/releases/download/{v}/"
PF = "6ELEWECd4np7xs4pF1M2Acyy9ZXcKsJN36LKrNFDuoBL"
KNOWN = [  # version, hash, log_index, published_at (ms)
    ("1.0.0", "5UVYbRk4zTJP7MLG5AAaTwK2TmX3U1bdndvNzddMyTaV", 5, 1785585600000),
    ("1.1.0", "24rkETgKNBjGJpcTGb8WEQVf7ULptHeJM7c85KqCdLxL", 7, 1788264000000),
    ("1.5.0", b58(hashlib.sha256(b"q749 known 1.5.0").digest()), 9, 1789000000000),
    ("3.0.0", b58(hashlib.sha256(b"q749 known 3.0.0").digest()), 11, 1790000000000),
    ("3.2.0", b58(hashlib.sha256(b"q749 known 3.2.0").digest()), 13, 1791000000000),
]

def url(v, h): return f"https://github.com/acme/known/releases/download/{v}/{h}.tar.zst"

def row(v, h, li, pub):
    return {"log_index": li, "hash": h, "group": G, "series": v.split(".")[0], "version": v, "url": url(v, h), "tag": v,
            "roc_version": None, "repo": "acme/known", "published_at": pub, "yanked": False, "yank_reason": None,
            "withdrawn": None, "provenance": ["webhook"]}

def art(h, kind="package", targets=()):
    return {"hash": h, "kind": kind, "exposed": [], "platform_hash": None, "roc_pin": None, "size": 1000, "deps": [], "target_names": list(targets)}

def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def main_roc(entries):
    lines = ["app [main!] {", f'\tpf: platform "https://github.com/acme/pfx/releases/download/0.1.0/{PF}.tar.zst",']
    lines += [f'\t{a}: "{u}",' for a, u in entries]
    lines += ['\troc: "nightly-2026-10-14-38a3029",', "}", "", "main! = |_args| Ok({})", ""]
    return "\n".join(lines)

def make(name, projects, commands, rules):
    d = f"{CASES}/{name}"
    for sub in ("given", "fx"):
        shutil.rmtree(f"{d}/{sub}", ignore_errors=True)
    shutil.copytree(f"{BASE}/fx", f"{d}/fx")
    shutil.copytree(f"{BASE}/given/home", f"{d}/given/home")
    # The GitHub release list of acme/known is not read with a registry. Leave the route of the base: it is not asked.
    pf_row = json.load(open(f"{BASE}/fx/http/127.0.0.1%3A9/v1/closure.POST"))["releases"][0]
    answer = json.load(open(f"{BASE}/fx/http/127.0.0.1%3A9/v1/closure.POST"))
    answer["artifacts"] = [art(PF, "platform", ["x64musl"])] + [art(h) for _, h, _, _ in KNOWN]
    answer["releases"] = [pf_row] + [row(*k) for k in KNOWN]
    w(f"{d}/fx/http/127.0.0.1%3A9/v1/closure.POST", json.dumps(answer, separators=(",", ":")))
    ap1 = {"releases": [row(*k) for k in KNOWN], "checked": None, "repos": []}
    w(f"{d}/fx/http/127.0.0.1%3A9/v1/packages/acme/known/releases", json.dumps(ap1, separators=(",", ":")))
    for _, h, _, _ in KNOWN:
        w(f"{d}/given/home/.cache/roc/packages/{h}/main.roc", "package [Lib] {}\n")
    for p, (entries, toml) in projects.items():
        w(f"{d}/given/project/{p}/main.roc", main_roc(entries))
        w(f"{d}/given/project/{p}/talon.toml", toml)
    w(f"{d}/fx/commands", "".join(c + "\n" for c in commands))
    w(f"{d}/entry", "commands\n")
    w(f"{d}/rules", rules)

K100 = url("1.0.0", KNOWN[0][1])
K300 = url("3.0.0", KNOWN[3][1])

make("q749-add-free-var",
     {"p1": ([("known", K100)], '[dependencies]\nknown = "~1.1"\n'),
      "p2": ([("known", K300)], '[dependencies]\nknown = "^3.1"\n')},
     ["add acme/known@^3 --as k3 --no-check --dry-run --file p1/main.roc",
      "add acme/known@~1.1 --as k1 --no-check --dry-run --file p2/main.roc"],
     open("research/slice-348/rules/q749-add-free-var").read())

make("q749-want-free-var",
     {"p1": ([("known", K100)], '[dependencies]\nknown = "~1.1"\nk3 = "acme/known@^3"\n'),
      "p2": ([("known", K300)], '[dependencies]\nknown = "^3.1"\nk1 = "acme/known@~1.1"\n')},
     ["install --no-check --dry-run --file p1/main.roc",
      "install --no-check --dry-run --file p2/main.roc"],
     open("research/slice-348/rules/q749-want-free-var").read())

make("q749-two-wants",
     {"p1": ([], '[dependencies]\nknown = "acme/known@^1"\nknown11 = "acme/known@^1.1"\n'),
      "p2": ([], '[dependencies]\nknown = "acme/known@^1"\n\n[overrides]\nother = "acme/known@^1.1"\n')},
     ["install --no-check --dry-run --file p1/main.roc",
      "install --no-check --dry-run --file p2/main.roc"],
     open("research/slice-348/rules/q749-two-wants").read())
print("hashes:", [(v, h) for v, h, _, _ in KNOWN])

# q749-held-move-second: the world of registry/au7-held-move (run 1 of registry/ap30-held-move-notes) and one more header entry json1 = acme/json 1.0.0 (series 1; the row and the
# archive of registry/of6-online-count-series). `tln update yaml@1.1.0`: the first search has no tuple (yaml 1.1.0 needs pf 0.1.1, pf is held), so the second query has the groups of the
# movable variables: json (series 2), json1 (series 1) and pfx. The second answer says acme/json is active (au7-held-move says missing: that test is not repeated here).
AU7 = f"{CASES}/au7-held-move"
OF6 = f"{CASES}/of6-online-count-series"
J100 = "4fuYsvs8fLQptnhMHwz9pYv7M1j3knJFyQSmR4o1aaUu"
d = f"{CASES}/q749-held-move-second"
for sub in ("given", "fx"):
    shutil.rmtree(f"{d}/{sub}", ignore_errors=True)
    shutil.copytree(f"{AU7}/{sub}", f"{d}/{sub}")
w(f"{d}/given/home/.cache/roc/packages/{J100}/main.roc", "package [Lib] {}\n")
u1 = open(f"{d}/given/project/u1/main.roc").read()
j100_url = f"https://github.com/acme/json/releases/download/1.0.0/{J100}.tar.zst"
u1 = u1.replace("\tyaml:", f'\tjson1: "{j100_url}",\n\tyaml:')
w(f"{d}/given/project/u1/main.roc", u1)
of6 = json.load(open(f"{OF6}/fx/http/127.0.0.1%3A9/v1/closure.POST"))
j_row = [r for r in of6["releases"] if r["hash"] == J100][0]
j_art = [a for a in of6["artifacts"] if a["hash"] == J100][0]
for f in ("closure.POST", "closure.POST.2"):
    p = f"{d}/fx/http/127.0.0.1%3A9/v1/{f}"
    a = json.load(open(p))
    a["releases"].append(j_row)
    a["artifacts"].append(j_art)
    for r in a.get("repos", []):
        if r["name"] == "acme/json": r["state"] = "active"
    w(p, json.dumps(a, separators=(",", ":")))
w(f"{d}/entry", "commands\n")
w(f"{d}/fx/commands", "update yaml@1.1.0 --no-check --dry-run --file u1/main.roc\n")
w(f"{d}/rules", open("research/slice-348/rules/q749-held-move-second").read())
