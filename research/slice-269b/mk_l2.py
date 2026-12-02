#!/usr/bin/env python3
"""Slice 269b test agent: writes the given/ and fx/ parts of the L2 cases of 269b (not the expect/ files: they are written by hand, then read).
Usage (repo root): python3 -I research/slice-269b/mk_l2.py <case dir under tests/commands/cases> ...
The GitHub answers are copies of tests/fixtures/releases/*.json (the real answers of 2026-12-02). Where a case needs a download that passes, the
digest of the one asset of the host is the sha256 of the text `fake` (the file that the fake curl job writes).
"""
import json, os, sys, copy

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
FIX = os.path.join(ROOT, "tests/fixtures/releases")
FAKE = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"
SHARE = '{"format":1,"id":"0123456789abcdeffedcba9876543210","sent":0,"counted":0,"first":0,"first_sent_at":null,"last_sent_at":null,"token":null,"token_expires_at":null,"account":null}'
ROWS = [  # the registry rows of registry/cv1-roc-default (3 nightlies)
    {"tag": "nightly-2026-10-12-2664a27", "target": "linux_x86_64", "asset_name": "roc_nightly-linux_x86_64-2026-10-12-2664a27.tar.gz", "sha256": FAKE, "size": 73600000, "published_at": 1791817200000, "log_index": 10},
    {"tag": "nightly-2026-10-13-91fa0c2", "target": "linux_x86_64", "asset_name": "roc_nightly-linux_x86_64-2026-10-13-91fa0c2.tar.gz", "sha256": FAKE, "size": 73500000, "published_at": 1791903600000, "log_index": 20},
    {"tag": "nightly-2026-10-17-601b54c", "target": "linux_x86_64", "asset_name": "roc_nightly-linux_x86_64-2026-10-17-601b54c.tar.gz", "sha256": FAKE, "size": 73100000, "published_at": 1792249200000, "log_index": 30},
]
JOBS = "# R-DA3 the download, R-HF5 the extract, R-HF2 the chmod. No compat rule: the compat dir of a release is RQ25 (open), so roc check touches no compat dir.\ncurl --fail\t0\t-\t-\tfile:{out}\n.zip -C\t0\t-\t-\tfile:{dir}/roc.exe;file:{dir}/LICENSE;file:{dir}/legal_details\ntar -xf\t0\t-\t-\tfile:{dir}/roc;file:{dir}/LICENSE;file:{dir}/legal_details\nchmod 0755\t0\t-\t-\t-\n"


def put(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def tag_answer(name, fake_targets=()):
    d = json.load(open(os.path.join(FIX, name)))
    for a in d["assets"]:
        for t in fake_targets:
            if a["name"].startswith(f"roc-{t}-") or a["name"].startswith(f"roc_nightly-{t}-"):
                a["digest"] = "sha256:" + FAKE
    return json.dumps(d, separators=(",", ":"))


def registry_world(c, rows=ROWS, now="2026-12-02T12:00:00Z", extra_env=""):
    put(f"{c}/entry", "commands\n")
    put(f"{c}/given/home/.config/talon/config.toml", 'registry = "http://127.0.0.1:9"\nshare = true\n')
    put(f"{c}/given/home/.local/share/talon/share.json", SHARE)
    put(f"{c}/fx/env", f"HOME={{w}}/home\nTALON_NOW={now}\nTALON_INTERACTIVE=1\n{extra_env}")
    put(f"{c}/fx/tty", "stdin=true\nstderr=true\n")
    put(f"{c}/fx/programs", "curl\nwget\ntar\n")
    put(f"{c}/fx/jobs", JOBS)
    put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0", json.dumps({"toolchains": rows, "more": False}, separators=(",", ":")))
    put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0.meta", "status 200\nheader content-type: application/json\nheader cache-control: max-age=300\n")


GH = "fx/http/api.github.com/repos"


def installed(home, id_, published):
    d = f"{home}/.cache/roc/toolchains/{id_}"
    put(f"{d}/roc", "fake")
    put(f"{d}/.talon.json", json.dumps({"format": 1, "id": id_, "url": f"http://127.0.0.1:1/dl/{id_}", "sha256": "00", "sha256_source": "github-digest", "typed": id_, "compat": None, "installed_at": "2026-10-20T12:00:00Z", "published_at": published}, separators=(",", ":")))


def case(name):
    c = os.path.join(CASES, name)
    if name == "roc/ri1-install-unlisted":
        registry_world(c)
        put(f"{c}/{GH}/roc-lang/roc/releases/tags/0.1.0", tag_answer("tag-0.1.0.json", ["linux_x86_64"]))
        put(f"{c}/fx/answers", "\n")
        put(f"{c}/fx/commands", "roc install 0.1.0\nroc install 0.1.0\nroc install 0.1.0 --json --yes env:HOME={w}/home2\n")
        put(f"{c}/given/home2/.config/talon/config.toml", 'registry = "http://127.0.0.1:9"\nshare = true\ndefault-roc = "nightly-2026-10-13-91fa0c2"\n')
        installed(f"{c}/given/home2", "nightly-2026-10-13-91fa0c2", "2026-10-13T15:00:00Z")
        put(f"{c}/given/home2/.local/share/talon/share.json", SHARE)
    elif name == "roc/ri2-install-unlisted-no-consent":
        registry_world(c)
        put(f"{c}/{GH}/roc-lang/roc/releases/tags/0.1.0", tag_answer("tag-0.1.0.json", ["linux_x86_64"]))
        put(f"{c}/fx/answers", "n\n")
        put(f"{c}/fx/commands", "roc install 0.1.0\n")
    elif name == "roc/ri3-digest-mismatch":
        registry_world(c)
        put(f"{c}/{GH}/roc-lang/roc/releases/tags/0.1.0", tag_answer("tag-0.1.0.json"))
        put(f"{c}/fx/commands", "roc install 0.1.0 --yes\n")
    elif name == "roc/ri4-first-seen-other":
        registry_world(c)
        put(f"{c}/{GH}/roc-lang/roc/releases/tags/0.1.0", tag_answer("tag-0.1.0.json", ["linux_x86_64"]))
        put(f"{c}/given/home/.cache/roc/talon/compat.tsv", "format\t1\npinned\t0.1.0\tlinux_x86_64\t" + "c" * 64 + "\tgithub-digest\n")
        put(f"{c}/given/home2/.config/talon/config.toml", 'registry = "http://127.0.0.1:9"\nshare = true\n')
        put(f"{c}/given/home2/.local/share/talon/share.json", SHARE)
        put(f"{c}/given/home2/.cache/roc/talon/compat.tsv", "format\t1\npinned\tnightly-2026-10-13-91fa0c2\tlinux_x86_64\t" + "c" * 64 + "\tgithub-digest\n")
        put(f"{c}/fx/commands", "roc install 0.1.0 --yes\nroc install nightly-2026-10-13-91fa0c2 --yes env:HOME={w}/home2\n")
    elif name == "registry/ri5-listed-hash-fails":
        rows = copy.deepcopy(ROWS)
        rows[1]["sha256"] = "2d711642b726b04401627ca9fbac32f5c8530fb1903cc4db02258717921a4881"
        registry_world(c, rows)
        # A GitHub answer for the tag exists, so a switch to GitHub (mutant M3) would read it and install.
        put(f"{c}/{GH}/roc-lang/nightlies/releases/tags/nightly-2026-10-13-91fa0c2", json.dumps({"tag_name": "nightly-2026-10-13-91fa0c2", "draft": False, "prerelease": False, "published_at": "2026-10-13T15:00:00Z", "assets": [{"name": "roc_nightly-linux_x86_64-2026-10-13-91fa0c2.tar.gz", "size": 73500000, "digest": "sha256:" + FAKE, "browser_download_url": "https://github.com/roc-lang/nightlies/releases/download/nightly-2026-10-13-91fa0c2/roc_nightly-linux_x86_64-2026-10-13-91fa0c2.tar.gz"}]}, separators=(",", ":")))
        put(f"{c}/fx/commands", "roc install nightly-2026-10-13-91fa0c2 --yes\n")
    elif name == "registry/ri6-list-fails":
        registry_world(c)
        os.remove(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0")
        os.remove(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0.meta")
        put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0", '{"type":"https://roc-talon.org/problems/internal","title":"internal error","status":500}')
        put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0.meta", "status 500\nheader content-type: application/problem+json\n")
        put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0.2", '{"toolchains":[{"tag":"0.1.0"}],"more":fals')
        put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0.2.meta", "status 200\nheader content-type: application/json\n")
        put(f"{c}/{GH}/roc-lang/roc/releases/tags/0.1.0", tag_answer("tag-0.1.0.json", ["linux_x86_64"]))
        # Run 4: the built-in default registry (no registry setting) gives no answer. Q651 (D): R-RG9 does not apply to a compiler download.
        put(f"{c}/given/home2/.config/talon/config.toml", "share = true\n")
        put(f"{c}/given/home2/.local/share/talon/share.json", SHARE)
        put(f"{c}/fx/http/registry.roc-talon.org/v1/toolchains%3Fafter=0", "")
        put(f"{c}/fx/http/registry.roc-talon.org/v1/toolchains%3Fafter=0.meta", "error failed no DNS\n")
        put(f"{c}/{GH}/roc-lang/nightlies/releases%3Fper_page=100", "[]")
        put(f"{c}/fx/commands", "roc install 0.1.0 --yes\nroc install 0.1.0 --yes --offline\nroc install 0.1.0 --yes\nroc install 0.1.0 --yes env:HOME={w}/home2\n")
    elif name == "registry/ri7-named-nightly-unlisted":
        registry_world(c)
        put(f"{c}/{GH}/roc-lang/nightlies/releases/tags/nightly-2026-11-30-67e986d", tag_answer("tag-nightly-2026-11-30-67e986d.json", ["linux_x86_64"]))
        put(f"{c}/fx/commands", "roc install nightly-2026-11-30-67e986d --yes\n")
    elif name in ("roc/ri16-windows-zip", "roc/ri17-no-asset-windows-arm64"):
        registry_world(c)
        os.remove(f"{c}/given/home/.config/talon/config.toml")
        os.remove(f"{c}/given/home/.local/share/talon/share.json")
        put(f"{c}/given/home/AppData/Roaming%5Ctalon/config.toml", 'registry = "http://127.0.0.1:9"\nshare = true\n')
        put(f"{c}/given/home/AppData/Local%5Ctalon/share.json", SHARE)
        put(f"{c}/{GH}/roc-lang/roc/releases/tags/0.1.0", tag_answer("tag-0.1.0.json", ["windows_x86_64"]))
        arch = "x64" if name.endswith("zip") else "arm64"
        put(f"{c}/fx/platform", f"os=windows arch={arch}\n")
        put(f"{c}/fx/commands", "roc install 0.1.0 --yes env:LOCALAPPDATA=C:/AppData/Local env:APPDATA=C:/AppData/Roaming\n")
    elif name == "roc/ri8-auto-never-github":
        registry_world(c)
        # The GitHub lists exist, so a run that reads them (mutant M6) shows the request in calls.log and installs 0.1.0.
        put(f"{c}/{GH}/roc-lang/roc/releases%3Fper_page=100", "[" + tag_answer("tag-0.1.0.json", ["linux_x86_64"]) + "]")
        put(f"{c}/{GH}/roc-lang/roc/releases/tags/0.1.0", tag_answer("tag-0.1.0.json", ["linux_x86_64"]))
        put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=30", '{"toolchains":[],"more":false}')
        put(f"{c}/fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=30.meta", "status 200\nheader content-type: application/json\n")
        put(f"{c}/fx/commands", "roc install @latest --yes\nroc update --yes\n")
    elif name == "roc/ri14-direct-release-list":
        put(f"{c}/entry", "commands\n")
        for h in ["home", "home2"]:
            put(f"{c}/given/{h}/.config/talon/config.toml", "share = true\n")
            put(f"{c}/given/{h}/.local/share/talon/share.json", SHARE)
        put(f"{c}/fx/env", "HOME={w}/home\nTALON_NOW=2026-10-22T12:00:00Z\nTALON_INTERACTIVE=1\nTALON_REGISTRY=direct\n")
        put(f"{c}/fx/tty", "stdin=true\nstderr=true\n")
        put(f"{c}/fx/programs", "curl\nwget\ntar\n")
        put(f"{c}/fx/jobs", JOBS)
        src = os.path.join(CASES, "roc/ri1-flow/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100")
        put(f"{c}/{GH}/roc-lang/nightlies/releases%3Fper_page=100", open(src).read())
        # D7 (a): the release list fails in run 1 (500) and has a bad page in run 2 (the 2nd GET of the URL).
        put(f"{c}/{GH}/roc-lang/roc/releases%3Fper_page=100", '{"message":"Server Error"}')
        put(f"{c}/{GH}/roc-lang/roc/releases%3Fper_page=100.meta", "status 500\n")
        put(f"{c}/{GH}/roc-lang/roc/releases%3Fper_page=100.2", '{"message":"Bad credentials"}')
        put(f"{c}/{GH}/roc-lang/roc/releases%3Fper_page=100.2.meta", "status 200\n")
        put(f"{c}/fx/commands", "roc install @latest --yes\nroc install @latest --yes env:HOME={w}/home2\n")
    else:
        raise SystemExit(f"unknown case {name}")


for n in sys.argv[1:]:
    case(n)
