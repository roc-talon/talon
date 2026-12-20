#!/usr/bin/env python3
"""Slice 314c2a section 10: the L2 cases of `x` (Design Q727 (4) and (5)). Method as gen.py: an analog world, a bake, a final world.
Usage (repo root): gen4.py analog | final. Between them: CASES=.tmp/analog5 UPDATE=1 tests/commands/run.sh x/n1 x/n2
Cases: x/n17-offline-exact-wins, x/n18-offline-one-other, x/n19-offline-two-others (the base is x/x2-offline),
       x/n20-online-same-hash, x/n21-online-other-hash (the base is registry/n7-x-short-name).
"""
import os, shutil, sys, json
ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
ANALOG = os.path.join(ROOT, ".tmp/analog5")
A = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
OTHER = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"
XDIR = ".cache/roc/talon/x"

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def manifest(name, version, url, bundle):
    return json.dumps({"format": 1, "name": name, "source": {"kind": "release", "version": version, "url": url},
        "build": {"hashes": ["CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA", "3zDZDG7iHnTKLRPPd5KSrCj4pJq6CPjeT1HyqHAFp6Wm"], "nightly": "nightly-2026-10-14-38a3029", "target": "x64musl"},
        "sha256": "5aba47dc297c690daab6ff5a75b8c97ea5a1135abc1ad745665aa1e37e14dff8", "libs": [], "bundle": bundle, "last_run": "2026-10-01T00:00:00Z"}, separators=(",", ":")) + "\n"

def entry(home, hexdir, name, version, bundle, binfile, url=None):
    d = os.path.join(home, XDIR, hexdir)
    url = url or f"https://github.com/{name.split('/')[0]}/{name.split('/')[1]}/releases/download/{version}/{bundle}.tar.zst"
    write(os.path.join(d, "manifest.json"), manifest(name, version, url, bundle))
    write(os.path.join(d, binfile), f"xbin {name} {version}\n")

def copy(src, dst):
    shutil.rmtree(dst, ignore_errors=True)
    shutil.copytree(src, dst)
    shutil.rmtree(os.path.join(dst, "expect"), ignore_errors=True)

QUX_DIR = "b69826fe9f53629caae5e8cb936bf6b0cc169b0199c29937b6602f27c7027b88"
QUX_BUNDLE = "HprvRU7qoThFhi8fTEu2svJXrNxMHx4fafzHeFJrwQRN"
QUX_URL = f"https://github.com/acme/qux/releases/download/1.0.0/{QUX_BUNDLE}.tar.zst"
H2 = "e" * 64
H3 = "f" * 64

def x2_base(dst, cmds, rules, drop_qux=True):
    copy(os.path.join(CASES, "x/x2-offline"), dst)
    write(os.path.join(dst, "fx/commands"), cmds)
    write(os.path.join(dst, "rules"), rules)
    if drop_qux:
        shutil.rmtree(os.path.join(dst, "given/home", XDIR, QUX_DIR))

RUN = "x acme/qux --offline --yes\n"
OFF_RULES = lambda t: ("Slice 314c2a, section 10 (Design Q727 (4); docs/slices/314c2-tln.md). R-B7 R-B10 (the world of x/x2-offline): `tln x acme/qux --offline --yes`.\n" + t)

def analog():
    shutil.rmtree(ANALOG, ignore_errors=True)
    # n17: exact name `acme/qux` (1.0.0) and the derived name `acme/qux/qux` (2.0.0, newer): the exact name wins. A guard: today it is the same.
    d = os.path.join(ANALOG, "x/n17-offline-exact-wins")
    x2_base(d, RUN, OFF_RULES("`talon/x/` has 2 entries: `acme/qux` 1.0.0 and `acme/qux/qux` 2.0.0 (newer). The order of the decision is: (1) the typed name, (2) the derived name, (3) another name. The typed name `acme/qux` has a build, so it is used (1.0.0), also when the derived name has a newer one.\nGreen before and after c2a (a guard): today the name is compared by equality. Baked with the code of today; for the analog the entry `acme/qux/qux` is named `acme/qux/zzz`.\n"), drop_qux=False)
    entry(os.path.join(d, "given/home"), H2, "acme/qux/zzz", "2.0.0", "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA", "zzz")
    # n18: one other name
    d = os.path.join(ANALOG, "x/n18-offline-one-other")
    x2_base(d, RUN, OFF_RULES("`talon/x/` has one entry of the repository `acme/qux`, and its name is `acme/qux/engine` (not the derived name `acme/qux/qux`). There is no build of `acme/qux` and none of `acme/qux/qux`: (3) exactly one other name of that repository is used: `using cached engine 1.0.0, not checked online`, the app runs.\nRed before c2a: exit 15, no build matches. The expected files are baked from the analog world (the entry is named `acme/qux`) and then the name is `acme/qux/engine` and the binary is `engine` (`gen4.py`).\n"), drop_qux=False)
    # n19: two other names. The analog has no matching entry (the same calls up to the failure).
    d = os.path.join(ANALOG, "x/n19-offline-two-others")
    x2_base(d, RUN, OFF_RULES("`talon/x/` has 2 entries of the repository `acme/qux`: `acme/qux/engine` and `acme/qux/helper`. No build of `acme/qux`, none of `acme/qux/qux`: (4) the names are listed and the command stops (exit 2, the text of K10, no run).\nRed before c2a: exit 15. The expected calls are those of the analog, in which no entry matches, so the code must stop with the same calls, and no `exec`.\n"))
    for h, n in ((H2, "engine"), (H3, "helper")):
        entry(os.path.join(d, "given/home"), h, f"acme/qux/{n}", "1.0.0", QUX_BUNDLE, n)
    # n20, n21: online, with a registry (the world of registry/n7-x-short-name)
    for cid, bundle, rules in (
        ("x/n20-online-same-hash", A, "Slice 314c2a, section 10 (Design Q727 (5); N15). R-B1 R-B3 R-T10 (the world of registry/n7-x-short-name): `tln x niclas-ahden/joy -- a` with a registry.\nThe answer has the app in `apps` (N12): the choice is `niclas-ahden/joy/joy`. `talon/x/` has an entry that is stored as `niclas-ahden/joy` (0.35.0), and its bundle hash is the hash of that release. The entry is used: no download, no build (`calls.log` has no `probes`), the app runs (exit 3 of the fake exec).\nRed before c2a: the entry has another name, so the app is built.\nThe expected files are baked from the analog world (the entry is named `niclas-ahden/joy/joy`, the app has the prefix `joy-`), then the name is `niclas-ahden/joy`.\n"),
        ("x/n21-online-other-hash", OTHER, "Slice 314c2a, section 10 (Design Q727 (5); N15). The world of `x/n20-online-same-hash`, but the bundle hash of the entry `niclas-ahden/joy` (0.35.0) is another hash than the hash of the release. The entry does not stand for the app: it stays as it is, the app is built (as `registry/n7-x-short-name`), and a second entry is written.\nRed before c2a: no app is read (exit 2). The expected files are baked from the analog world in which the entry has an unrelated name (the calls are the same).\n")):
        d = os.path.join(ANALOG, cid)
        copy(os.path.join(ROOT, ".tmp/analog/registry/n7-x-short-name"), d)
        write(os.path.join(d, "rules"), rules)
        name = "niclas-ahden/joy/joy" if cid.endswith("same-hash") else "acme/zzz/zzz"
        url = f"https://github.com/niclas-ahden/joy/releases/download/0.35.0/joy-{bundle}.tar.zst"
        entry(os.path.join(d, "given/home"), H2, name, "0.35.0", bundle, name.split("/")[-1], url)
    print("analog5 written")

def replace_in(dst, subs, only=("stdout", "stderr", "calls.log", "tree.diff", "exit")):
    for f in only:
        p = os.path.join(dst, "expect", f)
        if os.path.exists(p):
            t = open(p).read()
            for a, b in subs:
                t = t.replace(a, b)
            open(p, "w").write(t)

def final():
    def take(cid):
        src = os.path.join(ANALOG, cid); dst = os.path.join(CASES, cid)
        if not os.path.isdir(os.path.join(src, "expect")): sys.exit(cid + ": not baked")
        shutil.rmtree(dst, ignore_errors=True); shutil.copytree(src, dst)
        return dst
    # n17: the entry `acme/qux/zzz` becomes `acme/qux/qux` (the binary `zzz` is `qux`)
    dst = take("x/n17-offline-exact-wins")
    d = os.path.join(dst, "given/home", XDIR, H2)
    os.rename(os.path.join(d, "zzz"), os.path.join(d, "qux"))
    p = os.path.join(d, "manifest.json"); t = open(p).read(); open(p, "w").write(t.replace("acme/qux/zzz", "acme/qux/qux"))
    write(os.path.join(d, "qux"), "xbin acme/qux/qux 2.0.0\n")
    replace_in(dst, [("acme/qux/zzz", "acme/qux/qux")])
    # n18
    dst = take("x/n18-offline-one-other")
    d = os.path.join(dst, "given/home", XDIR, QUX_DIR)
    os.rename(os.path.join(d, "qux"), os.path.join(d, "engine"))
    p = os.path.join(d, "manifest.json"); t = open(p).read(); open(p, "w").write(t.replace('"name":"acme/qux"', '"name":"acme/qux/engine"'))
    replace_in(dst, [('"name":"acme/qux"', '"name":"acme/qux/engine"'), (f"{QUX_DIR}/qux", f"{QUX_DIR}/engine"), ("using cached qux", "using cached engine")])
    # n19: the stop
    dst = take("x/n19-offline-two-others")
    replace_in(dst, [("exit 15", "exit 2")], only=("stdout",))
    p = os.path.join(dst, "expect/stderr")
    write(p, "tln: error[usage]: acme/qux has apps with 2 names: acme/qux/engine, acme/qux/helper. Name one of them.\n")
    write(os.path.join(dst, "expect/exit"), "0\n")
    # n20, n21: the registry answer has the app in `apps`
    n7 = os.path.join(CASES, "registry/n7-x-short-name")
    reg = "fx/http/127.0.0.1%3A9/v1/packages/niclas-ahden/joy/releases"
    new_body = open(os.path.join(n7, reg)).read()
    for cid in ("x/n20-online-same-hash", "x/n21-online-other-hash"):
        src = os.path.join(ANALOG, cid)
        old_body = open(os.path.join(src, reg)).read()
        dst = take(cid)
        write(os.path.join(dst, reg), new_body)
        d = os.path.join(dst, "given/home", XDIR, H2)
        p = os.path.join(d, "manifest.json")
        t = open(p).read()
        t = t.replace(f"joy-{A}", A).replace(f"joy-{OTHER}", OTHER)
        if cid.endswith("same-hash"):
            t = t.replace('"name":"niclas-ahden/joy/joy"', '"name":"niclas-ahden/joy"')
            os.rename(os.path.join(d, "joy"), os.path.join(d, "joy"))
        else:
            t = t.replace('"name":"acme/zzz/zzz"', '"name":"niclas-ahden/joy"')
            os.rename(os.path.join(d, "zzz"), os.path.join(d, "joy"))
        open(p, "w").write(t)
        subs = [("+" + old_body, "+" + new_body), (f"joy-{A}.tar.zst", f"{A}.tar.zst")]
        if cid.endswith("same-hash"):
            subs += [('"name":"niclas-ahden/joy/joy","source"', '"name":"niclas-ahden/joy","source"')]
        replace_in(dst, subs)
    print("final5 written")

if __name__ == "__main__":
    {"analog": analog, "final": final}[sys.argv[1]]()
