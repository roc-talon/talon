#!/usr/bin/env python3
"""Slice 279c (test agent): the L2 cases of registry mode for a prefixed name: tool install, x, init --platform.
Run from the repo root, after mk_cases.py (it makes the tool and x fixtures of the direct cases): python3 -I research/slice-279c/mk_cases_registry.py [bare].
With `bare`, each case runs the bare form on a registry list whose row has no prefix (the base of the expected files, UPDATE=1 on the code of today);
with no word, the real commands. The expected files are then written by hand from the base (slice file, section 9g)."""
import json
import os
import re
import shutil
import sys
import calendar

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
BARE = len(sys.argv) > 1 and sys.argv[1] == "bare"
EH = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
BS = "BS1t7F2NzCnftJYorVoADdyAoJcBpffWnLwdPWbWDZiy"
T = 1785585600000  # 2026-08-01T12:00:00Z


def put(case, rel, text):
    path = os.path.join(CASES, case, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def copy_case(src, dst, drop=()):
    d = os.path.join(CASES, dst)
    if os.path.exists(d):
        for entry in os.listdir(d):
            if entry != "expect":  # the expected files stay
                p = os.path.join(d, entry)
                shutil.rmtree(p) if os.path.isdir(p) else os.remove(p)
    shutil.copytree(os.path.join(CASES, src), d, ignore=shutil.ignore_patterns("expect"), dirs_exist_ok=True)
    for rel in drop:
        p = os.path.join(d, rel)
        if os.path.exists(p):
            os.remove(p)


def row(i, h, version, repo, prefix, published=T):
    base = f"https://github.com/{repo}/releases/download/{version}"
    return {"log_index": i, "hash": h, "group": f"github.com/{repo}/releases/download/{{v}}/{prefix}", "series": "2", "version": version, "url": f"{base}/{prefix}{h}.tar.zst", "tag": version, "roc_version": None, "repo": repo, "published_at": published, "yanked": False, "yank_reason": None, "withdrawn": None, "provenance": ["ingest"]}


def dump(x):
    return json.dumps(x, separators=(",", ":"))


GUARD_META = "status 200\nheader Content-Type: application/json\n"
REL_META = 'status 200\nheader Content-Type: application/json\nheader ETag: "r1"\nheader Cache-Control: max-age=60\nrequire-none authorization\nrequire-none cache-control\n'

# ---- tool install and x: the direct cases tool/pc11 and x/pc12 with the registry list of the repo acme/qux ----
rows = [row(1, EH, "2.0.0", "acme/qux", "" if BARE else "engine-")] + ([] if BARE else [row(2, BS, "2.0.0", "acme/qux", "")])
for src, dst, cmd_bare, cmd_real, kind in (
    ("tool/pc11-tool-prefixed", "registry/pc14-tool-prefixed", "tool install acme/qux", "tool install acme/qux/engine", "tool"),
    ("x/pc12-x-prefixed", "registry/pc15-x-prefixed", "x acme/qux -- a", "x acme/qux/engine -- a", "x"),
):
    copy_case(src, dst, drop=("fx/http/api.github.com/repos/acme/qux/releases%3Fper_page=100",))
    put(dst, "fx/commands", (cmd_bare if BARE else cmd_real) + "\n")
    if kind == "x":
        put(dst, "fx/exec", ("qux" if BARE else "engine") + " a\t3\n")
    put(dst, "given/home/.config/talon/config.toml", 'registry = "http://127.0.0.1:9"\ndefault-roc = "nightly-2026-10-14-38a3029"\n')
    put(dst, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nTALON_GITHUB_API=https://api.github.com\n")
    put(dst, "fx/http/api.github.com/repos/acme/qux/@", '{"id":1,"full_name":"acme/qux","private":false,"fork":false}')
    put(dst, "fx/http/api.github.com/repos/acme/qux.meta", GUARD_META)
    put(dst, "fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases", dump({"releases": rows, "checked": None, "repos": []}))
    put(dst, "fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases.meta", REL_META)
    put(dst, "rules",
        f"Slice 279c (Q279c-1, Q279b-5 (A), Design Q664 (4)). R-SC8 R-SC3 R-SC4 R-AD35 R-AD2 R-AP1 R-AP15 R-RG4 R-ID3 R-ID5 R-DI4 R-DI6 R-IX3 (template registry/{'sc3-tool-install' if kind == 'tool' else 'sc4-x-registry'}, with a registry): `tln {cmd_real}`.\n"
        f"The world is the direct case {src} with the registry list in place of the GitHub list: the guard (`GET /repos/acme/qux`), then R-AP1 of the REPO (`GET /v1/packages/acme/qux/releases`, never `acme/qux/engine`). The list has 2 rows of the release 2.0.0 with the same time:\n"
        "the prefixed package (`group` ends with `engine-`, hash <E>, an app) and the bare package (hash `BS1t7...`, no unbundle rule: a fetch of it fails the case, so the bare row must not be taken). The name `acme/qux/engine` keeps the rows of its\n"
        f"own group (Q279-5, as `add`). The result is the one of {src}: the key and binary `engine`, the URL `.../2.0.0/engine-<E>.tar.zst`, the download of `<E>.tar.zst`.\n"
        "Red before 279c: `Ref.parse` refuses the name in the scopes Tool and X (exit 2); after the Ref change the registry path alone must keep the own group.\n")

# ---- init --platform with a registry: the world of registry/in1-init-version with the platform repo acme/pfx ----
dst = "registry/pc16-init-prefixed"
copy_case("registry/in1-init-version", dst)
d = os.path.join(CASES, dst)
for sub in ("fx/http/api.github.com/repos", "fx/http/127.0.0.1%3A9/v1/packages"):
    shutil.move(os.path.join(d, sub, "roc-lang"), os.path.join(d, sub, "acme"))
    shutil.move(os.path.join(d, sub, "acme", "basic-cli"), os.path.join(d, sub, "acme", "pfx")) if os.path.isdir(os.path.join(d, sub, "acme", "basic-cli")) else None
for sub in ("fx/http/api.github.com/repos/acme",):
    for fn in os.listdir(os.path.join(d, sub)):
        if fn.startswith("basic-cli"):
            shutil.move(os.path.join(d, sub, fn), os.path.join(d, sub, fn.replace("basic-cli", "pfx")))
rel_dir = os.path.join(d, "fx/http/127.0.0.1%3A9/v1/packages/acme")
for fn in os.listdir(rel_dir):
    if fn.startswith("basic-cli"):
        shutil.move(os.path.join(rel_dir, fn), os.path.join(rel_dir, fn.replace("basic-cli", "pfx")))
for dp, _, files in os.walk(os.path.join(d, "fx/http")):
    for fn in files:
        p = os.path.join(dp, fn)
        t = open(p).read()
        t = t.replace("roc-lang/basic-cli", "acme/pfx")
        if not BARE:
            t = t.replace("/releases/download/{v}/\"", "/releases/download/{v}/engine-\"")
            t = re.sub(r"(download/\d+\.\d+\.\d+/)([A-Za-z0-9]{40,}\.tar\.zst)", r"\1engine-\2", t)
        open(p, "w").write(t)
put(dst, "fx/commands", "cwd:i1 init --platform " + ("acme/pfx@0.24.0" if BARE else "acme/pfx/engine@0.24.0") + "\n")
put(dst, "rules",
    "Slice 279c (Q279c-1, Q279b-4 (A), Design Q664 (4)). R-IN1 R-IN9 R-IN10 R-IN8 R-AP1 R-AP15 R-AD35 R-SC8 R-ID3 R-ID5 (template registry/in1-init-version, with a registry): `tln init --platform acme/pfx/engine@0.24.0`.\n"
    "The world is in1 with the platform repo `acme/pfx` (its releases 0.24.0, 0.25.0 and 0.26.0 are packages `engine-<hash>`: the `group` of each row ends with `engine-`, each URL names `engine-<hash>.tar.zst`). The platform is read as `add` reads a full name\n"
    "(R-IN1, Q560): the guard `GET /repos/acme/pfx`, then R-AP1 of the REPO (`GET /v1/packages/acme/pfx/releases`, never `acme/pfx/engine`). The named release 0.24.0 is in the list, so the start header has its URL with the prefix, and the written `pf` entry is\n"
    "`.../0.24.0/engine-<hash>.tar.zst`. The closure query and the ladder are as in1 (the platform is held, the hash of the named release).\n"
    "Red before 279c: `Init.start_url!` refuses the name (`is not a platform name`, exit 2).\n")
print("ok", "bare" if BARE else "real")
