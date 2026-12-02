#!/usr/bin/env python3
"""Slice 277b: writes the given/ and fx/ files of the L2 cases sf11 to sf16 (the test agent's tool, run by hand).
Usage: gen_cases.py <cases root> stand|final
`stand`: the twin is a made-up PLAIN nightly (S) and the setting is not in config.toml, so the code of today can bake the expected files (UPDATE=1).
`final`: the twin id is the real form `<X>-safe` and the setting is in config.toml. fix.py turns the baked files of `stand` into the final expected files (README.txt)."""
import json, os, sys

root, mode = sys.argv[1], sys.argv[2]
X = "nightly-2026-10-14-38a3029"        # a plain nightly with a twin
Y = "nightly-2026-10-09-258ab27"        # an older plain nightly
N = "nightly-2026-10-12-2664a27"        # a plain nightly that the list does not have (stand: stands for "X, whose twin is not listed")
S_STAND = "nightly-2026-10-14-38a302a"  # the stand-in of the twin of X
TWIN = X + "-safe"
S = S_STAND if mode == "stand" else TWIN
SHA = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"  # sha256 of the text "fake" (the fake download)
STAND = mode == "stand"


def w(case, path, text):
    p = os.path.join(root, case, path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(text)


def rel(tag, published, size):
    if tag.endswith("-safe"):
        ds = tag[len("nightly-"):-len("-safe")]
        names = ["roc_nightly-linux_x86_64-%s-safe.tar.gz" % ds, "roc_nightly-windows_x86_64-%s-safe.zip" % ds]
    else:
        ds = tag.replace("nightly-", "", 1)
        names = ["roc_nightly-linux_x86_64-%s.tar.gz" % ds, "roc_nightly-windows_x86_64-%s.zip" % ds]
    assets = [{"name": n, "size": size + i, "digest": "sha256:" + SHA,
               "browser_download_url": "https://github.com/roc-lang/nightlies/releases/download/%s/%s" % (tag, n)} for i, n in enumerate(names)]
    return {"tag_name": tag, "draft": False, "prerelease": False, "published_at": published, "assets": assets}


def listing(rows):
    return "[\n" + ",\n".join(json.dumps(r, separators=(",", ":")) for r in rows) + "\n]\n"


LIST_PATH = "fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100"
RX = rel(X, "2026-10-14T13:00:00Z", 73000000)
RS = rel(S, "2026-10-14T13:00:10Z", 73100000)
RY = rel(Y, "2026-10-09T13:00:00Z", 72900000)
LIST_XS = listing([RS, RX, RY])      # the twin is 10 s after its plain nightly (F1)
LIST_X = listing([RX, RY])           # X has no twin in the list

JOBS = ("# R-DA3 the download, R-HF5 the extract, R-HF2 the chmod. No compat rule: the compat id is not known (A3: a twin is installed as a plain nightly).\n"
        "curl --fail\t0\t-\t-\tfile:{out}\n.zip -C\t0\t-\t-\tfile:{dir}/roc.exe;file:{dir}/LICENSE;file:{dir}/legal_details\n"
        "tar -xf\t0\t-\t-\tfile:{dir}/roc;file:{dir}/LICENSE;file:{dir}/legal_details\nchmod 0755\t0\t-\t-\t-\n"
        "version\t0\tRoc compiler version %s\t-\t-\n")
PF = 'platform "https://github.com/acme/pf/releases/download/0.1.0/895yiekWBru1NBsyGpzBzHzqjLdBGbe5MkhtZ4325wWw.tar.zst"'


def common(case, commands, path_version="nightly-2026-10-13-91fa0c2", home_env="HOME={w}/home\n"):
    w(case, "entry", "commands\n")
    w(case, "fx/tty", "stdin=true\nstderr=true\n")
    w(case, "fx/env", home_env + "TALON_NOW=2026-10-22T12:00:00Z\nTALON_REGISTRY=direct\n")
    w(case, "fx/jobs", JOBS % path_version)
    w(case, "fx/programs", "curl\nwget\ntar\n")
    w(case, "fx/gitdirs", "")
    w(case, "fx/path-roc", "exe {w}/bin/tln 5000 1700000000\nfile {w}/bin/roc 1000 1700000100\n")
    w(case, "fx/commands", commands)


def toolchain(case, home, tid, published):
    d = "given/%s/.cache/roc/toolchains/%s" % (home, tid)
    w(case, d + "/roc", "")
    meta = {"format": 1, "id": tid, "url": "http://127.0.0.1:1/dl/" + tid, "sha256": "00", "sha256_source": "github-digest",
            "typed": tid, "compat": None, "installed_at": "2026-12-01T12:00:00Z", "published_at": published}
    w(case, d + "/.talon.json", json.dumps(meta, separators=(",", ":")) + "\n")


def config(case, home, text):
    w(case, "given/%s/.config/talon/config.toml" % home, text)


def app(case, path, pin):
    w(case, path, "app [main!] {\n\tpf: %s,\n%s}\n\nmain! = |_args| Ok({})\n" % (PF, ('\troc: "%s",\n' % pin) if pin else ""))


def setting(on=True):
    # stand: the key is a comment (the code of today would warn about an unknown key); final: the key
    return "safe-roc = true\n" if (on and not STAND) else "# safe-roc = true\n"


# ---- sf11: the setting maps the selected compiler (ranks 3 to 6); ranks 1 and 2 and TALON_SAFE_ROC=0 run the plain build ----
# Stand: the pin of p1 and the default are S (the code of today runs S). Final: both are X, and the setting maps them to X-safe.
c = "proxy/sf11-setting-maps"
common(c, ("# A12 A17 Q277-2 (b) R-SO3: rank 3, the pin is X, the setting is on: the twin runs, and its .last-use is written (never X's)\n@roc check p1/main.roc\n"
           "# R-SO6: rank 6, no pin, the default-roc is X: the twin runs\n@roc check p2/main.roc\n"
           "# Q277-2 (b) R-SO1: rank 1 names the plain build: X runs\n@roc +%s check p1/main.roc\n"
           "# Q277-2 (b) R-SO2: rank 2 names the plain build: X runs\n@roc check p1/main.roc env:ROC_TOOLCHAIN=%s\n"
           "# Q277-1 (a) R-LY4: TALON_SAFE_ROC=0 is over config.toml (p3 pins X): X runs\n@roc check p3/main.roc env:TALON_SAFE_ROC=0\n") % (X, X))
config(c, "home", 'default-roc = "%s"\n%s' % (S if STAND else X, setting()))
toolchain(c, "home", X, "2026-10-14T13:00:00Z")
toolchain(c, "home", S, "2026-10-14T13:00:10Z")
app(c, "given/project/p1/main.roc", S if STAND else X)
app(c, "given/project/p2/main.roc", None)
app(c, "given/project/p3/main.roc", X)

# ---- sf12: no twin (Q277-3 (a)): exit 10, nothing runs; TALON_SAFE_ROC=0 runs the plain build ----
# Stand: p1 pins N, a plain nightly that the list does not have and that is not installed (the code of today stops after the list). Final: p1 pins X, installed, and the list has no X-safe.
c = "proxy/sf12-no-twin"
common(c, ("# A12 Q277-3 (a) Q277-12 R-NS2: the setting is on, p1 pins X, the list has X and no X-safe. The twin is a required download that no one can make: the list is read, then exit 10 with the text of section 5. Nothing runs, X never runs.\n"
           "@roc check p1/main.roc env:CI=true env:TALON_AUTO_INSTALL=yes\n"
           "# Q277-1 (a): TALON_SAFE_ROC=0 for this run: p3 pins X and X runs\n@roc check p3/main.roc env:TALON_SAFE_ROC=0 env:CI=true env:TALON_AUTO_INSTALL=yes\n"))
config(c, "home", 'default-roc = "%s"\n%s' % (Y, setting()))
toolchain(c, "home", X, "2026-10-14T13:00:00Z")
toolchain(c, "home", Y, "2026-10-09T13:00:00Z")
app(c, "given/project/p1/main.roc", N if STAND else X)
app(c, "given/project/p3/main.roc", X)
w(c, LIST_PATH, LIST_X)

# ---- sf13: a mapped twin that is not installed is a required download (R-DL2): the setting is no consent (A16) ----
c = "proxy/sf13-twin-download"
common(c, ("# A16 R-DL8 R-DL10 R-NI5: the setting is on, p1 pins X (installed), the twin is not installed. No person (CI), TALON_AUTO_INSTALL not set (ask): exit 13, the text names the twin id, nothing is downloaded\n"
           "@roc check p1/main.roc env:CI=true\n"
           "# R-DL10: TALON_AUTO_INSTALL=no: the same refusal, no list, no prompt\n@roc check p1/main.roc env:TALON_AUTO_INSTALL=no\n"
           "# A16 R-DL9 R-NM6: TALON_AUTO_INSTALL=yes: the list is read and only the twin is downloaded (never X, which is installed too), then it runs. The default stays (config.toml has one).\n"
           "@roc check p1/main.roc env:CI=true env:TALON_AUTO_INSTALL=yes\n"))
config(c, "home", 'default-roc = "%s"\n%s' % (Y, setting()))
toolchain(c, "home", X, "2026-10-14T13:00:00Z")
toolchain(c, "home", Y, "2026-10-09T13:00:00Z")
app(c, "given/project/p1/main.roc", S if STAND else X)
w(c, LIST_PATH, LIST_XS)

# ---- sf14: the install for a run sets default-roc to the PLAIN id (Q277-9 (a)), then the next run needs no download ----
c = "proxy/sf14-twin-default"
common(c, ("# A12 A16 Q277-9 (a) R-SO15 R-SO24 case 4: nothing is installed, no default-roc. p1 pins X. The twin is downloaded (TALON_AUTO_INSTALL=yes) and runs. default-roc becomes the PLAIN id X (not installed), never the twin.\n"
           "@roc check p1/main.roc env:CI=true env:TALON_AUTO_INSTALL=yes\n"
           "# R-SO6 Q277-9 (a): p2 has no pin: the default is X (not installed), the setting maps it to X-safe, which is installed: no list, no download, it runs\n"
           "@roc check p2/main.roc env:CI=true env:TALON_AUTO_INSTALL=yes\n"))
config(c, "home", setting())
app(c, "given/project/p1/main.roc", S if STAND else X)
app(c, "given/project/p2/main.roc", None)
w(c, LIST_PATH, LIST_XS)

# ---- sf15: local build (Q277-4 (b)) and the roc on PATH (Q277-5 (a)) ----
c = "proxy/sf15-local-and-path"
common(c, ("# Q277-4 (b) R-NS6: the setting is on and the default is a copy build: it has no twin and runs as it is. The proxy prints no note.\n"
           "@roc check p2/main.roc\n"
           "# Q277-5 (a) R-SO7: HOME is home2 (no default-roc), only X-safe is installed (a twin never counts for R-SO24), the roc on PATH is X (rank 7): the PATH file never runs, X-safe runs from toolchains/\n"
           "@roc check p2/main.roc env:HOME={w}/home2\n"),
       path_version=X)
config(c, "home", 'default-roc = "copy-mine"\n' + "safe-roc = true\n")
w(c, "given/home/.cache/roc/toolchains/copy-mine/roc", "")
config(c, "home2", "safe-roc = true\n")
toolchain(c, "home2", TWIN, "2026-10-14T13:00:10Z")
app(c, "given/project/p2/main.roc", None)

# ---- sf16 (roc): `tln roc update` under the setting (Q277-13 (a)) ----
c = "roc/sf16-update-safe"
common(c, ("# A13 Q277-13 (a) R-RU1 R-RU2 R-DL4: the setting is on, no person (CI). The newest plain nightly is X and the list has its twin. update installs the TWIN only (never X) and moves the default (Y) to the PLAIN id X (never the twin). Nothing writes a -safe pin.\n"
           "env:CI=true roc update\n"))
config(c, "home", '# my settings\n%sdefault-roc = "%s"\nmin-release-age = "2d"\n' % (setting(), Y))
toolchain(c, "home", Y, "2026-10-09T13:00:00Z")
w(c, LIST_PATH, LIST_XS)

# ---- sf18: the mapped twin is not on the first page: Talon asks by tag (Q277b-3 (b)) and the tag has the twin: it is downloaded and runs ----
# Stand: the list has S on its first page (the code of today installs it with no tag request). Final: the list has no twin, and the tag route answers with the twin release.
c = "proxy/sf18-twin-by-tag"
common(c, ("# A16 Q277b-3 (b) R-DL9: the setting is on, p1 pins X (installed), the twin is not on the first page of the list. Talon asks GET releases/tags/<twin>: it has the twin, so the twin is downloaded (X never) and runs.\n"
           "@roc check p1/main.roc env:CI=true env:TALON_AUTO_INSTALL=yes\n"))
config(c, "home", 'default-roc = "%s"\n%s' % (Y, setting()))
toolchain(c, "home", X, "2026-10-14T13:00:00Z")
toolchain(c, "home", Y, "2026-10-09T13:00:00Z")
app(c, "given/project/p1/main.roc", S if STAND else X)
w(c, LIST_PATH, LIST_XS if STAND else LIST_X)
if not STAND:
    w(c, "fx/http/api.github.com/repos/roc-lang/nightlies/releases/tags/" + TWIN, json.dumps(RS, separators=(",", ":")) + "\n")

# ---- sf19: `tln roc install @latest` with the setting on installs the PLAIN id (Q277b-1 (a)) ----
# The list is the real one (twin first). Same bake in both modes; the setting key is a comment in `stand`.
c = "roc/sf19-install-latest-plain"
RT = rel(TWIN, "2026-10-14T13:00:10Z", 73100000)
common(c, "# A13 Q277b-1 (a) U6 R-SL7: the setting is on, the list has X and its twin (the twin is the newest tag). @latest installs the plain id X, never the twin. default-roc becomes X.\nroc install @latest --yes\n")
config(c, "home", setting())
w(c, LIST_PATH, listing([RT, RX, RY]))
