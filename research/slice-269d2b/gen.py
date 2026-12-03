#!/usr/bin/env python3
"""Slice 269d2b (test agent): the fixtures of the L2 cases tool/rd38, tool/rd39 and probe/rd40 (B6 for the callers that 269d2 left: ToolCompilerFlow, ToolUpdateFlow, ProbeSearch).
Usage (repo root): python3 research/slice-269d2b/gen.py [case ...]
Each case is a copy of an existing direct case (tool/ti4-nothing, tool/tu1-update, probe/rc25-probe-range-nightly-line), changed to a registry world: the registry http://127.0.0.1:9 lists the nightlies (rows of the shape of GET /v1/toolchains), the log serves the leaves (tests/tools/mk-log.mjs), and no GitHub list of roc-lang/nightlies exists (a request to it would be a 404).
The expect/ files are NOT written here (TW21): they are baked with UPDATE=1 in a worktree where a prototype of the intended code is applied (research/slice-269d2b/README.txt), then read."""
import datetime, json, os, shutil, subprocess, sys

ROOT = os.environ.get("TALON_ROOT") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CASES = os.path.join(ROOT, "tests/commands/cases")
FAKE = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"
KEY = "127.0.0.1:9/log+56ce7b6e+AVe39KgFjJZCyKJq5RMF6DDELMicWhqw/y2J3GSpbE2P"


def ms(iso):
    return int(datetime.datetime.strptime(iso, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=datetime.timezone.utc).timestamp()) * 1000


def nightly(log, tag, iso, size=73600000):
    ymd = "-".join(tag.split("-")[1:4])
    short = tag.split("-")[-1]
    return dict(tag=tag, target="linux_x86_64", asset_name=f"roc_nightly-linux_x86_64-{ymd}-{short}.tar.gz", sha256=FAKE, size=size, published_at=ms(iso), log_index=log)


def leaf(row):
    return f'roc-lang/nightlies:{row["target"]} {row["tag"]} sha256:{row["sha256"]} {row["published_at"]}'


def page(rows):
    return '{"toolchains":' + json.dumps(rows, separators=(",", ":")) + ',"more":false,"yanked":[]}'


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def fresh(src, name):
    d = os.path.join(CASES, name)
    if os.path.isdir(d):
        shutil.rmtree(d)
    shutil.copytree(os.path.join(CASES, src), d, symlinks=True)
    shutil.rmtree(os.path.join(d, "expect"), ignore_errors=True)
    os.makedirs(os.path.join(d, "expect"))
    return d


def routes(d, rows, yanked=None):
    base = os.path.join(d, "fx/http/127.0.0.1%3A9/v1")
    meta = "status 200\nheader content-type: application/json\nheader cache-control: max-age=300\n"
    last = max(r["log_index"] for r in rows)
    body = page(rows)
    if yanked is not None:
        body = body.replace('"yanked":[]', '"yanked":' + json.dumps(yanked, separators=(",", ":")))
    write(os.path.join(base, "toolchains%3Fafter=0"), body)
    write(os.path.join(base, "toolchains%3Fafter=0.meta"), meta)
    write(os.path.join(base, f"toolchains%3Fafter={last}"), page([]))
    write(os.path.join(base, f"toolchains%3Fafter={last}.meta"), meta)


def log(d, leaves, size):
    spec = dict(host="127.0.0.1:9", leaves={str(k): v for k, v in leaves.items()}, serve=[dict(file="checkpoint", size=size)])
    write(os.path.join(d, "mk-log.json"), json.dumps(spec, indent=1) + "\n")
    out = subprocess.run(["node", os.path.join(ROOT, "tests/tools/mk-log.mjs"), d], check=True, capture_output=True, text=True).stdout.strip()
    return out


SHARE = '{"format":1,"id":"0123456789abcdeffedcba9876543210","sent":0,"counted":0,"first":0,"first_sent_at":null,"last_sent_at":null,"token":null,"token_expires_at":null,"account":null}'


def config(d, extra=""):
    # `share = true` and a share.json: the first-run prompt of R-NI16 is not asked (it would take the answer of the case).
    write(os.path.join(d, "given/home/.config/talon/config.toml"), 'registry = "http://127.0.0.1:9"\nshare = true\n' + extra)
    write(os.path.join(d, "given/home/.local/share/talon/share.json"), SHARE)


def drop(d, rel):
    p = os.path.join(d, rel)
    if os.path.isdir(p):
        shutil.rmtree(p)
    elif os.path.exists(p):
        os.remove(p)


P1 = "nightly-2026-10-11-1a2b3c4"
P2 = "nightly-2026-10-12-2664a27"
PKG_META = 'status 200\nheader Content-Type: application/json\nheader ETag: "r1"\nheader Cache-Control: max-age=60\nrequire-none authorization\nrequire-none cache-control\n'


def pkg_row(i, repo, hash_, version, pub):
    name = repo.split("/")[1]
    return ('{"log_index":%d,"hash":"%s","group":"github.com/%s/releases/download/{v}/","series":"1","version":"%s","url":"https://github.com/%s/releases/download/%s/%s.tar.zst","tag":"%s","roc_version":null,"repo":"%s","published_at":%d,"yanked":false,"yank_reason":null,"withdrawn":null,"provenance":["ingest"]}'
            % (i, hash_, repo, version, repo, version, hash_, version, repo, pub))


def pkg_leaf(repo, hash_, version):
    return f"github.com/{repo}/releases/download/{{v}}/ {version} {hash_} 1788264000000"


def rd38():
    d = fresh("tool/ti4-nothing", "tool/rd38-tool-compiler-logged")
    write(os.path.join(d, "rules"), """R-T14 R-T16 R-T30 R-NI8 R-DL1 R-DL3 R-CV1 R-LV1 R-LV2 R-SG3 R-IX4 R-NS3 R-RG4 Q647 Q672 (slice 269d2b, B6: ToolCompilerFlow.roc, the downloads of `fetch_optional!` and `offer!`). `tln tool install` with a registry (entry `commands`; the world of tool/ti4-nothing: no compiler release is installed, the `roc` on PATH is the selected compiler, a fake tty, TALON_NOW=2026-10-15T12:00:00Z) and the registry http://127.0.0.1:9 in config.toml. TALON_LOG_KEY is the test key of mk-log.json, so the log is checked.
The registry lists the apps acme/x and acme/y (R-AP1, the rows have a leaf each: the log check of the app, R-LV1) and the compilers: the pin of acme/x, nightly-2026-10-11-1a2b3c4 (log index 10), and the pin of acme/y, nightly-2026-10-12-2664a27 (log index 11). There is NO GitHub list of roc-lang/nightlies (a request to it is a 404 that fails the run) and no GitHub release list of the apps.
Run 1 (`tool install acme/x`, answer `1`): the pin is not installed and no installed release can be tried, so the prompt (R-NI8, options 1 and 3). The offer of the pin (`offer!`, step 5 of ToolCompilerFlow) reads the compiler list of the registry (one GET /v1/toolchains?after=0, R-CV1; Q647: a choice of Talon, and the pin of a tool is a choice of the app, never a GitHub list) and checks the leaf of log index 10 before the prompt, the lock and the download (R-LV1, R-LV2: the group roc-lang/nightlies:linux_x86_64). The download is from roc-lang/nightlies, the size (73.6 MB) is the size of the row (R-AP80). The app is built with the pin.
Run 2 (`tool install acme/y --roc pinned`): the flag is the consent, so no prompt (R-T16): step 4 (`fetch_optional!`) downloads the pin of acme/y. The list is read again (the page after the last log index: the kept rows, R-AP47), and the leaf of log index 11 is checked before the download.
Red today: ToolCompilerFlow passes no `list` and no `registry` to `offer!` and `fetch_optional!`, so the compiler list is the GitHub list of roc-lang/nightlies (a 404 in this case) and the pin is not log checked.
Direct guard: tool/ti3-compiler and tool/ti4-nothing (TALON_REGISTRY=direct) keep the GitHub list and no log call.""")
    drop(d, "fx/http/api.github.com")
    rows = [nightly(10, P1, "2026-10-11T15:00:00Z", 73600000), nightly(11, P2, "2026-10-12T15:00:00Z", 73700000)]
    hx, hy = "EfCkL57GXxK7AgV8RMbFNBWQ3NFMqSj7WkT2nkCkUJrU", "4yUwFgumMQiw7gVYVnMSCTXy4LBkVmyhCUrdQHexZGRu"
    # the apps
    for name, h, i in (("x", hx, 1), ("y", hy, 2)):
        repo = "acme/" + name
        write(os.path.join(d, f"fx/http/127.0.0.1%3A9/v1/packages/{repo}/releases"), '{"releases":[' + pkg_row(i, repo, h, "1.0.0", 1785585600000) + '],"checked":null,"repos":[]}')
        write(os.path.join(d, f"fx/http/127.0.0.1%3A9/v1/packages/{repo}/releases.meta"), PKG_META)
        write(os.path.join(d, f"fx/http/api.github.com/repos/{repo}/@"), '{"id":%d,"full_name":"%s","private":false,"fork":false}' % (i, repo))
        write(os.path.join(d, f"fx/http/api.github.com/repos/{repo}.meta"), "status 200\nheader Content-Type: application/json\n")
    src_x = open(os.path.join(d, "fx/src/x-1.0.0.src")).read()
    write(os.path.join(d, "fx/src/y-1.0.0.src"), src_x.replace(P1, P2))
    routes(d, rows)
    out = log(d, {1: pkg_leaf("acme/x", hx, "1.0.0"), 2: pkg_leaf("acme/y", hy, "1.0.0"), 10: leaf(rows[0]), 11: leaf(rows[1])}, 12)
    write(os.path.join(d, "fx/env"), "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nTALON_GITHUB_API=https://api.github.com\n" + out + "\n")
    config(d)
    write(os.path.join(d, "fx/commands"), "tool install acme/x\ntool install acme/y --roc pinned\n")
    write(os.path.join(d, "fx/answers"), "1\n")
    jobs = open(os.path.join(d, "fx/jobs")).read()
    jobs = jobs.replace("unbundle CZsY7", f"unbundle {hy}.tar.zst\t0\t-\t-\tdir:{{cwd}}/{hy};copy:{{cwd}}/{hy}/main.roc={{w}}/fx/src/y-1.0.0.src\nunbundle CZsY7")
    jobs += "nightly-2026-10-12-2664a27.0123456789abcdef.tmp/roc check\t1\t-\t1 error and 0 warnings\tdir:{w}/home/.cache/roc/compat-2664a27\n"
    write(os.path.join(d, "fx/jobs"), jobs)
    write(os.path.join(d, "fx/probes"), "# One row for each build, in order (the build probes of the case).\n0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}\n0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}\n")


def rd39():
    d = fresh("tool/tu1-update", "tool/rd39-tool-update-compiler-logged")
    write(os.path.join(d, "rules"), """R-T24 R-T25 R-DL1 R-DL3 R-CV1 R-LV1 R-LV2 R-SG3 R-IX4 R-NS3 R-SO15 Q647 Q672 (slice 269d2b, B6: ToolUpdateFlow.roc, `consent!` and `asked!`). `tln tool update` with a registry (entry `commands`; the world of tool/tu1-update with 2 of its 5 tools: foo (acme/foo 1.1.0, the repo has 1.2.0 with the pin nightly-2026-10-11-1a2b3c4, not installed) and bar (acme/bar 1.0.0, the repo has 1.1.0 with the pin nightly-2026-10-12-2664a27, not installed); the compiler nightly-2026-10-14-38a3029 is installed and is the default). `config.toml` has the registry http://127.0.0.1:9. TALON_LOG_KEY is the test key of mk-log.json. TALON_NOW=2026-10-15T12:00:00Z.
`tool update` has no registry app list (R-LV1: `tool update` reads only the GitHub list of the apps, so no check of the app): the lists of acme/foo and acme/bar are the GitHub lists as in tu1. The COMPILER pins are downloads of Talon and use the registry list (Q647): there is NO GitHub list of roc-lang/nightlies (a 404 that fails the run).
Run 1 (`tool update foo`, answer `y`): the pin is not installed: the offer (`asked!`, `RocInstall.offer!`) reads the registry compiler list (one GET /v1/toolchains?after=0), checks the leaf of log index 10 (R-LV1, R-LV2) before the prompt, then the download from roc-lang/nightlies (the size of the row) and the build of foo 1.2.0.
Run 2 (`tool update bar --yes`): `--yes` is the consent: no prompt, step 3 `Download` (`fetch_optional!`): the registry list again (the page after the last log index: the kept rows, R-AP47), the leaf of log index 11, the download, the build.
Red today: ToolUpdateFlow passes no `list` and no `registry` to `offer!` and `fetch_optional!`: the list is the GitHub list of roc-lang/nightlies (a 404 here) and no leaf is checked.
Direct guard: tool/tu1-update (TALON_REGISTRY=direct) is unchanged.""")
    drop(d, "fx/http/api.github.com/repos/roc-lang")
    drop(d, "fx/http/api.github.com/repos/acme/gm")
    drop(d, "fx/http/api.github.com/repos/acme/gs")
    for t in ("gm", "gs", "gp"):
        drop(d, f"given/home/.local/bin/{t}")
        drop(d, f"given/home/.local/share/talon/bin/{t}")
    drop(d, "fx/src/gm.src")
    drop(d, "fx/src/foo-1.1.0.src")
    tools = json.load(open(os.path.join(d, "given/home/.local/share/talon/tools.json")))
    tools["tools"] = {k: v for k, v in tools["tools"].items() if k in ("foo", "bar")}
    write(os.path.join(d, "given/home/.local/share/talon/tools.json"), json.dumps(tools, separators=(",", ":")) + "\n")
    hb = "4yUwFgumMQiw7gVYVnMSCTXy4LBkVmyhCUrdQHexZGRu"
    write(os.path.join(d, "fx/http/api.github.com/repos/acme/bar/releases%3Fper_page=100"), '[\n{"tag_name":"1.1.0","draft":false,"prerelease":false,"published_at":"2026-09-01T12:00:00Z","assets":[{"name":"%s.tar.zst","size":1048576,"browser_download_url":"https://github.com/acme/bar/releases/download/1.1.0/%s.tar.zst"}]},\n{"tag_name":"1.0.0","draft":false,"prerelease":false,"published_at":"2026-08-01T12:00:00Z","assets":[{"name":"2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN.tar.zst","size":1048576,"browser_download_url":"https://github.com/acme/bar/releases/download/1.0.0/2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN.tar.zst"}]}\n]\n' % (hb, hb))
    bar_old = open(os.path.join(d, "fx/src/bar-1.0.0.src")).read()
    write(os.path.join(d, "fx/src/bar-1.1.0.src"), bar_old.replace("nightly-2026-10-14-38a3029", P2))
    rows = [nightly(10, P1, "2026-10-11T15:00:00Z", 73700000), nightly(11, P2, "2026-10-12T15:00:00Z", 73600000)]
    routes(d, rows)
    out = log(d, {10: leaf(rows[0]), 11: leaf(rows[1])}, 12)
    write(os.path.join(d, "fx/env"), "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nTALON_GITHUB_API=https://api.github.com\n" + out + "\n")
    config(d)
    write(os.path.join(d, "fx/commands"), "tool update foo\ntool update bar --yes\n")
    write(os.path.join(d, "fx/answers"), "y\n")
    jobs = open(os.path.join(d, "fx/jobs")).read()
    jobs = jobs.replace("unbundle 2CLme", f"unbundle {hb}.tar.zst\t0\t-\t-\tdir:{{cwd}}/{hb};copy:{{cwd}}/{hb}/main.roc={{w}}/fx/src/bar-1.1.0.src\nunbundle 2CLme")
    write(os.path.join(d, "fx/jobs"), jobs)
    write(os.path.join(d, "fx/probes"), "# One row for each build, in order (the build probes of the case).\n0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}\n0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}\n")


def rd40():
    d = fresh("probe/rc25-probe-range-nightly-line", "probe/rd40-range-logged")
    write(os.path.join(d, "rules"), """R-PB3 R-PB4 R-NI4 R-DL4 R-DL5 R-NS3 R-C7 R-CV1 R-LV1 R-LV2 R-SG3 R-IX4 Q647 Q648 Q672 (slice 269d2b, B6: ProbeSearch.roc, the compiler list and the download of `fetch_optional!`). `tln probe json --range --probe-downloads` with a registry (entry `commands`; the project, the packages and the fake roc of probe/rc25-probe-range-nightly-line). `config.toml` has the registry http://127.0.0.1:9 and `default-roc` = n09. TALON_LOG_KEY is the test key of mk-log.json. TALON_NOW=2026-10-15T12:00:00Z.
The registry lists the nightlies nightly-2026-10-09-9d9d9d9 (log index 10, installed) and nightly-2026-10-10-0e0e0e0 (log index 11, NOT installed). There is NO GitHub list (a request to roc-lang/nightlies or roc-lang/roc is a 404 that fails the run). The unit probe of json passes everywhere (no row of fx/units).
The search (R-NS3: the compilers that Talon selects by itself, probe searches) reads D from the registry list (one GET /v1/toolchains?after=0, R-CV1): D is n09, n10. Phase 1 probes n09 (installed): the lower end is real, the upper end is not (n10 is not installed). Phase 2 (`--probe-downloads`, R-NI4): the download of n10 comes from the SAME list (the kept rows: no second request, R-IX4), is log checked before the lock and the download (the leaf of log index 11, R-LV1, R-LV2), then the probe on n10 passes: both ends are real, exit 0, `data.downloads` is 1.
Red today: ProbeSearch reads `Nightlies.list!` (the GitHub list: a 404 here) and `fetch_optional!` has no `list`.
Direct guard: probe/pd1-downloads and probe/rc25-probe-range-nightly-line (TALON_REGISTRY=direct) are unchanged.""")
    drop(d, "fx/http")
    for t in ("0.1.0", "0.1.1", "nightly-2026-10-10-0e0e0e0"):
        drop(d, f"given/home/.cache/roc/toolchains/{t}")
    rows = [nightly(10, "nightly-2026-10-09-9d9d9d9", "2026-10-09T15:00:00Z", 73000009), nightly(11, "nightly-2026-10-10-0e0e0e0", "2026-10-10T15:00:00Z", 73000000)]
    routes(d, rows)
    out = log(d, {10: leaf(rows[0]), 11: leaf(rows[1])}, 12)
    write(os.path.join(d, "fx/env"), "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\n" + out + "\n")
    config(d, 'default-roc = "nightly-2026-10-09-9d9d9d9"\n\n[probe]\ntimeout = 9\n')
    write(os.path.join(d, "fx/commands"), "probe json --range --probe-downloads --file p1/main.roc\n")
    jobs = open(os.path.join(d, "fx/jobs")).read()
    jobs += """# R-DA3 the download, R-HF5 the extract, R-HF2 the chmod, R-GC10 the compat check.
curl --fail\t0\t-\t-\tfile:{out}
tar -xf\t0\t-\t-\tfile:{dir}/roc;file:{dir}/LICENSE;file:{dir}/legal_details
chmod 0755\t0\t-\t-\t-
nightly-2026-10-10-0e0e0e0.0123456789abcdef.tmp/roc check\t1\t-\t1 error and 0 warnings\tdir:{w}/home/.cache/roc/compat-0e0e0e0
"""
    write(os.path.join(d, "fx/jobs"), jobs)
    write(os.path.join(d, "fx/programs"), "curl\nwget\ntar\n")


def rd41():
    """Q269d2b-1 (a): `probe --range` with the BUILT-IN default registry that does not answer: exit 15, no fall back to the GitHub list (a GitHub list that WOULD answer is in the case)."""
    d = fresh("probe/rd40-range-logged", "probe/rd41-range-default-down")
    write(os.path.join(d, "rules"), """R-PB3 R-NS3 R-CV1 R-RG9 R-OUT4 Q647 Q669 Q672 Q269d2b-1 (a) (the user, 2026-12-03; slice 269d2b, B6, B9). No registry in config.toml and no TALON_REGISTRY: the built-in default https://registry.roc-talon.org gives no answer (no DNS). A GitHub list of roc-lang/nightlies that WOULD answer is in the case, but `probe --range` never reads it: the search can download compilers (`--probe-downloads`), and a choice of Talon never comes from an unlogged list (Q647).
`tln probe json --range --probe-downloads`: exit 15, the text of the built-in default that names TALON_REGISTRY=direct (as registry/rd36 for `setup`). No GitHub request, no probe, no download.
Red today: ProbeSearch reads the GitHub list and the search runs (exit 0).""")
    drop(d, "fx/http")
    write(os.path.join(d, "fx/http/registry.roc-talon.org/v1/toolchains%3Fafter=0"), "")
    write(os.path.join(d, "fx/http/registry.roc-talon.org/v1/toolchains%3Fafter=0.meta"), "error failed could not resolve host: registry.roc-talon.org\n")
    src = os.path.join(CASES, "probe/rc25-probe-range-nightly-line/fx/http")
    shutil.copytree(src, os.path.join(d, "fx/http"), dirs_exist_ok=True)
    drop(d, "mk-log.json")
    write(os.path.join(d, "fx/env"), "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\n")
    write(os.path.join(d, "given/home/.config/talon/config.toml"), 'share = true\ndefault-roc = "nightly-2026-10-09-9d9d9d9"\n\n[probe]\ntimeout = 9\n')


def release(log, tag, iso, size=95000001):
    return dict(tag=tag, target="linux_x86_64", asset_name=f"roc-linux_x86_64-{tag}.tar.gz", sha256=FAKE, size=size, published_at=ms(iso), log_index=log)


def rd42():
    """GUARD (green on the code of 269d2b): `probe --range` in a registry run whose list has both lines keeps the line of the pin (RQ3 (a), R-NS2, Q648)."""
    d = fresh("probe/rc25-probe-range-nightly-line", "probe/rd42-range-line-registry")
    write(os.path.join(d, "rules"), """R-PB3 R-PB4 R-NS2 R-NS3 R-EP5 R-EP11 R-C7 R-CV1 R-IX4 RQ3 Q648 Q672 (slice 269d2b, B6: the line filter of `ProbeSearch.run!` for a registry list; a GUARD, green on the code). `tln probe json --range` with a registry (the world of probe/rc24 and rc25: 0.1.0, 0.1.1 and the nightlies n09, n10 are installed; the unit probe of json passes everywhere). The registry lists BOTH lines: n09 (log index 10), n10 (11), 0.1.0 (12) and 0.1.1 (13). No GitHub list (a request is a 404), no TALON_LOG_KEY (nothing is downloaded, so no log check).
Run 1 (p1, the pin is the nightly n09): D is the nightlies only: the range is `n09 .. n10`, both ends real, and no release is probed. One GET of the list.
Run 2 (p2, the pin is the release 0.1.0): D is the releases only: the range is `0.1.0 .. 0.1.1`, both ends real, and no nightly is probed. The list is read again as the page after the last log index (the kept rows, R-AP47: `after=13`, an empty page).
A mutant with no line filter gives D of 4 releases that are never ordered against each other (Q648): the range and the probes differ.""")
    drop(d, "fx/http")
    rows = [nightly(10, "nightly-2026-10-09-9d9d9d9", "2026-10-09T15:00:00Z", 73000009), nightly(11, "nightly-2026-10-10-0e0e0e0", "2026-10-10T15:00:00Z", 73000000), release(12, "0.1.0", "2026-09-20T12:00:00Z"), release(13, "0.1.1", "2026-10-08T12:00:00Z")]
    routes(d, rows)
    write(os.path.join(d, "fx/env"), "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\n")
    config(d, 'default-roc = "nightly-2026-10-09-9d9d9d9"\n\n[probe]\ntimeout = 9\n')
    write(os.path.join(d, "fx/commands"), "probe json --range --file p1/main.roc\nprobe json --range --file p2/main.roc\n")
    shutil.copy(os.path.join(CASES, "probe/rc24-probe-range-release/given/project/p1/main.roc"), os.path.join(d, "given/project/p2/main.roc")) if os.makedirs(os.path.join(d, "given/project/p2"), exist_ok=True) is None else None


def rd43():
    """Q269d2b-3 (b): a yanked id leaves the search window D in a registry run."""
    d = fresh("probe/rd40-range-logged", "probe/rd43-range-yanked")
    write(os.path.join(d, "rules"), """R-PB3 R-PB4 R-NI4 R-DL4 R-NS2 R-NS3 R-C6 R-CV1 R-LV1 R-LV2 R-SG3 R-IX4 R-EC12 Q647 Q670 Q672 Q269d2b-3 (b) (the user, 2026-12-03; slice 269d2b, B11 for `probe --range`). `tln probe json --range --probe-downloads` with a registry (the world of probe/rd40). The registry lists n08 (log index 10, NOT installed), n09 (11, installed) and n10 (12, NOT installed), and its page has `yanked: [n10]`. The unit probe of json passes on n09 and FAILS on n08.
A yanked id leaves D (the window of the search) in a registry run, so the ends next to it are real: D is n08, n09. Phase 1 probes n09 (pass). Phase 2 downloads n08 (one GET of the list, the leaf of log index 10 checked before the lock, R-LV1), probes it (a fail): the range is `n09 .. n09`, the lower end is real (n08 failed) and the upper end is real (n09 is the end of D). Exit 0. n10 is never downloaded and never probed, and nothing is printed for it. With n10 in D the upper end would be unknown (exit 12): the user's reason for (b).
Red today: D keeps n10, so the search asks for n10 first (a download and a probe of a yanked compiler).""")
    rows = [nightly(10, "nightly-2026-10-08-8c8c8c8", "2026-10-08T15:00:00Z", 73000008), nightly(11, "nightly-2026-10-09-9d9d9d9", "2026-10-09T15:00:00Z", 73000009), nightly(12, "nightly-2026-10-10-0e0e0e0", "2026-10-10T15:00:00Z", 73000000)]
    drop(d, "fx/http")
    routes(d, rows, yanked=["nightly-2026-10-10-0e0e0e0"])
    out = log(d, {10: leaf(rows[0]), 11: leaf(rows[1]), 12: leaf(rows[2])}, 12)
    write(os.path.join(d, "fx/env"), "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\n" + out + "\n")
    write(os.path.join(d, "fx/units"), "# <hash>:<compiler> <code> <stdout> <stderr>: the answer of a unit probe. No row: it passes.\n4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq:nightly-2026-10-08-8c8c8c8\t1\t-\t../fixtures/check/out/unit-fail.stderr\n")
    jobs = open(os.path.join(d, "fx/jobs")).read().replace("nightly-2026-10-10-0e0e0e0.0123456789abcdef.tmp/roc check", "nightly-2026-10-08-8c8c8c8.0123456789abcdef.tmp/roc check").replace("compat-0e0e0e0", "compat-8c8c8c8")
    write(os.path.join(d, "fx/jobs"), jobs)


def ps14():
    """Old case probe/ps14-share-after-12 (config.toml has a registry): the compiler list of `probe --range` is now the registry list (B6, Q647), so the 10 nightlies of its GitHub list become the rows of GET /v1/toolchains (same tag, size, sha256 and time; log index 1 to 10, oldest first). The GitHub route is removed."""
    d = os.path.join(CASES, "probe/ps14-share-after-12")
    route = os.path.join(d, "fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100")
    if not os.path.exists(route):
        return
    rels = json.load(open(route))
    rows = []
    for i, r in enumerate(sorted(rels, key=lambda r: r["published_at"]), 1):
        a = r["assets"][0]
        row = nightly(i, r["tag_name"], r["published_at"], a["size"])
        row["sha256"] = a["digest"].split(":")[1]
        rows.append(row)
    shutil.rmtree(os.path.join(d, "fx/http/api.github.com/repos/roc-lang"))
    routes(d, rows)


CASES_MAP = {"rd43": rd43, "rd41": rd41, "rd42": rd42, "ps14": ps14, "rd38": rd38, "rd39": rd39, "rd40": rd40}
for k in (sys.argv[1:] or CASES_MAP):
    CASES_MAP[k]()
    print("wrote", k)
