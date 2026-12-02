#!/usr/bin/env python3
"""Slice 277b2: turns the baked expect/ files of the `stand` cases into the expect/ files of the `final` cases.
Usage: fix.py <stand root, baked> <cases root to write the expect/ dirs>   (the given/ and fx/ files come from gen.py <root> final)
Rule: S (the stand-in nightly) becomes the twin id, then the by-hand parts of each case (the comments below)."""
import os, shutil, sys

stand, out = sys.argv[1], sys.argv[2]
P = "nightly-2026-10-14-38a3029"
S = "nightly-2026-10-14-38a302a"
T = P + "-safe"
CASES = ["verify/sf20-verify-twin", "verify/sf21-twin-facts-not-plain", "verify/sf22-plain-facts-not-twin",
         "registry/sf23-verify-closure-twin", "probe/sf24-probe-twin", "verify/sf25-no-twin",
         "verify/sf26-twin-refused", "update/sf27-update-twin", "add/sf28-add-twin"]


def rd(case, f):
    p = os.path.join(stand, case, "expect", f)
    return open(p).read() if os.path.exists(p) else None


def wr(case, f, text):
    p = os.path.join(out, case, "expect", f)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "w").write(text)


for case in CASES:
    files = os.listdir(os.path.join(stand, case, "expect"))
    for f in files:
        t = rd(case, f)
        if case.endswith("sf21-twin-facts-not-plain"):
            wr(case, f, t)  # the same in both modes: no setting, no stand-in
            continue
        if case.startswith("registry/sf23") and f == "calls.log":
            # Q667: one request, 2 windows, the twin first, then the plain id
            old = '"compilers":{"from":"%s","to":"%s"}' % (S, S)
            assert old in t
            t = t.replace(old, '"compilers":[{"from":"%s","to":"%s"},{"from":"%s","to":"%s"}]' % (T, T, P, P))
        if case.endswith("sf25-no-twin"):
            if f == "calls.log":
                # run 1: the calls of the stand up to the db write of the list, then the ask for the tag (Q277b-3 (b)), then the stop. Run 2 as baked.
                marker = "db_write $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 pinned=1\n"
                head, rest = t.split(marker, 1)
                t = head + marker + "programs gh\nhttp_get https://api.github.com/repos/roc-lang/nightlies/releases/tags/%s\n  User-Agent: tln/0.0.2\n" % T + rest
            if f == "stderr":
                t = ("tln: error[no_tuple]: %s has no -safe build for linux_x86_64, and safe-roc = true (config.toml). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0.\n") % P
            if f == "exit":
                t = t
        if case.endswith("sf26-twin-refused") and f == "stderr":
            # Q277b2-1 (a): the consent text of the command, with the twin id and `, mapped by safe-roc` (by hand; one line for each run)
            line = "tln: error[consent]: the compiler %s (the roc: entry of the header, mapped by safe-roc) is not installed. TALON_AUTO_INSTALL=no refuses the download. Run: tln roc install %s, pass --allow-downloads, or set TALON_AUTO_INSTALL=yes." % (T, T)
            t = "\n".join([line] * 3) + "\n"
        # the header keeps the plain pin (F4): only the toolchain dir and the tag in texts are the twin
        t = t.replace('roc: "%s"' % S, 'roc: "%s"' % P)
        t = t.replace('roc stays %s' % S, 'roc stays %s' % P)
        t = t.replace(S, T)
        wr(case, f, t)
    if case.endswith("sf25-no-twin"):
        s = rd(case, "stdout").replace("exit 2\n== env:TALON_SAFE_ROC=0", "exit 10\n== env:TALON_SAFE_ROC=0")
        wr(case, "stdout", s)
