#!/usr/bin/env python3
"""Slice 314c2b (docs/slices/314c2b-publish-yank-audit.md): the L2 cases of `tln audit` for a tool that is a bare app (N9, R-AP17).

Method (as slice 314c2a): each case has an ANALOG world that today's code handles: the tool URL has a REAL prefix (`fmt-<hash>.tar.zst`) and its row is in `releases` with the group `.../fmt-`.
`gen_audit.py analog` writes the analog cases into <root>/.tmp/analog/audit/ (a CASES tree). The runner bakes them (`CASES=.tmp/analog UPDATE=1 tests/commands/run.sh <case>`) and the expected files are read by hand.
`gen_audit.py final` copies each baked analog case into tests/commands/cases/audit/ and makes the changes of the slice: the tool URL has no prefix (the project file), and the row is in `apps` of the answer with the derived group,
`releases` has no row of the tool. The flow, the request and the expected files are those of the analog (the request names hashes only, so it is the same).
Usage: gen_audit.py analog|final   (run from the repo root)
"""
import sys as _sys
if __name__ == "__main__":
    _sys.exit("gen_audit.py wrote the cases of slice 314c2b, which are committed now (a313-app-beside-platform is deleted). It would write over them. Do not run it; it stays as the record of the method.")

import os, sys, json, shutil

ROOT = os.getcwd()
BASE = os.path.join(ROOT, "tests/commands/cases/audit/au1-tool")
ANALOG = os.path.join(ROOT, ".tmp/analog/audit")
FINAL = os.path.join(ROOT, "tests/commands/cases/audit")
FMT = "9ZhQXvAQ3cvrFKyEzGsNcQw24d2x2rPitgwfEBQqA9ws"
JSON_H = "Fnce5i4ftfkoHZzQXC27fy74BBgTN4AR9qUJEXTQYdrs"
POST = "fx/http/127.0.0.1%3A9/v1/closure.POST"
TOML = "given/project/p6/talon.toml"

# name: (rules, fmt row changes, commands)
CASES = {
    "n9-yanked-app": ("R-AU1 R-AU2 R-AU3 R-AU8 R-PT8 R-OUT2 R-CM14 N9 (slice 314c2b): a project tool whose `url` has NO file prefix is a bare app, so its row is in `apps` of the closure answer (R-AP17, N9), not in `releases`. fmt 1.0.0 is yanked: the finding is found (not `not checked`), exit 21. The finding names the app `acme/fmt/fmt` (N12, from the group; a proposal for the text, question Q-b4). The fix is `tln update --tool fmt`. Run 2: --json, the same finding in `error.details`. Red now: the row is not read, so the note `not checked: acme/fmt 1.0.0` and exit 0.",
                      {"yanked": True, "yank_reason": "bad build"}),
    "n9-live-app": ("R-AU1 R-AU3 R-AU4 N9 (slice 314c2b): a live bare app of a project tool: found in `apps`, counted (3 checked, with the 2 packages), no finding, no `not checked` note, exit 0. Red now: the tool is `not checked` and the count is 2.",
                    {}),
    "n9-withdrawn-app": ("R-AU1 R-AU2 R-AU3 R-AU13 N9 (slice 314c2b): a bare app that the registry withdrew with `asset-replaced` (N7, N8: the file of the label was replaced). The row is in `apps`. The finding `asset-replaced` fails (R-AU3), exit 21, and the fix text adds the request to the author (R-AU8). Red now: not checked, exit 0.",
                         {"withdrawn": "asset-replaced"}),
}

def jl(path):
    return json.load(open(path))

def dump(path, o):
    open(path, "w").write(json.dumps(o, separators=(",", ":")))

def make(name, final):
    rules, change = CASES[name]
    root = FINAL if final else ANALOG
    dst = os.path.join(root, name)
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.copytree(BASE, dst)
    shutil.rmtree(os.path.join(dst, "expect"))
    if final:
        src = os.path.join(ANALOG, name, "expect")
        if os.path.isdir(src):
            shutil.copytree(src, os.path.join(dst, "expect"))
    open(os.path.join(dst, "rules"), "w").write(rules + "\n")
    open(os.path.join(dst, "fx/commands"), "w").write("audit --file p6/main.roc\naudit --json --file p6/main.roc\n")
    toml = open(os.path.join(dst, TOML)).read()
    old_url = f"https://github.com/acme/fmt/releases/download/1.0.0/{FMT}.tar.zst"
    new_url = f"https://github.com/acme/fmt/releases/download/1.0.0/fmt-{FMT}.tar.zst"
    if not final:
        toml = toml.replace(old_url, new_url)
        open(os.path.join(dst, TOML), "w").write(toml)
    body = jl(os.path.join(dst, POST))
    rel = [r for r in body["releases"] if r["hash"] == FMT][0]
    rel["group"] = "github.com/acme/fmt/releases/download/{v}/fmt-"
    rel["yanked"] = False
    rel["yank_reason"] = None
    rel.update(change)
    if final:
        # the row of a bare app: derived group, the real URL, only in `apps`; `apps` is the first member (P2 of slice 314c1)
        body["releases"] = [r for r in body["releases"] if r["hash"] != FMT]
        body = {"apps": [rel], **body}
    else:
        rel["url"] = new_url
    dump(os.path.join(dst, POST), body)

if __name__ == "__main__":
    mode = sys.argv[1]
    for n in CASES:
        make(n, mode == "final")

def guard():
    # n9-package-ignores-apps: a guard. The header entry `json` is a PACKAGE with a bare URL. The answer has no row of it in `releases`, but a row with its hash and the derived group of its repository in `apps`
    # (a registry that gave a package's hash a derived row: not possible today, so this is a guard against reading `apps` for a package). The audit never reads `apps` for a package: `json` is `not checked`. Baked with today's code, read by hand.
    name = "n9-package-ignores-apps"
    dst = os.path.join(FINAL, name)
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.copytree(BASE, dst)
    shutil.rmtree(os.path.join(dst, "expect"))
    open(os.path.join(dst, "rules"), "w").write("R-AU1 R-AP17 N9 (slice 314c2b), a guard: the audit of a PACKAGE never reads `apps`. The header entry `json` has a bare URL; the answer has no row of it in `releases`, only a row with its hash and the derived group `json-` in `apps`. The package is `not checked` (R-AU1 (1)), as if the row were not there: no finding, no count. The tool `fmt` (yanked, in `releases` with the plain group, as before) is still a finding. Green now and after.\n")
    open(os.path.join(dst, "fx/commands"), "w").write("audit --file p6/main.roc\n")
    body = jl(os.path.join(dst, POST))
    rel = [r for r in body["releases"] if r["hash"] == JSON_H][0]
    body["releases"] = [r for r in body["releases"] if r["hash"] != JSON_H]
    rel = dict(rel, group="github.com/acme/json/releases/download/{v}/json-", yanked=True, yank_reason="bad build")
    body = {"apps": [rel], **body}
    dump(os.path.join(dst, POST), body)

if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2] == "guard":
    guard()
