#!/usr/bin/env python3
"""Slice 269d2 (test agent): the fixtures of the L2 cases registry/rd30 and up, in the shape of the live Worker (as research/slice-269d1/gen.py, whose helpers are copied here).
Usage (repo root): python3 research/slice-269d2/gen.py [case ...]
It writes entry, fx/*, given/*, mk-log.json for each case and runs tests/tools/mk-log.mjs. The expect/ files are not written here (TW21: baked or written by hand and read)."""
import json, os, subprocess, sys

ROOT = os.environ.get("TALON_ROOT") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CASES = os.path.join(ROOT, "tests/commands/cases/registry")
FAKE = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"
OTHER = "0000000000000000000000000000000000000000000000000000000000000000"
PUB_010 = 1796005548000  # 2026-11-30T02:25:48Z
PUB_011 = 1796457600000  # 2026-12-05T08:00:00Z
NIGHTLY = "nightly-2026-10-12-2664a27"
PUB_N = 1791817200000
JOBS = """# R-DA3 the download, R-HF5 the extract, R-HF2 the chmod. No compat rule: the compat dir of a release is RQ25 (open), so roc check touches no compat dir.
curl --fail	0	-	-	file:{out}
.zip -C	0	-	-	file:{dir}/roc.exe;file:{dir}/LICENSE;file:{dir}/legal_details
tar -xf	0	-	-	file:{dir}/roc;file:{dir}/LICENSE;file:{dir}/legal_details
chmod 0755	0	-	-	-
nightly-2026-10-12-2664a27.0123456789abcdef.tmp/roc check	1	-	1 error and 0 warnings	dir:{w}/home/.cache/roc/compat-2664a27
"""
SHARE = '{"format":1,"id":"0123456789abcdeffedcba9876543210","sent":0,"counted":0,"first":0,"first_sent_at":null,"last_sent_at":null,"token":null,"token_expires_at":null,"account":null}'


def rel(tag, log, target="linux_x86_64", sha=FAKE, size=95016159, pub=PUB_010, asset=None):
    ext = "zip" if target.startswith("windows") else "tar.gz"
    return dict(tag=tag, target=target, asset_name=asset or f"roc-{target}-{tag}.{ext}", sha256=sha, size=size, published_at=pub, log_index=log)


def nightly(log=10, tag=NIGHTLY, sha=FAKE, pub=PUB_N):
    short = tag.split("-")[-1]
    ymd = "-".join(tag.split("-")[1:4])
    return dict(tag=tag, target="linux_x86_64", asset_name=f"roc_nightly-linux_x86_64-{ymd}-{short}.tar.gz", sha256=sha, size=73600000, published_at=pub, log_index=log)


def leaf(row, group=None, hash_=None, version=None, time=None):
    g = group or ("roc-lang/roc" if row["tag"][0].isdigit() else "roc-lang/nightlies") + ":" + row["target"]
    return f'{g} {version or row["tag"]} sha256:{hash_ or row["sha256"]} {time or row["published_at"]}'


def page(rows, yanked=None, more=False):
    members = [f'"toolchains":{json.dumps(rows, separators=(",", ":"))}', f'"more":{"true" if more else "false"}']
    if yanked is not None:
        members.append(f'"yanked":{json.dumps(yanked, separators=(",", ":"))}')
    return "{" + ",".join(members) + "}"


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def mk(name, rules, commands, pages, leaves=None, size=None, now="2026-12-02T12:00:00Z", answers="", jobs=JOBS, platform=None, extra_env="", kept_rows=None, kept_log=None, kept_yanked=None, config_extra="", log=True, project=None, interactive=True, files=None, registry=True, gh=None, entry="commands", root=None, routes=None, post=None):
    d = os.path.join(root or CASES, name)
    write(os.path.join(d, "entry"), entry)
    write(os.path.join(d, "rules"), rules.strip() + "\n")
    write(os.path.join(d, "fx/runs" if entry == "norank" else "fx/commands"), "\n".join(commands) + "\n")
    write(os.path.join(d, "fx/answers"), answers)
    write(os.path.join(d, "fx/jobs"), jobs)
    if interactive:
        write(os.path.join(d, "fx/programs"), "curl\nwget\ntar\n")
        write(os.path.join(d, "fx/tty"), "stdin=true\nstderr=true\n")
    if platform:
        write(os.path.join(d, "fx/platform"), platform)
    if entry == "commands":
      write(os.path.join(d, "given/home/.config/talon/config.toml"), ('registry = "http://127.0.0.1:9"\n' if registry else "") + 'share = true\n' + config_extra)
      write(os.path.join(d, "given/home/.local/share/talon/share.json"), SHARE)
    for rel_path, text in (files or {}).items():
        write(os.path.join(d, "given", rel_path), text)
    for route, (text, meta) in (gh or {}).items():
        write(os.path.join(d, "fx/http", route), text)
        if meta:
            write(os.path.join(d, "fx/http", route + ".meta"), meta)
    for after, body in pages.items():
        write(os.path.join(d, f"fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter={after}"), body)
        write(os.path.join(d, f"fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter={after}.meta"), "status 200\nheader content-type: application/json\nheader cache-control: max-age=300\n")
    if kept_rows is not None:
        text = '{"format":1,"rows":' + json.dumps(kept_rows, separators=(",", ":")) + (',"yanked":' + json.dumps(kept_yanked, separators=(",", ":")) if kept_yanked is not None else "") + "}\n"
        write(os.path.join(d, "given/home/.cache/roc/talon/index/registry/http_127.0.0.1_9/toolchains.json"), text)
    env = f"HOME={{w}}/home\nTALON_NOW={now}\n" + ("TALON_INTERACTIVE=1\n" if interactive else "")
    if log:
        spec = dict(host="127.0.0.1:9", leaves={str(k): v for k, v in (leaves or {}).items()}, serve=[dict(file="checkpoint", size=size)])
        if kept_log:
            spec["kept"] = kept_log
        write(os.path.join(d, "mk-log.json"), json.dumps(spec, indent=1) + "\n")
        out = subprocess.run(["node", os.path.join(ROOT, "tests/tools/mk-log.mjs"), d], check=True, capture_output=True, text=True).stdout.strip()
        env += out + "\n"
    write(os.path.join(d, "fx/env"), env + extra_env)
    if post:
        post(d)
    os.makedirs(os.path.join(d, "expect"), exist_ok=True)




TLN = "tln binary v1\n"
NOW = "2026-12-10T12:00:00Z"
PUB_012 = 1796817600000  # 2026-12-09T12:00:00Z: 24 hours before NOW, so 0.1.2 is younger than min-release-age (2 days)
PUB_N2 = 1796544000000  # 2026-12-06T08:00:00Z
N2TAG = "nightly-2026-12-06-bbbbbbb"
SETUP_ENV = "SHELL=/bin/sh\nPATH={w}/home/.local/bin:/usr/bin\nCI=true\n"
TALON_JSON = '{"format":1,"id":"%s","url":"http://127.0.0.1:1/dl/%s","sha256":"00","sha256_source":"registry","typed":"%s","compat":null,"installed_at":"2026-12-01T12:00:00Z","published_at":"2026-12-01T12:00:00Z"}'
CASES2 = os.path.join(ROOT, "tests/commands/cases")


def installed(home, tag):
    return {f"{home}/.cache/roc/toolchains/{tag}/roc": "fake roc", f"{home}/.cache/roc/toolchains/{tag}/.talon.json": TALON_JSON % (tag, tag, tag)}


def gh_rel(tag, iso, size=95000001, repo="roc-lang/roc", name=None):
    name = name or (f"roc-linux_x86_64-{tag}.tar.gz" if repo == "roc-lang/roc" else "roc_nightly-linux_x86_64-" + "-".join(tag.split("-")[1:]) + ".tar.gz")
    return ('{"tag_name":"%s","draft":false,"prerelease":false,"published_at":"%s","assets":[{"name":"%s","size":%d,"digest":"sha256:%s","browser_download_url":"https://github.com/%s/releases/download/%s/%s"}]}'
            % (tag, iso, name, size, FAKE, repo, tag, name))


def gh_list(items):
    return "[\n" + ",\n".join(items) + "\n]\n"


def main(only):
    cases = {}
    N1, R0, R1 = nightly(10), rel("0.1.0", 20), rel("0.1.1", 30, pub=PUB_011, size=95100000)
    R2 = rel("0.1.2", 40, pub=PUB_012, size=95200000)
    N2 = nightly(50, tag=N2TAG, pub=PUB_N2)
    LEAVES = {10: leaf(N1), 20: leaf(R0), 30: leaf(R1), 40: leaf(R2), 50: leaf(N2)}
    JOBS2 = JOBS + f"{N2TAG}.0123456789abcdef.tmp/roc check\t1\t-\t1 error and 0 warnings\tdir:{{w}}/home2/.cache/roc/compat-bbbbbbb\n"

    # rd30: Q269d1-4, RQ3 (a): `@latest` with the registry list stays in the line of the default.
    f30 = {}
    f30.update(installed("home", "0.1.0"))
    f30.update(installed("home2", NIGHTLY))
    f30["home2/.config/talon/config.toml"] = 'registry = "http://127.0.0.1:9"\nshare = true\ndefault-roc = "%s"\n' % NIGHTLY
    f30["home2/.local/share/talon/share.json"] = SHARE
    cases["rd30-latest-line-registry"] = lambda: mk(
        "rd30-latest-line-registry",
        """R-CV1 R-SO15 R-NS3 R-LV1 R-LV2 R-AP80 RQ1 RQ3 Q647 Q650 Q269d1-4 (slice 269d2, B6, B7). The registry lists the nightly N1 (log index 10), 0.1.0 (20), 0.1.1 (30) and the nightly nightly-2026-12-06-bbbbbbb (50, the newest row by date). TALON_NOW 2026-12-10: each row is older than min-release-age (2 days). No GitHub route: a request to api.github.com would be a 404.
Run 1 (home): `default-roc = "0.1.0"`, 0.1.0 installed. `tln roc install @latest`: the line of the default (RQ3 (a)) is the release line, so the pick is 0.1.1, not the newer nightly. The pick is log checked (leaf 30 of the group roc-lang/roc:linux_x86_64) and is downloaded from roc-lang/roc. The default stays 0.1.0 (R-SO15: an install for a command never moves a set default).
Run 2 (home2): `default-roc` is the nightly N1, installed. The same command: the line of the default is the nightly line, so the pick is the newest nightly (leaf 50), also when a release is listed.
Red today: the registry path of `@latest` has no line pick (`arranged` is for the `direct` list only): run 1 picks the nightly. Run 2 is green today.""",
        ["roc install @latest", "roc install @latest env:HOME={w}/home2"],
        {0: page([N1, R0, R1, N2], yanked=[])},
        leaves=LEAVES,
        size=50,
        now=NOW,
        config_extra='default-roc = "0.1.0"\n',
        files=f30,
        jobs=JOBS2,
    )

    # rd31: setup, the registry lists a release: it is the first default.
    r_files = {"home/.local/share/talon/bin/tln": TLN, "project/.keep": ""}
    cases["rd31-setup-default-release"] = lambda: mk(
        "rd31-setup-default-release",
        """R-ST16 R-SO15 R-SO24 R-NS3 R-C7 R-CV1 RQ1 RQ6 Q647 Q649 Q651 Q672 (slice 269d2, B6, B7). The registry lists N1 (10), 0.1.0 (20), 0.1.1 (30), 0.1.2 (40: published 24 hours before TALON_NOW, so younger than min-release-age 2 days) and the nightly nightly-2026-12-06-bbbbbbb (50: the newest by date). No `default-roc`, nothing installed.
`tln setup`: the first default is the newest ALLOWED RELEASE, 0.1.1 (not the nightly, not 0.1.2 that is too young). The list is the registry list of the run (one GET), not the GitHub list. Setup downloads nothing, so no log call (R-LV1 is at the download). `default-roc = "0.1.1"` is written under the lock. The line `default compiler: 0.1.1 (downloaded when a command needs it)`.
Red today: setup reads the GitHub nightlies list (`RocInstall.latest!` calls `Nightlies.list!`), so it makes a request to api.github.com that this case does not answer.""",
        ["setup"],
        {0: page([N1, R0, R1, R2, N2], yanked=[])},
        now=NOW,
        interactive=False,
        log=False,
        extra_env=SETUP_ENV,
        files=r_files,
    )

    # rd32: no release fits.
    Ry = rel("0.1.0", 30, pub=PUB_012, size=95200000)
    cases["rd32-setup-no-release-fits"] = lambda: mk(
        "rd32-setup-no-release-fits",
        """R-ST16 R-C7 R-NS3 RQ6 Q649 Q651 (F) Q672 (slice 269d2, B7; TW24: the note text is a proposal). The registry lists N1 (10), the nightly nightly-2026-12-06-bbbbbbb (20) and the release 0.1.0 (30), published 24 hours before TALON_NOW: younger than min-release-age (2 days). No release is allowed.
`tln setup`: RQ6 (c): the first default is the newest allowed nightly, with a note on stderr (`note: no compiler release is old enough or allowed. Talon takes the newest allowed nightly: <id>.`). Exit 0, `default-roc` is written.
Red today: setup reads the GitHub list, not the registry.""",
        ["setup"],
        {0: page([N1, nightly(20, tag=N2TAG, pub=PUB_N2), Ry], yanked=[])},
        now=NOW,
        interactive=False,
        log=False,
        extra_env=SETUP_ENV,
        files=r_files,
    )

    # rd33: the registry that the config names does not answer.
    cases["rd33-setup-registry-down"] = lambda: mk(
        "rd33-setup-registry-down",
        """R-ST16 R-CV1 R-RG9 R-OUT4 Q647 Q651 (D) RQ26 Q672 (slice 269d2, B6, B9). `config.toml` sets the registry http://127.0.0.1:9 (a registry that a person set: R-RG9 (1) gives no fall back to GitHub). The list answers 500. A GitHub list has releases and a nightly, but `setup` never reads it: no request to api.github.com (a choice of Talon never comes from GitHub when the registry is set, Q647).
`tln setup` does not fail (R-ST16, st8 run 2: an unreadable list is a note): exit 0, the note `no default compiler was set, because the list of compilers cannot be read (<the text of the failure of the registry, exit 15>)`, no `default-roc`.
Red today: setup ignores the registry and reads api.github.com.""",
        ["setup"],
        {},
        now=NOW,
        interactive=False,
        log=False,
        extra_env=SETUP_ENV,
        files=r_files,
        gh={"127.0.0.1%3A9/v1/toolchains%3Fafter=0": ('{"type":"https://roc-talon.org/problems/internal","title":"internal error","status":500}', "status 500\nheader content-type: application/problem+json\n"),
            "api.github.com/repos/roc-lang/roc/releases%3Fper_page=100": (gh_list([gh_rel("0.1.1", "2026-12-05T08:00:00Z")]), None),
            "api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100": (gh_list([gh_rel("nightly-2026-12-06-bbbbbbb", "2026-12-06T08:00:00Z", 73000001, "roc-lang/nightlies")]), None)},
    )

    # rd34: direct, both GitHub lists.
    gh_n = gh_list([gh_rel("nightly-2026-12-06-bbbbbbb", "2026-12-06T08:00:00Z", 73000001, "roc-lang/nightlies"), gh_rel("nightly-2026-11-20-aaaaaaa", "2026-11-20T08:00:00Z", 73000002, "roc-lang/nightlies")])
    gh_r = gh_list([gh_rel("0.1.1", "2026-12-05T08:00:00Z", 95100000), gh_rel("0.1.0", "2026-11-30T02:25:48Z")])
    d34_files = {"home/.local/share/talon/bin/tln": TLN, "home2/.local/share/talon/bin/tln": TLN, "project/.keep": ""}
    cases["rd34-setup-direct-release"] = lambda: mk(
        "rd34-setup-direct-release",
        """R-ST16 R-DI2 R-SO15 R-NS3 RQ1 RQ6 RQ14 Q649 Q650 D7 Q672 (slice 269d2, B7; the D4 ruling of 269b: with no default and no compiler the line is the release line, so the list of roc-lang/roc is read too). TALON_REGISTRY=direct. No registry, so no log check (R-LV1 is for a registry run).
Run 1: both GitHub lists are read (nightlies first, then roc-lang/roc). `tln setup`: the first default is the newest allowed release, 0.1.1 (the nightly of 2026-12-06 is newer by date). `default compiler: 0.1.1`.
Run 2 (home2): the list of roc-lang/roc answers 500 (the second answer of the route). D7 (a): the note of `Nightlies.releases_note`, the run goes on with the nightlies: the default is the newest allowed nightly, and there is NO `no compiler release is old enough` note (no release was listed).
Red today: setup reads only the nightlies list, so run 1 sets the nightly.""",
        ["setup", "setup env:HOME={w}/home2 env:PATH={w}/home2/.local/bin:/usr/bin"],
        {},
        now=NOW,
        interactive=False,
        log=False,
        registry=False,
        extra_env=SETUP_ENV + "TALON_REGISTRY=direct\n",
        files=d34_files,
        gh={"api.github.com/repos/roc-lang/roc/releases%3Fper_page=100": (gh_r, None),
            "api.github.com/repos/roc-lang/roc/releases%3Fper_page=100.2": ('{"message":"Server Error"}', "status 500\n"),
            "api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100": (gh_n, None)},
    )



    # rd36: Q269d2-3 (a): setup with the built-in default registry that does not answer: no fall back, exit 15.
    cases["rd36-setup-default-down"] = lambda: mk(
        "rd36-setup-default-down",
        """R-ST16 R-RG9 R-OUT4 R-SO14 Q647 Q651 (D) Q669 Q672 Q269d2-3 (a) (the user, 2026-12-03; slice 269d2, B9). No registry in config.toml and no TALON_REGISTRY: the built-in default https://registry.roc-talon.org gives no answer (no DNS). A GitHub list has a release, but `setup` never reads it: the first default is a choice of Talon, so there is no fall back of R-RG9 (a choice of Talon never comes from an unlogged list, Q647).
`tln setup`: exit 15, the text of the built-in default that names TALON_REGISTRY=direct (TW24 proposal: the existing text names `--registry direct`, and `setup` has no such flag). No `default-roc`. The expected files are written BY HAND from rd33 (the calls are those of rd33 up to the failed GET; the entries are made before the default step; nothing is printed on stdout after the failure: assumption, the code agent may dispute).""",
        ["setup"],
        {},
        now=NOW,
        interactive=False,
        log=False,
        registry=False,
        extra_env=SETUP_ENV,
        files=r_files,
        gh={"registry.roc-talon.org/v1/toolchains%3Fafter=0": ("", "error failed could not resolve host: registry.roc-talon.org\n"),
            "api.github.com/repos/roc-lang/roc/releases%3Fper_page=100": (gh_list([gh_rel("0.1.1", "2026-12-05T08:00:00Z")]), None),
            "api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100": (gh_list([gh_rel("nightly-2026-12-06-bbbbbbb", "2026-12-06T08:00:00Z", 73000001, "roc-lang/nightlies")]), None)},
    )

    nl35 = [N1, R0, R1, R2, N2]

    # rd35: rank 4 (R-SO13) with a semver range: the newest RELEASE of the registry list in the range, log checked.
    def post35(d):
        src = os.path.join(ROOT, "tests/commands/cases/registry/cv1-proxy-range")
        for f in ["fx/gitdirs", "fx/path-roc", "fx/answers", "fx/tty", "fx/programs"]:
            write(os.path.join(d, f), open(os.path.join(src, f)).read())
        write(os.path.join(d, "given/project/p2/main.roc"), open(os.path.join(src, "given/project/p2/main.roc")).read())
        write(os.path.join(d, "given/project/p2/talon.toml"), '[toolchain]\nroc = "^0.1"\n')

    cases["rd35-range-caret-release"] = lambda: mk(
        "rd35-range-caret-release",
        """R-SO13 R-NS3 R-NS7 R-C7 R-CV1 R-LV1 R-LV2 R-AP80 R-IX4 R-DL3 Q647 Q649 Q672 (slice 269d2, B6, B7; the world of registry/cv1-proxy-range with a range of releases). The proxy (`@roc check p2/main.roc`): p2 has no pin, `[toolchain] roc = "^0.1"` and no compiler is installed, so rank 4 reads the registry list and picks the newest release in the range. The registry lists N1 (10), 0.1.0 (20), 0.1.1 (30), 0.1.2 (40: 24 hours old, younger than min-release-age 2 days) and a nightly (50, newer by date; a nightly is never in a semver range, R-NS7). TALON_NOW 2026-12-10.
The pick is 0.1.1 (the newest release in ^0.1 that is old enough). The offer of that compiler is log checked (leaf 30 of roc-lang/roc:linux_x86_64) from the SAME read of the list (one GET, R-IX4), before the prompt (a person answers Enter) and the download from roc-lang/roc. No GitHub call.
Old tests with a range and only nightlies: unchanged (range_pick is the same).""",
        ["@roc check p2/main.roc"],
        {0: page(nl35, yanked=[])},
        leaves=LEAVES,
        size=50,
        now=NOW,
        jobs=JOBS2,
        post=post35,
    )

    # nr3: R-SO14 (and `tln init`, which uses it with the scope Outside) with the registry list: releases first, then nightlies; the compiler is log checked.
    nl = [N1, R0, R1, R2, N2]
    JOBS_NR = "# Slice 072c (R-SO14): the download of a compiler (.tar.gz: the file is {out}), its extract, its chmod. The compat check of a new compiler (roc check) has no rule: it exits with 99, and its code is not read (R-GC10).\n.tar.gz\t0\t-\t-\tfile:{out}\n.zip -C\t0\t-\t-\tfile:{dir}/roc.exe;file:{dir}/LICENSE;file:{dir}/legal_details\ntar -xf\t0\t-\t-\tfile:{dir}/roc;file:{dir}/LICENSE;file:{dir}/legal_details\nchmod 0755\t0\t-\t-\t-\n"
    reg = "env:TALON_AUTO_INSTALL=yes env:TALON_REGISTRY=http://127.0.0.1:9 list:env"
    runs = [
        "# Run 1 (h1): R-SO14 (2), no project, the registry lists 0.1.0, 0.1.1, 0.1.2 (too young) and 2 nightlies (the newest by date is N2): the newest allowed RELEASE, 0.1.1. Log checked (leaf 30), downloaded from roc-lang/roc.",
        f"norank home:h1 none:outside {reg}",
        "# Run 2 (h2): 0.1.1 is yanked: an automatic choice skips it, so the pick is the release 0.1.0 (leaf 20), not a nightly.",
        f"norank home:h2 none:outside {reg}",
        "# Run 3 (h3): both allowed releases are yanked and 0.1.2 is too young: no release fits. RQ6 (c): the newest allowed nightly (N2), with the note.",
        f"norank home:h3 none:outside {reg}",
        "# Run 4 (h4): the only release (0.1.2) is too young: the same, the nightly N2 with the note.",
        f"norank home:h4 none:outside {reg}",
        "# Run 5 (h5): the nightly switch is off (R-NS2): a release is still allowed: 0.1.1.",
        f"norank home:h5 none:outside {reg} env:TALON_NIGHTLY=false",
        "# Run 6 (h6): the switch is off and the list has no release: exit 10 (R-NS2), no download, no note of a fall back to a nightly.",
        f"norank home:h6 none:outside {reg} env:TALON_NIGHTLY=false",
        "# Run 7 (h7): the registry answers 500. Q651 (D), RQ21 (a): exit 15 with the text of the registry, and no request to GitHub (a choice of Talon never goes to GitHub, Q647). No fall back of R-RG9 (a compiler download).",
        f"norank home:h7 none:outside {reg}",
        "# Run 8 (h8): a project whose hash has no fact: every compiler suits (R-SO14 (1) (a)), so the pick is the same as the pick of run 1: 0.1.1.",
        f"norank home:h8 none:project:CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA {reg}",
        "# Run 9 (h9): TALON_REGISTRY=direct. RQ14 (a): both GitHub lists are read (nightlies, then roc-lang/roc); the newest allowed release is 0.1.1, taken with the GitHub digest and no log check.",
        "norank home:h9 none:outside env:TALON_AUTO_INSTALL=yes env:TALON_REGISTRY=direct list:env",
        "# Run 10 (h10): no TALON_REGISTRY and no config: the built-in default registry gives no answer (no DNS). Q651 (D), Q669, R-RG9 for a compiler download: exit 15 with the text of the built-in default, NO fall back to GitHub (the fall back would choose an unlogged release by itself, Q647). The fall back stays for a command that downloads no compiler (outdated).",
        "norank home:h10 none:outside env:TALON_AUTO_INSTALL=yes list:env",
    ]
    pg = {0: page(nl, yanked=[]),
          "0.2": page(nl, yanked=["0.1.1"]),
          "0.3": page(nl, yanked=["0.1.0", "0.1.1"]),
          "0.4": page([N1, R2, N2], yanked=[]),
          "0.5": page(nl, yanked=[]),
          "0.6": page([N1, N2], yanked=[]),
          "0.8": page(nl, yanked=[])}
    cases["nr3-release-first"] = lambda: mk(
        "nr3-release-first",
        """R-SO14 R-SO15 R-SO23 R-SO24 R-NS2 R-NS3 R-C7 R-CV1 R-LV1 R-LV2 R-RG9 R-DL5 RQ1 RQ6 RQ14 RQ21 Q647 Q649 Q651 Q672 (slice 269d2, B6, B7, B9; `tln init` takes the compiler of this function with the scope Outside, `init/it4-nocompiler`). `NoRank.ensure!` with nothing installed and a source of the list (the word `list:env`, as a command: `IndexQuery.list_source` from TALON_REGISTRY). TALON_NOW 2026-12-10: min-release-age is 2 days.
The registry world (as registry/rd30): N1 (log index 10), 0.1.0 (20), 0.1.1 (30), 0.1.2 (40, 24 hours old: too young), nightly-2026-12-06-bbbbbbb (50, the newest row by date). The answers of the route are the n-th answer of run n (TESTING.md 3.1).
Red today: run 1 downloads the newest nightly (the last id of `auto`) and no run checks the log (`NoRank.offer!` has no log check); run 9 reads no release list; runs 2 to 4 do not skip a yanked release.""",
        runs,
        pg,
        leaves=LEAVES,
        size=50,
        now=NOW,
        interactive=False,
        entry="norank",
        root=CASES2 + "/norank",
        jobs=JOBS_NR,
        gh={"127.0.0.1%3A9/v1/toolchains%3Fafter=0.7": ('{"type":"https://roc-talon.org/problems/internal","title":"internal error","status":500}', "status 500\nheader content-type: application/problem+json\n"),
            "registry.roc-talon.org/v1/toolchains%3Fafter=0": ("", "error failed could not resolve host: registry.roc-talon.org\n"),
            "api.github.com/repos/roc-lang/roc/releases%3Fper_page=100": (gh_r, None),
            "api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100": (gh_n, None)},
        files={f"h{i}/.keep": "" for i in range(1, 11)},
        post=lambda d: write(os.path.join(d, "fx/programs"), "curl\nwget\ntar\n"),
    )

    for name, fn in cases.items():
        if only and not any(name.startswith(o) for o in only):
            continue
        fn()
        print("wrote", name)


main(sys.argv[1:])
