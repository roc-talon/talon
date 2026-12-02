#!/usr/bin/env python3
"""Slice 277b2: writes the given/ and fx/ files of the L2 cases sf20 to sf26 (the test agent's tool, run by hand).
Usage: gen.py <cases root> stand|final
`stand`: the twin is a made-up PLAIN nightly (S) and the setting is a comment in config.toml, so the code of today can bake the expected files (UPDATE=1).
`final`: the twin id is the real form `<P>-safe`, the pins are the plain id P, and the setting is in config.toml. fix.py turns the baked files of `stand` into the expected files of `final` (README.txt)."""
import json, os, shutil, sys

root, mode = sys.argv[1], sys.argv[2]
REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CASES = os.path.join(REPO, "tests", "commands", "cases")
P = "nightly-2026-10-14-38a3029"         # a plain nightly with a twin
S_STAND = "nightly-2026-10-14-38a302a"   # the stand-in of the twin of P (sorts after P, as P-safe does)
TWIN = P + "-safe"
STAND = mode == "stand"
S = S_STAND if STAND else TWIN           # the compiler that must run
PIN = S_STAND if STAND else P            # the pin of the project (final: the plain id, F4)
SHA = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"


def w(case, path, text):
    p = os.path.join(root, case, path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(text)


def copy_from(src, case, skip):
    """copy the fixtures of an existing case (packages, http routes, projects), without the files in `skip`."""
    for dirpath, _, files in os.walk(src):
        rel = os.path.relpath(dirpath, src)
        for f in files:
            r = os.path.normpath(os.path.join(rel, f))
            if r.startswith("expect") or any(r == s or r.startswith(s + "/") for s in skip):
                continue
            dst = os.path.join(root, case, r)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(os.path.join(dirpath, f), dst)


def toolchain(case, tid):
    d = "given/home/.cache/roc/toolchains/%s" % tid
    w(case, d + "/roc", "fake\n")
    w(case, d + "/.talon.json", json.dumps({"format": 1, "id": tid}, separators=(",", ":")) + "\n")


def setting(on=True):
    # stand: the key is a comment (the code of today would warn about an unknown key); final: the key
    return "safe-roc = true\n" if (on and not STAND) else "# safe-roc = true\n"


def pin_app(case, path, pin):
    src = os.path.join(CASES, "probe/pb2-verify/given/project/apps/a/main.roc")
    text = open(src).read().replace('roc: "%s",' % P, ('roc: "%s",' % pin) if pin else "")
    if not pin:
        text = text.replace("\t\n", "")
    w(case, path, text)


def facts(ids):
    # the facts of a finished verify of apps/a (the check on any, the build on x64musl), as in the tree.diff of probe/pb2-verify
    rows = ["format\t1"]
    for i in ids:
        rows.append("fact\t4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq\t%s\tany\tpass\t\t" % i)
        rows.append("fact\t9LFkxQ6m3iAu5J8inRcoFjJRHZVevMogAyiPEhPZERUK\t%s\tany\tpass\t\t" % i)
        rows.append("fact\t9LFkxQ6m3iAu5J8inRcoFjJRHZVevMogAyiPEhPZERUK\t%s\tx64musl\tpass\t\te3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" % i)
    return "\n".join(rows) + "\n"


def verify_base(case, commands, rules, env_extra=""):
    """the workspace of probe/pb2-verify: 2 members a and b, the header pin is PIN, the packages and the routes are the same."""
    copy_from(os.path.join(CASES, "probe/pb2-verify"), case, ["rules", "entry", "fx/commands", "fx/env", "given/home/.cache/roc/toolchains", "given/project/apps"])
    w(case, "entry", "commands\n")
    w(case, "rules", rules)
    w(case, "fx/commands", commands)
    w(case, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nCI=true\nTALON_REGISTRY=direct\n" + env_extra)
    pin_app(case, "given/project/apps/a/main.roc", PIN)
    pin_app(case, "given/project/apps/b/main.roc", PIN)


# ---- sf20: verify holds and probes the twin (Q277-6 (a)): probes on the twin, facts under the twin id, the pin stays the plain id ----
c = "verify/sf20-verify-twin"
verify_base(c, "verify --file apps/a/main.roc\nverify\n",
            "A14 Q277-6 (a) U4 R-SO19 R-SO21 R-PX2 R-LY4 (slice 277b2): the setting `safe-roc = true` is in config.toml, the pins of the 2 members are the PLAIN id X, X and X-safe are installed. `verify` holds the twin: every probe runs `toolchains/X-safe/roc`, `.last-use` of X-safe is written (never of X), and the facts are keyed X-safe (the tree diff has no fact of X). Run 2 (all members): the build of a is skipped, because the twin has the recorded pass of run 1. verify writes no project file, so no `-safe` text is in a header. Made by research/slice-277b2 (stand-in bake, fix.py).\n")
w(c, "given/home/.config/talon/config.toml", setting())
toolchain(c, P)
toolchain(c, S)

# ---- sf21: guard, the plain build never reads the facts of its twin (U4, the reverse) ----
c = "verify/sf21-twin-facts-not-plain"
verify_base(c, "verify --file apps/a/main.roc\n",
            "U4 R-SO19 (slice 277b2, guard, green today and after): no setting. compat.tsv has the passes of the TWIN X-safe for the tuple. The plain X does not read them: the check and the build run on X (`passed`, not `skipped (recorded pass)`), and the new facts are keyed X. Baked from the code of today.\n")
for tid in (P, TWIN):
    toolchain(c, tid)
w(c, "given/home/.cache/roc/talon/compat.tsv", facts([TWIN]))
# the project pin is the plain id in this case, in both modes
pin_app(c, "given/project/apps/a/main.roc", P)
pin_app(c, "given/project/apps/b/main.roc", P)

# ---- sf22: the twin never reads the facts of its plain build (U4, Q277-6 (a): evidence is twin facts only) ----
c = "verify/sf22-plain-facts-not-twin"
verify_base(c, "verify --file apps/a/main.roc\n",
            "U4 Q277-6 (a) R-SO19 (slice 277b2): the setting is on. compat.tsv has the passes of the PLAIN X for the whole tuple (check and build). The held compiler is X-safe: evidence is twin facts only, so the check and the build run on X-safe (`passed`, not `skipped (recorded pass)`), and the new facts are keyed X-safe. Made by research/slice-277b2 (stand-in bake, fix.py).\n")
w(c, "given/home/.config/talon/config.toml", setting())
toolchain(c, P)
toolchain(c, S)
w(c, "given/home/.cache/roc/talon/compat.tsv", facts([P]))

# ---- sf23: the closure request of a held twin has 2 windows, the twin first (Q667, Q663 part 5) ----
c = "registry/sf23-verify-closure-twin"
copy_from(os.path.join(CASES, "registry/al2-verify-query"), c, ["rules", "entry", "fx/commands", "fx/env", "given/home/.config", "given/project/u1/main.roc"])
w(c, "entry", "commands\n")
w(c, "rules", "Q667 Q663 R-AP16 R-AP83 R-SO19 R-AL2 R-DT3 (slice 277b2): `tln verify` with a registry (the project of registry/al2-verify-query) with the setting on. The pin is the PLAIN id X, X and X-safe are installed. verify holds the twin, so the one POST /v1/closure has `compilers` with 2 windows: the twin X-safe first, then the plain X (the order is a proposal, 9b). The probes run on X-safe and no fact of X is written. Made by research/slice-277b2 (stand-in bake, fix.py: the body is by hand).\n")
w(c, "fx/commands", "verify --file u1/main.roc\n")
w(c, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nCI=true\n")
w(c, "given/home/.config/talon/config.toml", 'registry = "http://127.0.0.1:9"\n' + setting())
src = open(os.path.join(CASES, "registry/al2-verify-query/given/project/u1/main.roc")).read().replace('roc: "%s"' % P, 'roc: "%s"' % PIN)
w(c, "given/project/u1/main.roc", src)
toolchain(c, P)
toolchain(c, S)

# ---- sf24: probe holds the twin ----
c = "probe/sf24-probe-twin"
verify_base(c, "probe json --file apps/a/main.roc\nprobe --file apps/a/main.roc\n",
            "A14 Q277-6 (a) U4 R-SO19 R-PB1 R-PB2 R-PB7 (slice 277b2): `tln probe` with the setting on, the pin is the plain X, X and X-safe are installed. Run 1 (alias json): the unit check runs on X-safe, and its fact is keyed X-safe. Run 2 (the project file, ladder steps 2 and 3, no fact): the probes run on X-safe. `.last-use` of X-safe is written, never of X. Made by research/slice-277b2 (stand-in bake, fix.py).\n")
w(c, "given/home/.config/talon/config.toml", setting())
toolchain(c, P)
toolchain(c, S)

# ---- sf25: a candidate with no twin for the host stops (Q277-3 (a)) in a command that holds the compiler ----
c = "verify/sf25-no-twin"
copy_from(os.path.join(CASES, "probe/pb2-verify"), c, ["rules", "entry", "fx/commands", "fx/env", "given/home/.cache/roc/toolchains", "given/project"])
w(c, "entry", "commands\n")
w(c, "rules", "Q277-3 (a) Q277b-3 (b) Q277-6 (a) R-NS2 R-SO19 (slice 277b2): the setting is on, p1 pins the plain X (installed), the list of roc-lang/nightlies has X and no X-safe. verify holds the twin, which is a required download that no one can make: the list is read, the tag X-safe is asked (404), exit 10 with the no-twin text, nothing runs and nothing is written. Run 2 (p2, the same pin): TALON_SAFE_ROC=0 over config.toml: X runs. Made by research/slice-277b2 (stand-in bake, fix.py: the calls of run 1 after the list and its text are by hand).\n")
w(c, "fx/commands", "env:TALON_AUTO_INSTALL=yes verify --file p1/main.roc\nenv:TALON_SAFE_ROC=0 env:TALON_AUTO_INSTALL=yes verify --file p2/main.roc\n")
w(c, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nCI=true\nTALON_REGISTRY=direct\n")
pin_app(c, "given/project/p1/main.roc", PIN)  # stand: S, not installed and not in the list
pin_app(c, "given/project/p2/main.roc", P)
w(c, "given/home/.config/talon/config.toml", setting())
toolchain(c, P)
w(c, "fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100",
  "[\n" + json.dumps({"tag_name": P, "draft": False, "prerelease": False, "published_at": "2026-10-14T13:00:00Z", "assets": [{
      "name": "roc_nightly-linux_x86_64-2026-10-14-38a3029.tar.gz", "size": 73000000, "digest": "sha256:" + SHA,
      "browser_download_url": "https://github.com/roc-lang/nightlies/releases/download/%s/roc_nightly-linux_x86_64-2026-10-14-38a3029.tar.gz" % P}]},
      separators=(",", ":")) + "\n]\n")

# ---- (part 2, Q277b2-1, R-SO19 commands) ----
CONSENT_STAND = ""  # the refusal text is made by hand in fix.py


def pin_all(case, names):
    for n in names:
        pin_app(case, "given/project/%s/main.roc" % n, PIN)


# ---- sf26: a command holds a mapped twin that is not installed, the download is refused (Q277b2-1 (a)): exit 13, the consent text of the command with the twin id ----
c = "verify/sf26-twin-refused"
copy_from(os.path.join(CASES, "probe/pb2-verify"), c, ["rules", "entry", "fx/commands", "fx/env", "given/home/.cache/roc/toolchains", "given/project"])
w(c, "entry", "commands\n")
w(c, "rules", "Q277b2-1 (a) Q277-6 (a) R-DL2 R-DL10 R-NI5 R-EC13 R-SO19 (slice 277b2): the setting is on, the pin is the plain X (installed), the twin X-safe is not installed. verify, probe and update hold the twin, which is a required download. TALON_AUTO_INSTALL=no refuses it: exit 13, the command text of the consent error names X-safe and `, mapped by safe-roc`, no list, no probe, no write. Made by research/slice-277b2 (stand-in bake, fix.py: the texts are by hand).\n")
w(c, "fx/commands", "env:TALON_AUTO_INSTALL=no verify --file p1/main.roc\nenv:TALON_AUTO_INSTALL=no probe json --file p1/main.roc\nenv:TALON_AUTO_INSTALL=no update json --file p1/main.roc\n")
w(c, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nCI=true\nTALON_REGISTRY=direct\n")
pin_all(c, ["p1"])
w(c, "given/home/.config/talon/config.toml", setting())
if not STAND:
    toolchain(c, P)

# ---- sf27: update, upgrade, install, outdated under the setting: probes on the twin, the header keeps the plain pin ----
c = "update/sf27-update-twin"
copy_from(os.path.join(CASES, "probe/pb2-verify"), c, ["rules", "entry", "fx/commands", "fx/env", "given/home/.cache/roc/toolchains", "given/project"])
w(c, "entry", "commands\n")
w(c, "rules", "A14 Q277-6 (a) U4 R-SO19 R-SO21 R-H6 R-RU1 (slice 277b2): the setting is on, the header pin is the plain X, X and X-safe are installed. Run 1 `update json`: the probes run on X-safe, the facts are keyed X-safe, the header gets json 2.1.0 and keeps `roc: X` (no -safe text is written, F4). Run 2 (p2) `upgrade`: the same for the upgrade of the entries. Run 3 (p1) `outdated`: no probe; the facts that it reads are the twin facts of run 1 only (the plain X has none). Made by research/slice-277b2 (stand-in bake, fix.py).\n")
w(c, "fx/commands", "update json --file p1/main.roc\nupgrade --file p2/main.roc\noutdated --file p1/main.roc\n")
w(c, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nCI=true\nTALON_REGISTRY=direct\n")
pin_all(c, ["p1", "p2"])
w(c, "given/home/.config/talon/config.toml", setting())
toolchain(c, P)
toolchain(c, S)

# ---- sf28: add under the setting ----
c = "add/sf28-add-twin"
copy_from(os.path.join(CASES, "install/in1-flow"), c, ["rules", "entry", "fx/commands", "fx/hooks", "given/project"])
w(c, "entry", "commands\n")
w(c, "rules", "A14 Q277-6 (a) R-SO19 R-H1 R-H6 (slice 277b2): `tln add` (the project of install/in1-flow, run 1) with the setting on. The header pin is the plain X, X and X-safe are installed. The probes of the ladder run on X-safe, and the header that is written keeps `roc: X`. Made by research/slice-277b2 (stand-in bake, fix.py).\n")
w(c, "fx/commands", "add acme/util --file app/main.roc\n")
w(c, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nTALON_REGISTRY=direct\nCI=true\n")
for rel_ in ["app/main.roc", "app/Helpers.roc", "app2/main.roc", "lib/main.roc", "app/inner/main.roc", "app/inner/Deep.roc"]:
    t = open(os.path.join(CASES, "install/in1-flow/given/project", rel_)).read().replace('roc: "%s"' % P, 'roc: "%s"' % PIN)
    w(c, "given/project/" + rel_, t)
w(c, "given/home/.config/talon/config.toml", setting())
toolchain(c, P)
toolchain(c, S)
