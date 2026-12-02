#!/usr/bin/env python3
"""Slice 277a: writes the given/ and fx/ files of the L2 cases sf1 to sf6 (the test agent's tool, run by hand).
Usage: gen_cases.py <cases root> stand|final
`stand`: the twin is a made-up PLAIN nightly (S), so the code of today can bake the expected files (UPDATE=1).
`final`: the twin id is the real form `<X>-safe`. The bake pipeline turns the baked files of `stand` into `final` with one sed (research/slice-277a/README.txt)."""
import json, os, sys

root, mode = sys.argv[1], sys.argv[2]
X = "nightly-2026-10-14-38a3029"      # the plain nightly of the cases
Y = "nightly-2026-10-09-258ab27"      # an older plain nightly
S_STAND = "nightly-2026-10-14-38a302a"  # the stand-in of the twin of X
TWIN = X + "-safe"
S = S_STAND if mode == "stand" else TWIN
SHA = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"  # sha256 of the text "fake" (the fake download)
OTHER = "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"


def w(case, path, text):
    p = os.path.join(root, case, path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(text)


def rel(tag, published, size):
    ds = tag.replace("nightly-", "", 1)
    # a twin tag has `-safe` at the end of the tag and of the asset names (F2)
    base = "roc_nightly-%s-" + ds
    if tag.endswith("-safe"):
        ds = tag[len("nightly-"):-len("-safe")]
        names = ["roc_nightly-linux_x86_64-%s-safe.tar.gz" % ds, "roc_nightly-windows_x86_64-%s-safe.zip" % ds]
    else:
        names = ["roc_nightly-linux_x86_64-%s.tar.gz" % ds, "roc_nightly-windows_x86_64-%s.zip" % ds]
    assets = [{"name": n, "size": size + i, "digest": "sha256:" + SHA,
               "browser_download_url": "https://github.com/roc-lang/nightlies/releases/download/%s/%s" % (tag, n)} for i, n in enumerate(names)]
    return {"tag_name": tag, "draft": False, "prerelease": False, "published_at": published, "assets": assets}


def listing(rows):
    return "[\n" + ",\n".join(json.dumps(r, separators=(",", ":")) for r in rows) + "\n]\n"


LIST_PATH = "fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100"
ENV = "HOME={w}/home\nTALON_NOW=2026-10-22T12:00:00Z\nTALON_INTERACTIVE=1\nTALON_REGISTRY=direct\n"
JOBS = ("# R-DA3 the download, R-HF5 the extract, R-HF2 the chmod. No compat rule: the compat id is not known (A3: a twin is installed as a plain nightly).\n"
        "curl --fail\t0\t-\t-\tfile:{out}\n.zip -C\t0\t-\t-\tfile:{dir}/roc.exe;file:{dir}/LICENSE;file:{dir}/legal_details\n"
        "tar -xf\t0\t-\t-\tfile:{dir}/roc;file:{dir}/LICENSE;file:{dir}/legal_details\nchmod 0755\t0\t-\t-\t-\n")


def common(case, commands):
    w(case, "entry", "commands\n")
    w(case, "fx/tty", "stdin=true\nstderr=true\n")
    w(case, "fx/env", ENV)
    w(case, "fx/jobs", JOBS)
    w(case, "fx/programs", "curl\nwget\ntar\n")
    w(case, "fx/commands", commands)


def toolchain(case, home, tid, published, typed=None):
    d = "given/%s/.cache/roc/toolchains/%s" % (home, tid)
    w(case, d + "/roc", "")
    meta = {"format": 1, "id": tid, "url": "http://127.0.0.1:1/dl/" + tid, "sha256": "00", "sha256_source": "github-digest",
            "typed": typed or tid, "compat": None, "installed_at": "2026-12-01T12:00:00Z", "published_at": published}
    w(case, d + "/.talon.json", json.dumps(meta, separators=(",", ":")) + "\n")


def config(case, home, text):
    w(case, "given/%s/.config/talon/config.toml" % home, text)


# The list of GitHub: the twin is 10 s after its plain nightly (F1).
RX = rel(X, "2026-10-14T13:00:00Z", 73000000)
RS = rel(S, "2026-10-14T13:00:10Z", 73100000)
RY = rel(Y, "2026-10-09T13:00:00Z", 72900000)
LIST_XS = listing([RS, RX, RY])

# sf1: named install, a second install, remove of a twin. HOME has X installed and as the default.
c = "roc/sf1-named-twin"
common(c, "roc install %s --yes\nroc install %s\nroc remove %s\n" % (S, S, S))
w(c, LIST_PATH, LIST_XS)
config(c, "home", 'default-roc = "%s"\n' % X)
toolchain(c, "home", X, "2026-10-14T13:00:00Z")

# sf3: named install with no default set: the twin does not become the default (Q277-9 (a)).
c = "roc/sf3-twin-no-default"
common(c, "roc install %s --yes\n" % S)
w(c, LIST_PATH, LIST_XS)

# sf4: the list has twin tags: an automatic choice and a prefix never give a twin (U6, Q277-10). Guard: green before the code, green after.
c = "roc/sf4-auto-never-twin"
common(c, "roc install @latest --yes\nenv:HOME={w}/home2 roc install nightly-2026-10-14 --yes\n")
w(c, LIST_PATH, LIST_XS)
w(c, "given/home2/.gitkeep", "")

# sf5: first-seen rows are keyed by the tag (R-CV6, A7).
c = "roc/sf5-first-seen-twin"
common(c, "roc install %s --yes\nenv:HOME={w}/home2 roc install %s --yes\n" % (S, S))
w(c, LIST_PATH, LIST_XS)
config(c, "home", 'default-roc = "%s"\n' % X)
config(c, "home2", 'default-roc = "%s"\n' % X)
w(c, "given/home/.cache/roc/talon/compat.tsv", "format\t1\npinned\t%s\tlinux_x86_64\t%s\tgithub-digest\n" % (S, OTHER))
w(c, "given/home2/.cache/roc/talon/compat.tsv", "format\t1\npinned\t%s\tlinux_x86_64\t%s\tgithub-digest\n" % (X, OTHER))

# sf2: default and use with a twin, the prefix with a twin installed.
c = "roc/sf2-twin-default-use"
common(c, "roc default %s\nroc default nightly-2026-10-14\nroc use %s --file p1/main.roc\n" % (S, S))
config(c, "home", 'default-roc = "%s"\n' % Y)
toolchain(c, "home", Y, "2026-10-09T13:00:00Z")
toolchain(c, "home", X, "2026-10-14T13:00:00Z")
toolchain(c, "home", S, "2026-10-14T13:00:10Z")
w(c, "given/project/p1/main.roc", 'app [main!] {\n\tpf: platform "https://github.com/acme/pf/releases/download/0.1.0/895yiekWBru1NBsyGpzBzHzqjLdBGbe5MkhtZ4325wWw.tar.zst",\n\troc: "%s",\n}\n\nmain! = |_args| Ok({})\n' % Y)

# sf6: a release twin text (Q277-17 (a)).
c = "roc/sf6-release-twin-text"
common(c, "roc install 0.1.0-safe\nroc default 0.1.0-safe\nroc remove 0.1.0-safe\n")

# ---- proxy cases (the proxy has no list: TALON_REGISTRY=direct, no network) ----
PX_ENV = "HOME={w}/home\nTALON_NOW=2026-10-22T12:00:00Z\nTALON_REGISTRY=direct\n"
PF = 'platform "https://github.com/acme/pf/releases/download/0.1.0/895yiekWBru1NBsyGpzBzHzqjLdBGbe5MkhtZ4325wWw.tar.zst"'


def px_common(case, commands):
    w(case, "entry", "commands\n")
    w(case, "fx/env", PX_ENV)
    w(case, "fx/gitdirs", "")
    w(case, "fx/path-roc", "exe {w}/bin/tln 5000 1700000000\nfile {w}/bin/roc 1000 1700000100\n")
    w(case, "fx/jobs", "version\t0\tRoc compiler version nightly-2026-10-13-91fa0c2\t-\t-\n")
    w(case, "fx/commands", commands)


def app(path, pin):
    w(PXC, path, "app [main!] {\n\tpf: %s,\n%s}\n\nmain! = |_args| Ok({})\n" % (PF, ('\troc: "%s",\n' % pin) if pin else ""))


# sf7: a header pin and a `.roc-version` with a twin id: exit 19, nothing runs (F4, Q277-11 (a)). In `stand` mode the text is a plain id that is not a full id (the bake only needs an exit 19).
PXC = "proxy/sf7-bad-pin-twin"
BAD = "0.2.0+x" if mode == "stand" else TWIN
px_common(PXC, "@roc check p1/main.roc\n@roc check p2/main.roc\n@roc check p3/main.roc\n")
config(PXC, "home", 'default-roc = "%s"\n' % Y)
toolchain(PXC, "home", Y, "2026-10-09T15:01:06Z")
toolchain(PXC, "home", X, "2026-10-14T13:00:00Z")
toolchain(PXC, "home", TWIN, "2026-10-14T13:00:10Z")
app("given/project/p1/main.roc", BAD)
app("given/project/p2/main.roc", None)
w(PXC, "given/project/p2/.roc-version", BAD + "\n")
# guard: a header pin of the plain id runs (the plain id is the pin that Talon writes)
app("given/project/p3/main.roc", X)

# sf8: the named twin runs: `roc +X-safe` (rank 1) and ROC_TOOLCHAIN=X-safe (rank 2) outrank a bad header pin and run the twin. In `stand` mode the twin is the plain stand-in S.
PXC = "proxy/sf8-named-twin-runs"
px_common(PXC, "@roc +%s check p1/main.roc\n@roc check p1/main.roc env:ROC_TOOLCHAIN=%s\n@roc check p2/main.roc\n" % (S, S))
config(PXC, "home", 'default-roc = "%s"\n' % Y)
toolchain(PXC, "home", Y, "2026-10-09T15:01:06Z")
toolchain(PXC, "home", X, "2026-10-14T13:00:00Z")
toolchain(PXC, "home", S, "2026-10-14T13:00:10Z")
app("given/project/p1/main.roc", "0.2.0+x")
# the pin of p2 is the plain id X: the twin is not run for it (no setting in 277a)
app("given/project/p2/main.roc", X)
