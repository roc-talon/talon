#!/usr/bin/env python3
"""Slice 315 (docs/slices/315-tool-no-pin.md): make the fixtures of the L2 cases tool/np*.
Each case is made twice from the world of tool/ti3-compiler:
  - the case itself: the apps have no `roc:` pin (`tests/commands/cases/tool/<name>/`),
  - its ANALOG (`.tmp/analog/tool/<name>/`): the same world, but each app has a pin. Today's code bakes the analog (`CASES=.tmp/analog UPDATE=1 tests/commands/run.sh`), and
    `derive_l2.py` turns the baked files of the analog into the expected files of the case (the lines that the design changes, read by hand afterwards).
Run from the repo root: python3 research/slice-315-gen/gen_l2.py  (it overwrites the np* cases: the test agent runs it once, the output is kept)."""
import os, re, shutil, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BASE = f"{ROOT}/tests/commands/cases/tool/ti3-compiler"
OUT = f"{ROOT}/tests/commands/cases/tool"
ANA = f"{ROOT}/.tmp/analog/tool"
PIN = "nightly-2026-10-11-1a2b3c4"
CAND = "nightly-2026-10-16-1df370f"  # the newest release of the channel at TALON_NOW 2026-10-19 (min-release-age 2 days: 2026-10-17T15:00 is too new)
PASS = "0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}"
FAIL = "1\t../fixtures/check/out/build-errors.stdout\t../fixtures/check/out/build-errors.stderr\t-"
HASH = {"ev": "5v3ePfk4hs47DHKiXUGzcs32MpR2he8jTSeMu3xVy26t", "two": "4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d", "three": "Qvo1hhn2s2AjTeVZGsRwHQ2uUR86QtTzT8zjSSBVpwa",
        "again": "BgpBZCTSZxetcjJtSskqJkeCDBCQ7DLTy3wBpQTPUd2H", "cancel": "6W2D9afnadgfSzQxdi8zWbY9E1SdUcJPV5YkfVarRSAh", "redo": "ET5aoEpCfPAvzERkhUTPGG6poYnVpDaBgqD1ch5J4C7",
        "dl": "7MCdeb81pu5YTECX7CEShdmnjvuCLn3bASwre1G6tFpY", "evp": "GjXR9Z7ndtZhvfygxTmXRAq31mq84eJDj9P7YcYYUvC2"}
ALIAS = {"two2": "two"}  # another name for the same bundle (the same closure facts)

def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def make(root, name, pinned, cmds, probes, answers=None, tty=True, now="2026-10-19T00:00:00Z", pin=PIN, sed_jobs=None, units=None, drop_src_pin=True):
    d = f"{root}/{name}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(BASE, d, ignore=shutil.ignore_patterns("expect", "rules"))
    w(f"{d}/entry", "commands\n")
    w(f"{d}/fx/commands", "\n".join(cmds) + "\n")
    w(f"{d}/fx/probes", "# One row for each build, in order (the build probes of the case; a check of an app in a package dir is a unit probe: fx/units).\n" + "".join(p + "\n" for p in probes))
    if answers is not None:
        w(f"{d}/fx/answers", "".join(a + "\n" for a in answers))
    else:
        os.remove(f"{d}/fx/answers")
    if not tty:
        os.remove(f"{d}/fx/tty")
    env = open(f"{d}/fx/env").read().replace("2026-10-15T12:00:00Z", now)
    w(f"{d}/fx/env", env)
    for f in os.listdir(f"{d}/fx/src"):
        p = f"{d}/fx/src/{f}"
        t = open(p).read()
        t = re.sub(r'\troc: "[^"]*",\n', f'\troc: "{pin}",\n' if pinned else "", t)
        w(p, t)
    if units is not None:
        w(f"{d}/fx/units", units)
    # the apps with another name and the same bundle (acme/two2)
    for alias, base in ALIAS.items():
        if any(f"acme/{alias}" in c for c in cmds):
            s = open(f"{d}/fx/http/api.github.com/repos/acme/{base}/releases%3Fper_page=100").read().replace(f"acme/{base}/", f"acme/{alias}/")
            w(f"{d}/fx/http/api.github.com/repos/acme/{alias}/releases%3Fper_page=100", s)
    if sed_jobs:
        j = open(f"{d}/fx/jobs").read()
        for a, b in sed_jobs:
            j = j.replace(a, b)
        w(f"{d}/fx/jobs", j)
    return d

def both(name, ana_cmds=None, **kw):
    make(OUT, name, False, **kw)
    if ana_cmds is not None:
        kw = dict(kw, cmds=ana_cmds)
    make(ANA, name, True, **kw)

cand_jobs = [("nightly-2026-10-11-1a2b3c4.0123456789abcdef.tmp/roc check", f"{CAND}.0123456789abcdef.tmp/roc check"), ("compat-1a2b3c4", "compat-1df370f")]
NI = "env:TALON_INTERACTIVE=0"

# U2: an installed release is known to work (a local pass of the closure: the facts of `compat.tsv` for acme/ev and acme/evp). A person: no question, no check.
both("np1-u2-local", cmds=["tool install acme/ev", "tool install acme/evp --json"], probes=[PASS, PASS])
# U3 (a person, a flag-less run): the first installed release fails, the next one works. No question in any mode. Then U9: the same bundle under another name finds the pass of the first run and builds with it, no check.
# The pin of the analog is P with the world of ti3-compiler: A is the selected compiler.
both("np2-u3-try", cmds=["tool install acme/two", f"tool install acme/two2 {NI}", f"tool install acme/three {NI}"], ana_cmds=["tool install acme/two --roc installed", f"tool install acme/two2 {NI}", f"tool install acme/three {NI}"], probes=[FAIL, PASS, PASS, PASS], answers=[])
# U4: no installed release builds the app. A person is asked once, with the newest release of the channel as the candidate: answer 1 downloads it and builds with it.
both("np3-u4-download", cmds=["tool install acme/dl"], ana_cmds=["tool install acme/dl --roc installed"], probes=[PASS], answers=["1"], pin=CAND, sed_jobs=cand_jobs)

# U4 option 3 (a person cancels): exit 13 and nothing is downloaded. All 4 checks of acme/cancel fail, so the prompt follows the try.
both("np4a-u4-cancel", cmds=["tool install acme/cancel"], ana_cmds=["tool install acme/cancel --roc installed"], probes=[], answers=["3"], pin=CAND, sed_jobs=cand_jobs)
# U4 with no person and no consent: exit 13. The text names the flags that work for a tool with no pin.
both("np4b-u4-no-consent", cmds=[f"tool install acme/dl {NI}"], ana_cmds=[f"tool install acme/dl {NI}"], probes=[], pin=CAND, sed_jobs=cand_jobs)
# U7 `--roc installed` with a person: the try, then the prompt of the download (no flag is consent for a download).
both("np4c-u7-installed-person", cmds=["tool install acme/again --roc installed"], probes=[], answers=["3"], pin=CAND, sed_jobs=cand_jobs)
# U7 `--roc installed` with no person: the try only, then exit 13.
both("np4d-u7-installed-no-person", cmds=[f"tool install acme/redo --roc installed {NI}"], probes=[FAIL], pin=CAND, sed_jobs=cand_jobs)
# U4 `--yes` is the consent: no prompt, the download starts.
both("np5-u4-yes", cmds=[f"tool install acme/dl --yes {NI}"], ana_cmds=[f"tool install acme/dl --yes {NI}"], probes=[PASS], pin=CAND, sed_jobs=cand_jobs)
# U7 `--roc pinned`: exit 2, there is no pin. Same place as the stop of R-T29 today (after the unpack of the bundle).
both("np6-u7-pinned", cmds=["tool install acme/two --roc pinned"], ana_cmds=["tool install acme/two --roc pinned"], probes=[])

# U6: nothing is installed. The unpack of the bundle needs a compiler (R-FE4): one consent (here TALON_AUTO_INSTALL=yes) installs the newest release of the channel, and U3 tries it. No second question.
def make_np7(root, pinned):
    d = f"{root}/np7-u6-nothing-installed"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(f"{OUT}/tc2-nothing", d, ignore=shutil.ignore_patterns("expect", "rules"))
    w(f"{d}/entry", "commands\n")
    p = f"{d}/fx/src/x-1.0.0.src"
    t = open(p).read()
    w(p, re.sub(r'\troc: "[^"]*",\n', f'\troc: "{PIN}",\n' if pinned else "", t))
    w(f"{d}/fx/units", "# <bundle hash>:<compiler id> <TAB> code <TAB> stdout <TAB> stderr. A check with no row passes.\n")
    w(f"{d}/fx/commands", "tool install acme/x env:TALON_AUTO_INSTALL=yes\n")

make_np7(OUT, False)
make_np7(ANA, True)

# U2 (registry), U3 and U4 (the registry candidate) with a registry: the world of tool/t30a-registry-pass.
T30A = f"{OUT}/t30a-registry-pass"
RV = "fx/http/127.0.0.1%3A9/v1"
def make_np8(root, pinned):
    d = f"{root}/np8-registry"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(T30A, d, ignore=shutil.ignore_patterns("expect", "rules"))
    w(f"{d}/entry", "commands\n")
    cmds = ["tool install acme/x", "tool install acme/y --roc installed" if pinned else "tool install acme/y", "tool install acme/v --roc installed" if pinned else "tool install acme/v"]
    w(f"{d}/fx/commands", "\n".join(cmds) + "\n")
    w(f"{d}/fx/answers", "3\n")
    w(f"{d}/fx/probes", "# One row for each build, in order: acme/x with C passes (run 1); acme/y with A fails, then with C passes (run 2). acme/v builds nothing (run 3: A and C fail its check).\n" + "\n".join([PASS, FAIL, PASS]) + "\n")
    w(f"{d}/fx/units", "# <bundle hash>:<compiler id> <TAB> code <TAB> stdout <TAB> stderr. A check with no row passes. acme/v (4twp...) fails its check with each compiler.\n4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d\t1\t-\t../fixtures/check/out/syntax.stderr\n")
    for f in os.listdir(f"{d}/fx/src"):
        p = f"{d}/fx/src/{f}"
        t = open(p).read()
        pin = "nightly-2026-10-12-2664a27" if f.startswith("v-") else PIN
        w(p, re.sub(r'\troc: "[^"]*",\n', f'\troc: "{pin}",\n' if pinned else "", t))
    # the registry knows a pass of acme/v for the release 2664a27 (not installed). The channel has a newer release, 91fa0c2 (log_index 12).
    cp = f"{d}/{RV}/artifacts/4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d/compat"
    t = open(cp).read().replace('"from":"nightly-2026-10-05-aaaaaaa"', '"from":"nightly-2026-10-12-2664a27"').replace('"to":"nightly-2026-10-14-38a3029"', '"to":"nightly-2026-10-12-2664a27"')
    w(cp, t)
    tp = f"{d}/{RV}/toolchains%3Fafter=0"
    t = open(tp).read().replace('"log_index":11}]', '"log_index":11},{"tag":"nightly-2026-10-13-91fa0c2","target":"linux_x86_64","asset_name":"roc_nightly-linux_x86_64-2026-10-13-91fa0c2.tar.gz","sha256":"b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78","size":73800000,"published_at":1791903600000,"log_index":12}]')
    w(tp, t)
    os.rename(f"{d}/{RV}/toolchains%3Fafter=11", f"{d}/{RV}/toolchains%3Fafter=12")
    os.rename(f"{d}/{RV}/toolchains%3Fafter=11.meta", f"{d}/{RV}/toolchains%3Fafter=12.meta")

make_np8(OUT, False)
make_np8(ANA, True)

def strip_pin(path, pin):
    t = open(path).read()
    w(path, re.sub(r'\troc: "[^"]*",\n', f'\troc: "{pin}",\n' if pin else "", t))

def copy_world(src, root, name, ignore=("expect", "rules")):
    d = f"{root}/{name}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(src, d, ignore=shutil.ignore_patterns(*ignore))
    return d

# `tln x` (R-X1): the order of R-T30 is the order of `tool install`. The world of x/x1-run: A = nightly-2026-10-14-38a3029 is the default and installed. The pin of the analog is not installed.
def make_np9(root, pinned):
    d = copy_world(f"{ROOT}/tests/commands/cases/x/x1-run", root, "np9-x")
    w(f"{d}/fx/commands", "x acme/foo -- a b\n")
    strip_pin(f"{d}/fx/src/foo-1.1.0.src", PIN if pinned else None)
    return d

# A project tool (R-PT6): `install --frozen` builds the tool q of project p5 (the url is locked, no binary).
def make_np10(root, pinned):
    d = copy_world(f"{ROOT}/tests/commands/cases/ptool/pt2-install", root, "np10-project-tool")
    w(f"{d}/fx/commands", "install --frozen --file p5/main.roc\n")
    w(f"{d}/fx/probes", "# One row for each build, in order (the build probes of the case).\n" + PASS + "\n")
    strip_pin(f"{d}/fx/src/qq-1.0.0.src", PIN if pinned else None)
    return d

# `tool update` (R-T24, R-T25): the new release of foo has no pin, and A has a recorded pass for its closure (U2): no download, no prompt.
def make_np11(root, pinned):
    d = copy_world(f"{ROOT}/tests/commands/cases/tool/tu3-evidence", root, "np11-update-known")
    strip_pin(f"{d}/fx/src/foo-1.2.0.src", "nightly-2026-10-11-1a2b3c4" if pinned else None)
    return d

# `tool install --git` (R-T23): the app of the commit has no pin. A is installed, nothing is known: U3 tries A (check, then build).
def make_np12(root, pinned):
    d = copy_world(f"{ROOT}/tests/commands/cases/tool/tg1-git", root, "np12-git")
    w(f"{d}/fx/commands", "tool install --git acme/gapp@main\n")
    strip_pin(f"{d}/fx/src/gapp.src", PIN if pinned else None)
    if pinned:
        # FINDING (slice 315): the check of the try (`ToolTry.check!`) runs in `Package(<bundle>)`, and the bundle of a git source is its commit, whose dir does not exist (the source is in `<temp>/src`). Today the check of a `--git` app gives `not started: NotFound`.
        # The analog has that dir, so that today's code goes on; `derive_l2.py` moves the dir of the check probe to the dir of the build (the dir that the code must use).
        w(f"{d}/given/home/.cache/roc/packages/aaaaaaaa5e8a2f4b6c0d9e1a7f3b5c8d2e4f6a1b/.keep", "")
    return d

for mk in (make_np9, make_np10, make_np11, make_np12):
    mk(OUT, False)
    mk(ANA, True)

# The guard: an app WITH a pin has exactly the calls of today (the cases of this file with pinned apps, baked with today's code and read). The question R-NI8 with the option 2, the download prompt, the evidence.
make(OUT, "np0-guard-pin", True, cmds=["tool install acme/ev", "tool install acme/two", "tool install acme/dl"], probes=[PASS, FAIL, PASS, PASS], answers=["2", "1"], pin=PIN, sed_jobs=None)


# ---- Answers of 2026-12-20 (N1 to N7) ----
def toolchain(d, tid, release=False):
    body = '{"format":1,"id":"%s","url":"http://127.0.0.1:1/dl/%s","sha256":"00","sha256_source":"registry","typed":"%s","compat":null,"installed_at":"2026-12-01T12:00:00Z","published_at":"2026-12-01T12:00:00Z"}' % (tid, tid, tid) if release else '{"format":1,"id":"%s","compat":"bbbbbbb"}' % tid
    w(f"{d}/given/home/.cache/roc/toolchains/{tid}/.talon.json", body + ("" if release else "\n"))

# N1: releases first, then nightlies, the selected compiler before all. Installed: the release 0.1.0 and the nightlies A and B; `default-roc = B`. The order of the try is B, 0.1.0, A (not A, B, 0.1.0).
# The analog has a pin that is a release (0.2.0, not installed): `candidates_for` puts the releases first for such a pin, as it does for no pin.
def make_np23(root, pinned):
    d = make(root, "np23-n1-order", pinned, cmds=["tool install acme/two"], probes=[FAIL, PASS], answers=[], pin="0.2.0")
    if pinned:
        w(f"{d}/fx/commands", "tool install acme/two --roc installed\n")
    shutil.rmtree(f"{d}/given/home/.cache/roc/toolchains/nightly-2026-10-05-aaaaaaa")
    shutil.rmtree(f"{d}/given/home/.cache/roc/toolchains/nightly-2026-10-01-bbbbbbb")
    toolchain(d, "0.1.0", True)
    w(f"{d}/given/home/.config/talon/config.toml", 'default-roc = "nightly-2026-10-12-2664a27"\n\n[probe]\ntimeout = 20\n')
    w(f"{d}/fx/units", "# <bundle hash>:<compiler id> <TAB> code <TAB> stdout <TAB> stderr. A check with no row passes. acme/two (4twp...) fails the check with A only.\n4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d:nightly-2026-10-14-38a3029\t1\t-\t../fixtures/check/out/syntax.stderr\n")
make_np23(OUT, False)
make_np23(ANA, True)

# U5: no candidate is left: the 4 installed releases and the newest release of the channel (also installed) all fail. Exit 11.
def make_np14(root, pinned):
    d = make(root, "np14-u5-none-left", pinned, cmds=[f"tool install acme/dl {NI}"], probes=[], pin=PIN)
    if pinned:
        w(f"{d}/fx/commands", f"tool install acme/dl --roc installed {NI}\n")
    toolchain(d, CAND)
    sj = [("nightly-2026-10-11-1a2b3c4.0123456789abcdef.tmp/roc check", f"{CAND}.0123456789abcdef.tmp/roc check")]
make_np14(OUT, False)
make_np14(ANA, True)

# U6 with a failing release: nothing is installed, the unpack compiler (the newest of the channel) fails the check, and it is the only release: no candidate is left. The world of tc2-nothing.
def make_np15(root, pinned, variant=""):
    name = "np15-u6-one-fails" + variant
    d = copy_world(f"{OUT}/tc2-nothing", root, name)
    w(f"{d}/entry", "commands\n")
    strip_pin(f"{d}/fx/src/x-1.0.0.src", PIN if pinned else None)
    if pinned:
        w(f"{d}/fx/commands", "tool install acme/x --roc installed env:TALON_AUTO_INSTALL=yes" + (" env:TALON_INTERACTIVE=0" if not variant else "") + "\n")
        if variant:
            w(f"{d}/fx/answers", "3\n")
    else:
        w(f"{d}/fx/commands", "tool install acme/x env:TALON_AUTO_INSTALL=yes\n")
make_np15(OUT, False)
make_np15(ANA, True)
make_np15(ANA, True, "x")

# N2: `--roc pinned` with a registry: exit 2 at once, no compat request and no list request after the unpack.
def make_np6b(root, pinned):
    d = copy_world(T30A, root, "np6b-u7-pinned-registry")
    w(f"{d}/entry", "commands\n")
    w(f"{d}/fx/commands", "tool install acme/x --roc pinned\n")
    w(f"{d}/fx/probes", "")
    for f in os.listdir(f"{d}/fx/src"):
        strip_pin(f"{d}/fx/src/{f}", None)
make_np6b(OUT, False)

# N3 and U5 with a registry: the registry pass is a release that failed here before (a check row of the bundle), so the candidate is the newest of the channel (91fa0c2), which did not fail.
def make_np13(root, pinned):
    d = copy_world(T30A, root, "np13-u5-registry-failed")
    w(f"{d}/entry", "commands\n")
    w(f"{d}/fx/commands", "tool install acme/v --roc installed\n" if pinned else "tool install acme/v\n")
    w(f"{d}/fx/answers", "3\n")
    w(f"{d}/fx/probes", "")
    w(f"{d}/fx/units", "4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d\t1\t-\t../fixtures/check/out/syntax.stderr\n")
    w(f"{d}/fx/env", open(f"{d}/fx/env").read().replace("2026-10-15T12:00:00Z", "2026-10-16T12:00:00Z"))
    for f in os.listdir(f"{d}/fx/src"):
        strip_pin(f"{d}/fx/src/{f}", "nightly-2026-10-13-91fa0c2" if pinned and f.startswith("v-") else None)
    cp = f"{d}/{RV}/artifacts/4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d/compat"
    t = open(cp).read().replace('"from":"nightly-2026-10-05-aaaaaaa"', '"from":"nightly-2026-10-12-2664a27"').replace('"to":"nightly-2026-10-14-38a3029"', '"to":"nightly-2026-10-12-2664a27"')
    w(cp, t)
    tp = f"{d}/{RV}/toolchains%3Fafter=0"
    t = open(tp).read().replace('"log_index":11}]', '"log_index":11},{"tag":"nightly-2026-10-13-91fa0c2","target":"linux_x86_64","asset_name":"roc_nightly-linux_x86_64-2026-10-13-91fa0c2.tar.gz","sha256":"b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78","size":73800000,"published_at":1791903600000,"log_index":12}]')
    w(tp, t)
    os.rename(f"{d}/{RV}/toolchains%3Fafter=11", f"{d}/{RV}/toolchains%3Fafter=12")
    os.rename(f"{d}/{RV}/toolchains%3Fafter=11.meta", f"{d}/{RV}/toolchains%3Fafter=12.meta")
    cs = f"{d}/given/home/.cache/roc/talon/compat.tsv"
    w(cs, open(cs).read().rstrip("\n") + "\nfact\t4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d\tnightly-2026-10-12-2664a27\tany\tfail\tmain.roc\t\n")
make_np13(OUT, False)
make_np13(ANA, True)


NIGHTLIES = f"{BASE}/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100"
def add_nightlies(d):
    w(f"{d}/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100", open(NIGHTLIES).read())

# N5, `tln x`: no release works for the app (the check fails with both installed compilers), no person, no consent: exit 13 with P3. `--yes` and `TALON_AUTO_INSTALL=yes` work for `x` (R-DL5, Q719).
def make_np19(root, pinned):
    d = copy_world(f"{ROOT}/tests/commands/cases/x/x1-run", root, "np19-x-no-consent")
    w(f"{d}/fx/commands", "x acme/foo -- a b\n")
    strip_pin(f"{d}/fx/src/foo-1.1.0.src", "nightly-2026-10-12-2664a27" if pinned else None)  # the newest release of the channel at TALON_NOW 2026-10-15 (the candidate of U4)
    w(f"{d}/fx/units", "# <bundle hash> <TAB> code <TAB> stdout <TAB> stderr. A check with no row passes. acme/foo 1.1.0 fails its check with each compiler.\nAL3LZTP3UWR21xDHSrJudR7Cb5ofsXBNqdwip4kv6fVY\t1\t-\t../fixtures/check/out/syntax.stderr\n")
    w(f"{d}/fx/probes", "")
    add_nightlies(d)
make_np19(OUT, False)
make_np19(ANA, True)

# N5, a project tool: the same, for `install --frozen`. The flag that works here is `--allow-downloads` (R-DL5, Q719: it answers the unpack and the pin download of a project tool).
def make_np20(root, pinned):
    d = copy_world(f"{ROOT}/tests/commands/cases/ptool/pt2-install", root, "np20-project-no-consent")
    w(f"{d}/fx/commands", "install --frozen --file p5/main.roc\n")
    w(f"{d}/fx/probes", "")
    strip_pin(f"{d}/fx/src/qq-1.0.0.src", "nightly-2026-10-12-2664a27" if pinned else None)
    w(f"{d}/fx/units", "# <bundle hash> <TAB> code <TAB> stdout <TAB> stderr. A check with no row passes. acme/qq (3woEsJV...) fails its check with each compiler.\n3woEsJVfBenpW8p6JocwhEv3hZBdXQ1PZMqvyoZmGAot\t1\t-\t../fixtures/check/out/syntax.stderr\n")
    add_nightlies(d)
make_np20(OUT, False)
make_np20(ANA, True)


# N6, `--offline`: nothing is downloaded, so U3 is permitted. The release list and the bundles are in the cache (given), and the world of ti3-compiler is as before.
def offline_cache(d, app, pinned, pin):
    h = HASH[app]
    base = f"{d}/given/home/.cache/roc"
    w(f"{base}/talon/index/github/acme/{app}/1.json", open(f"{d}/fx/http/api.github.com/repos/acme/{app}/releases%3Fper_page=100").read())
    w(f"{base}/talon/index/github/acme/{app}/1.meta", "")
    w(f"{d}/fx/mtimes", f"acme/{app}/1.meta 1792367400\n")  # 2026-10-18T23:50:00Z: the line `index: cached at ...` is the same in each run
    t = open(f"{d}/fx/src/{app}-1.0.0.src").read()
    w(f"{base}/packages/{h}/main.roc", t)
    w(f"{base}/packages/CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA/main.roc", open(f"{d}/fx/src/platform-basic-cli.src").read())

def make_np21(root, pinned):
    d = make(root, "np21-offline-works", pinned, cmds=["tool install acme/two --offline"], probes=[PASS], answers=[])
    if pinned:
        w(f"{d}/fx/commands", "tool install acme/two --roc installed --offline\n")
    offline_cache(d, "two", pinned, PIN)
make_np21(OUT, False)
make_np21(ANA, True)

def make_np22(root, pinned, variant, cmds, ana_cmds, answers):
    d = make(root, "np22-offline-stop" + variant, pinned, cmds=ana_cmds if pinned else cmds, probes=[], answers=answers, pin=CAND)
    offline_cache(d, "dl", pinned, CAND)
for v, c, a, ans in [("", ["tool install acme/dl --offline"], ["tool install acme/dl --roc installed --offline"], ["3"])]:
    make_np22(OUT, False, v, c, a, ans)
    make_np22(ANA, True, v, c, a, ans)

WORLD = ("Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725): the apps have NO `roc:` pin (the entry `commands`). The world of `ti3-compiler`: 4 installed compilers (A = nightly-2026-10-14-38a3029, B = nightly-2026-10-12-2664a27, C = nightly-2026-10-05-aaaaaaa, D = nightly-2026-10-01-bbbbbbb), "
         "`default-roc = A`, `[probe] timeout = 20`, `TALON_REGISTRY=direct`, a fake tty (a person) unless a run has `env:TALON_INTERACTIVE=0`, `TALON_NOW=2026-10-19T00:00:00Z`. The newest release of the channel (R-SO23, `min-release-age` 2 days) is nightly-2026-10-16-1df370f (73.2 MB): it is not installed. "
         "The checks of an app are the rows of `fx/units`, the builds are the rows of `fx/probes` in order. The expected files were made from the pinned analog of the case with today's code (`research/slice-315-gen/`), then edited for the lines that the design changes, and read by hand.")
RULES = {
 "np1-u2-local": ("R-T30 R-T13 R-T21 R-J1 R-SE8", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/ev` | U2: `compat.tsv` has a local pass of B and C for the closure of acme/ev and a fail of A. B is first (newer before older). No question, no check, one build with B. The line `built with B (the app has no roc: pin)` (P1, U8) follows the `building` line | U1, U2, U8, R-T30 (2) |
| 2 | `tool install acme/evp --json` | the local pass of D only: one build with D. The envelope has `nightly` D (U10: the release of the build). The line P1 is on stderr, not in the envelope | U2, U8, U10, R-J1 |
"""),
 "np2-u3-try": ("R-T30 R-T14 R-T17 R-T18 R-T19 R-T21 R-NI8", WORLD + """
The answers file is empty: a question in any run fails the case.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/two` (a person) | no fact. U3: no question, also with a person (nothing is downloaded). `trying 4 installed compiler releases`, the 4 checks in one round (A fails), then the builds in order: B fails, C passes. `built with C (...)`. Each pass and fail is a fact (U9) | U3, U8, U9, R-T18, R-T19, R-T21 |
| 2 | `tool install acme/two2 env:TALON_INTERACTIVE=0` | the same bundle under another name. The facts of run 1 are U2: the local pass of C. No check, no try line, no build of B: one build with C | U2, U9 |
| 3 | `tool install acme/three env:TALON_INTERACTIVE=0` | no person: the same try. A, C and D fail the check, B passes the check and the build: one build with B. No stop, no flag needed (nothing is downloaded) | U3, U8 |
"""),
 "np3-u4-download": ("R-T30 R-NI8 R-T20 R-DL1 R-DL3 R-SO23", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/dl` (answer `1`) | no installed release builds acme/dl (the 4 checks fail: the try, R-T20 list). The prompt (P2) offers the newest release of the channel, 1df370f, with the list of the 4 failed releases and the options 1 and 3. `1`: the download and one build with it. A is selected, so `default-roc` stays. The line P1 follows the `building` line | U3, U4, U8, R-NI8, R-DL1 |
"""),
 "np4a-u4-cancel": ("R-T30 R-NI8 R-T20 R-NM5", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/cancel` (answer `3`) | the try (4 checks fail), the prompt P2, `3`: exit 13, nothing downloaded and no build (P5, no `--roc pinned` in the text) | U4, R-NI8, R-NM5 |
"""),
 "np4b-u4-no-consent": ("R-T30 R-T16 R-NM5 R-DL4", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/dl env:TALON_INTERACTIVE=0` | no person and no flag: the try (4 checks fail), then exit 13. The text (P3) lists the 4 releases, names the candidate and the flags that work (`--yes`, `TALON_AUTO_INSTALL=yes`), and not `--roc pinned`. The compiler list is read (the candidate is named): the calls of the offer of the prompt, with no `ask` | U4, R-T16, R-DL4 |
"""),
 "np4c-u7-installed-person": ("R-T30 R-NI8 R-T20 R-NM10", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/again --roc installed` (answer `3`) | `--roc installed` is the try only (no consent for a download, R-NM10): the 4 checks fail, then a person sees the prompt P2. `3`: exit 13 | U7, U4 |
"""),
 "np4d-u7-installed-no-person": ("R-T30 R-T16 R-T20 R-NM5", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/redo --roc installed env:TALON_INTERACTIVE=0` | the try: A, C and D fail the check, B passes the check and fails the build. No person: exit 13, the text P3 with the 4 releases and their first error line. No download | U7, U4, R-T20 |
"""),
 "np5-u4-yes": ("R-T30 R-DL1 R-DL5 R-NM9", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/dl --yes env:TALON_INTERACTIVE=0` | the try fails (4 checks), then `--yes` is the consent: no prompt, `downloading 1df370f (73.2 MB)`, one build with it, `built with ...` (P1) | U4, U8, R-DL5 |
"""),
 "np6-u7-pinned": ("R-T30 R-T29 R-NM10", WORLD + """

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/two --roc pinned` | there is no pin: exit 2 (kind usage, P4), at the place where the stop of R-T29 is today (after the unpack of the bundle and of the platform, before any try, any fact and any download). Answer N2 confirms the place | U7, N2 |
"""),
 "np7-u6-nothing-installed": ("R-T30 R-FE4 R-SO23 R-SO15 R-DL1", """Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725): the app has NO `roc:` pin. The world of `tc2-nothing`: no compiler, no `default-roc`, no `roc` on `PATH`, `TALON_NOW=2026-10-15T12:00:00Z`, `TALON_AUTO_INSTALL=yes` is the one consent. The app passes its check with each compiler.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/x env:TALON_AUTO_INSTALL=yes` | the unpack of the bundle needs a compiler (R-FE4): the latest of the channel (B) is downloaded and becomes `default-roc`. It is then an installed release: U3 tries it (`trying 1 installed compiler release`), the check and the build pass. One consent, no second question and no second download | U6, U3, U8, R-FE4, R-SO15 |
"""),
 "np8-registry": ("R-T30 R-T13 R-T21 R-AP4 R-NI8 R-AP80", """Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725): the apps have NO `roc:` pin. The world of `t30a-registry-pass`: the registry http://127.0.0.1:9, A = nightly-2026-10-14-38a3029 and C = nightly-2026-10-05-aaaaaaa installed, `default-roc = A`, a person, `TALON_NOW=2026-10-15T12:00:00Z`.
The registry list of the compilers has a newer release, 91fa0c2 (log_index 12: the second page is `after=12`); the registry knows that acme/v passes with 2664a27 (a `bot` run on the host target), which is not installed.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/x` | U2 with a registry pass: C passes for the app hash. One build with C, recorded. The line P1 | U2, U8, R-AP4 |
| 2 | `tool install acme/y` | R-AP4: hints with 2 passes of A. A is built and fails (recorded). U3 does not try A again: the try has C only (`trying 1 installed compiler release`), C passes the check and the build | U2, U3, U9, Q698 |
| 3 | `tool install acme/v` (answer `3`) | A and C fail the check (U3). U4: the candidate is the release that the registry knows to pass, 2664a27, and not the newest of the channel (91fa0c2). The prompt P2 says `The registry says that ... builds it.` `3`: exit 13 | U4, U7 |
"""),
 "np9-x": ("R-T30 R-X1 R-X2 R-T10", """Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725): `tln x` with an app that has NO `roc:` pin. The world of `x/x1-run` (the compilers 38a3029 = default and 9e9e9e9, no tty), run 1 only.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `x acme/foo -- a b` | nothing is known: U3 tries the 2 installed releases (the selected one first), the check passes, the build with 38a3029, the entry in `talon/x/`, the app runs (exit 3). No stop, no question. The line P1 | U1, U3, U8, R-X1 |
"""),
 "np10-project-tool": ("R-T30 R-PT6 R-PT7", """Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725): a project tool whose app has NO `roc:` pin. The world of `ptool/pt2-install` (the compilers 38a3029 = default and 9e9e9e9, no tty), the project p5 only.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `install --frozen --file p5/main.roc` | the `url` of the tool q is locked and has no binary: the bundle is fetched and built. U3 tries the 2 installed releases (the check, then the build with 38a3029). No stop. The line P1 | U1, U3, U8, R-PT6 |
"""),
 "np11-update-known": ("R-T30 R-T24 R-T25 R-NI17 R-T13", """Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725): `tool update` with a new release whose app has NO `roc:` pin. The world of `tu3-evidence`: A = 38a3029 is installed and has a recorded pass for the closure of foo 1.2.0.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool update foo env:TALON_INTERACTIVE=0` | U2 (the plan keeps step 2): the pass of A is known, so no download is counted, no stop with no person. The build with A. The line P1 in place of `built with A (pin: ...)`. The update of an app with no known release (U3 and U4 in `tool update`) is the open point N4 and has no case | U2, U8, R-T25, R-NI17 |
"""),
 "np12-git": ("R-T30 R-T23 R-T18 R-T19", """Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725): `tool install --git` with an app that has NO `roc:` pin. The world of `tg1-git` (A = 38a3029 is the only compiler, no tty), run 1 only.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install --git acme/gapp@main` | nothing is known: U3 tries A: the check runs in the dir of the source (`<temp>/src`, the dir of the build) and passes, then the build with A. The line P1 | U1, U3, U8, R-T23 |

FINDING: today the check of the try runs in `Package(<bundle>)` (`ToolTry.check!`). For a git source the bundle is the commit, and that dir does not exist: the check gives `not started: NotFound`. The code must use the dir of the source (`ToolBuild.Bundle.dir`).
"""),
 "np0-guard-pin": ("R-T30 R-T12 R-T13 R-T14 R-NI8 R-T20", WORLD.replace("have NO", "have").replace("the apps have NO `roc: pin`", "the apps HAVE a pin") + """
GUARD: each app HAS the pin nightly-2026-10-11-1a2b3c4 (not installed). This case was baked with the code of today and must stay as it is after slice 315: an app with a pin has exactly the calls of today. Answers `2` and `1`.

| Run | Words | Result | Rules |
| --- | --- | --- | --- |
| 1 | `tool install acme/ev` | the evidence of B: `built with B (pin: P)` | R-T13 |
| 2 | `tool install acme/two` (answer `2`) | the question R-NI8 with the option 2, then the try (B fails, C passes) | R-T14, R-T30 |
| 3 | `tool install acme/dl` (answer `1`) | the question, option 1: the pin is downloaded and built | R-NI8, R-DL1 |
"""),
}
for n, (ids, text) in RULES.items():
    w(f"{OUT}/{n}/rules", f"{ids} " + text)

RULES.update({
 "np6b-u7-pinned-registry": ("R-T30 R-NM10", "Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725, answer N2): `--roc pinned` with a registry (the world of `t30a-registry-pass`, the apps have NO pin). The stop is at once: after the unpack of the bundle and of the platform, before U2. No compat request (no `GET /v1/artifacts/<hash>/compat`), no list request, no fact, no build.\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool install acme/x --roc pinned` | exit 2 (P4). The requests are the release list of the registry for acme/x and the GitHub repository of acme/x, as before the stop of R-T29 today | U7, N2 |\n"),
 "np13-u5-registry-failed": ("R-T30 R-NI8 R-AP4 R-SO23", "Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725, answers N3 and N7): the world of `np8-registry` with `TALON_NOW=2026-10-16T12:00:00Z`. The registry knows a pass of acme/v for 2664a27 (not installed), but `compat.tsv` has a local fail of the check of the bundle with 2664a27 (U5). The newest release of the channel is 91fa0c2 (in the registry list, not failed).\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool install acme/v` (answer `3`) | A and C fail the check (U3). The registry candidate failed here, so it is not offered: the candidate is 91fa0c2, `... is the newest release.` (the channel, not `The registry says ...`). `3`: exit 13 | U4, U5 |\n"),
 "np14-u5-none-left": ("R-T30 R-T20 R-EC11", WORLD + "\nThe newest release of the channel, 1df370f, is installed too (5 installed releases). The app acme/dl fails its check with each of them.\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool install acme/dl env:TALON_INTERACTIVE=0` | U3 tries the 5 releases, the selected one first. All fail. U5: the candidate (1df370f) failed here, no candidate is left: exit 11 (kind `app_error`), the text P8 with the first error of each release. No question, no download, also with a person | U5, N3 |\n"),
 "np15-u6-one-fails": ("R-T30 R-FE4 R-SO23 R-SO15 R-DL1", "Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725, answer N3): the world of `tc2-nothing` and `np7-u6-nothing-installed`, but the app fails its check with each compiler. `TALON_AUTO_INSTALL=yes` is the consent for the unpack (and for a download of U4, which is not offered here).\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool install acme/x env:TALON_AUTO_INSTALL=yes` | the unpack installs the newest release of the channel (B). U3 tries B: the check fails. U5: B is the newest release and it failed: no candidate is left, so no second download. Exit 11, P8 with the one release | U6, U5, N3 |\n"),
 "np19-x-no-consent": ("R-T30 R-X1 R-T16 R-DL5 R-NM5", "Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725, answer N5): `tln x` with an app that has NO pin. The world of `x/x1-run` (compilers 38a3029 and 9e9e9e9, no tty, `TALON_NOW=2026-10-15T12:00:00Z`): acme/foo 1.1.0 fails its check with both. The newest release of the channel is 2664a27.\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `x acme/foo -- a b` | no person, no consent: exit 13, P3. The flags that the text names work for `x`: `--yes` and `TALON_AUTO_INSTALL=yes` (R-DL5: `--allow-downloads` answers only the unpack download of `x`, so the text does not name it) | U4, N5 |\n"),
 "np20-project-no-consent": ("R-T30 R-PT6 R-T16 R-DL5 R-NM5", "Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725, answer N5): a project tool with an app that has NO pin. The world of `ptool/pt2-install`, project p5 (compilers 38a3029 and 9e9e9e9, no tty): acme/qq fails its check with both. The newest release of the channel is 2664a27.\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `install --frozen --file p5/main.roc` | no person, no consent: exit 13. The end of the message is rewritten for the command, as `ToolsPlan.compiler_stop` does today: `pass --allow-downloads or set TALON_AUTO_INSTALL=yes.` (`--allow-downloads` answers the unpack and the pin download of a project tool, R-DL5, Q719) | U4, N5, R-PT6 |\n"),
 "np21-offline-works": ("R-T30 R-FL3 R-IX6", WORLD + "\nThe release list of acme/two and the bundles are in the cache (`given/`, the list was cached at 2026-10-18T23:50:00Z: `fx/mtimes`).\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool install acme/two --offline` | answer N6: nothing is downloaded, so U3 is permitted. The cached list gives 1.0.0 (the line `index: cached at ...`), the bundles are in the cache. The check of A fails, B passes the check and the build. No request at all | U3, N6 |\n"),
 "np22-offline-stop": ("R-T30 R-FL3 R-NI8", WORLD + "\nThe release list of acme/dl and the bundles are in the cache. acme/dl fails its check with each installed compiler. There is no cached list of the compilers.\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool install acme/dl --offline` (answer `3`, not read) | answer N6: the try fails, the download cannot be offered: the same stop as the pinned flow, exit 15 `no cached list of compilers and --offline is set`. No prompt | U4, N6 |\n"),
 "np23-n1-order": ("R-T30 R-T17 R-T18 R-T19", WORLD.replace("4 installed compilers (A = nightly-2026-10-14-38a3029, B = nightly-2026-10-12-2664a27, C = nightly-2026-10-05-aaaaaaa, D = nightly-2026-10-01-bbbbbbb), `default-roc = A`", "3 installed compilers (the release 0.1.0, A = nightly-2026-10-14-38a3029, B = nightly-2026-10-12-2664a27), `default-roc = B`") + "\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool install acme/two` | answer N1: the order of the try is the selected compiler B first, then the release 0.1.0, then the nightly A (releases before nightlies, not newest first by date). The 3 checks run in one round (A fails). The build with B fails, the build with 0.1.0 passes: `building ... with B`, `building ... with 0.1.0`, `built with 0.1.0 (...)` | U3, N1 |\n"),
})
for n, (ids, text) in RULES.items():
    w(f"{OUT}/{n}/rules", f"{ids} " + text)
