#!/usr/bin/env python3
"""Slice 269d1 (test agent): the fixtures of the L2 cases registry/rd*, in the shape of the live Worker (GET /v1/toolchains with the member `yanked`, slices 268 and 271).
Usage (repo root): python3 research/slice-269d1/gen.py [case ...]
NOTE: rd6 and rd7 are copies of roc/ri15 and roc/ri17 and gen.py removes their expect/ (the expect files of rd7 are the baked ones with the stderr written by hand: see the slice doc, 269d1 tests).
It writes entry, fx/*, given/*, mk-log.json for each case and runs tests/tools/mk-log.mjs. The expect/ files are not written here (TW21: baked or written by hand and read).
Real data of 0.1.0: research/roc-0.1.0/RELEASE.md (published 2026-11-30T02:25:48Z, assets roc-<target>-0.1.0.tar.gz). sha256 FAKE is the sha256 of the bytes of the fake download of L2 (as tests/commands/cases/roc/ri1-install-unlisted)."""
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


def mk(name, rules, commands, pages, leaves=None, size=None, now="2026-12-02T12:00:00Z", answers="", jobs=JOBS, platform=None, extra_env="", kept_rows=None, kept_log=None, kept_yanked=None, config_extra="", log=True, project=None):
    d = os.path.join(CASES, name)
    write(os.path.join(d, "entry"), "commands")
    write(os.path.join(d, "rules"), rules.strip() + "\n")
    write(os.path.join(d, "fx/commands"), "\n".join(commands) + "\n")
    write(os.path.join(d, "fx/answers"), answers)
    write(os.path.join(d, "fx/jobs"), jobs)
    write(os.path.join(d, "fx/programs"), "curl\nwget\ntar\n")
    write(os.path.join(d, "fx/tty"), "stdin=true\nstderr=true\n")
    if platform:
        write(os.path.join(d, "fx/platform"), platform)
    write(os.path.join(d, "given/home/.config/talon/config.toml"), 'registry = "http://127.0.0.1:9"\nshare = true\n' + config_extra)
    write(os.path.join(d, "given/home/.local/share/talon/share.json"), SHARE)
    for after, body in pages.items():
        write(os.path.join(d, f"fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter={after}"), body)
        write(os.path.join(d, f"fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter={after}.meta"), "status 200\nheader content-type: application/json\nheader cache-control: max-age=300\n")
    if kept_rows is not None:
        text = '{"format":1,"rows":' + json.dumps(kept_rows, separators=(",", ":")) + (',"yanked":' + json.dumps(kept_yanked, separators=(",", ":")) if kept_yanked is not None else "") + "}\n"
        write(os.path.join(d, "given/home/.cache/roc/talon/index/registry/http_127.0.0.1_9/toolchains.json"), text)
    env = f"HOME={{w}}/home\nTALON_NOW={now}\nTALON_INTERACTIVE=1\n"
    if log:
        spec = dict(host="127.0.0.1:9", leaves={str(k): v for k, v in (leaves or {}).items()}, serve=[dict(file="checkpoint", size=size)])
        if kept_log:
            spec["kept"] = kept_log
        write(os.path.join(d, "mk-log.json"), json.dumps(spec, indent=1) + "\n")
        out = subprocess.run(["node", os.path.join(ROOT, "tests/tools/mk-log.mjs"), d], check=True, capture_output=True, text=True).stdout.strip()
        env += out + "\n"
    write(os.path.join(d, "fx/env"), env + extra_env)
    os.makedirs(os.path.join(d, "expect"), exist_ok=True)


def main(only):
    cases = {}

    # rd1: the world of roc/ri1-install-unlisted, but the registry lists 0.1.0 (R-IK9 code 1: group roc-lang/roc:<target>, version the tag).
    n, r = nightly(10), rel("0.1.0", 20)
    cases["rd1-install-listed-release"] = lambda: mk(
        "rd1-install-listed-release",
        """R-CV1 R-CV3 R-AP80 R-LV1 R-LV2 R-SG3 R-SE11 R-NS2 Q647 Q650 (slice 269d1, B1 to B3; the world of roc/ri1-install-unlisted and logproof/lp17-compiler). The registry http://127.0.0.1:9 lists a nightly (log index 10) and the release 0.1.0 (log index 20, the row of tests/tools via research/slice-269d1/gen.py: asset roc-linux_x86_64-0.1.0.tar.gz, the size and the time of the real release). The leaf at log index 20 is `roc-lang/roc:linux_x86_64 0.1.0 sha256:<hex> <time>` (D-LEAF). TALON_LOG_KEY is the test key of mk-log.json.
Run 1: `tln roc install 0.1.0`: the list is read (one GET), the release is LISTED, so no request to api.github.com (Q647: a listed id never goes to GitHub); the log check proves the leaf of index 20 (the group is the release group, not roc-lang/nightlies) and writes the copies; the prompt; the download is the URL https://github.com/roc-lang/roc/releases/download/0.1.0/roc-linux_x86_64-0.1.0.tar.gz (R-AP80: the repo roc-lang/roc follows from the tag form, mutant M4) with the size of the row (95.0 MB); no note `is not in the registry log` (it is in the log), no first-seen row of the source github-digest: the pin has the source registry (R-CV5). 0.1.0 becomes the default (R-SO15). The compat warning is RQ25 (open), as in ri1.
Run 2: installed: no request, no log call (R-LV1).
Red today: the row of 0.1.0 is skipped by Nightlies.from_rows, so 0.1.0 is read from GitHub (a request to api.github.com that this case does not answer), and the log group of a compiler is always roc-lang/nightlies.""",
        ["roc install 0.1.0", "roc install 0.1.0"],
        {0: page([n, r], yanked=[])},
        leaves={10: leaf(n), 20: leaf(r)},
        size=20,
    )

    # rd2: no leaf for the listed release: the entry at its log index is an entry of another release (a filler entry).
    cases["rd2-leaf-missing"] = lambda: mk(
        "rd2-leaf-missing",
        """R-LV2 R-LV11 R-LV12 R-SG3 R-SE11 Q647 (slice 269d1, B3, mutant M3). As rd1, but the log has no leaf of 0.1.0: the entry at log index 20 is a filler entry of another release (github.com/acme/filler/...). A release row with no leaf is exit 16 (T1, `the log of <base> has another entry at log index 20: <entry>`), as lp17b for a nightly: no prompt, no download, no log copy, no GitHub request (the release is listed, Q647). The leaf of the nightly (log index 10) is good, but only the leaf of the checked release counts.
Red today: the release row is skipped, so 0.1.0 comes from GitHub (a request that this case does not answer).""",
        ["roc install 0.1.0"],
        {0: page([nightly(10), rel("0.1.0", 20)], yanked=[])},
        leaves={10: leaf(nightly(10))},
        size=20,
    )

    # rd3: the leaf has another group. Run 1: a nightly group for a release. Run 2: a release group for a nightly.
    n, r = nightly(10), rel("0.1.0", 20)
    cases["rd3-leaf-other-group"] = lambda: mk(
        "rd3-leaf-other-group",
        """R-LV2 R-LV11 R-SG3 R-SE11 Q647 (slice 269d1, B3, mutant M2: the group is not compared). As rd1, but the leaves have the wrong group. Run 1: the leaf of 0.1.0 (log index 20) is `roc-lang/nightlies:linux_x86_64 0.1.0 sha256:<same hex> <same time>`: version and hash are right, the GROUP is the nightly group: exit 16 (T1), the text names the entry of the leaf. Run 2: the leaf of the nightly (log index 10) is `roc-lang/roc:linux_x86_64 nightly-2026-10-12-2664a27 sha256:<hex>`: a release group for a nightly: exit 16. Each stops before the prompt, with no download and no GitHub request.
Run 2 is green today (a nightly group is the only group of today); run 1 is red (the release is skipped, so 0.1.0 comes from GitHub).""",
        ["roc install 0.1.0", f"roc install {NIGHTLY}"],
        {0: page([n, r], yanked=[]), 20: page([], yanked=[])},
        leaves={10: leaf(n, group="roc-lang/roc:linux_x86_64"), 20: leaf(r, group="roc-lang/nightlies:linux_x86_64")},
        size=20,
    )

    # rd4: the hash of the leaf differs.
    n, r = nightly(10), rel("0.1.0", 20)
    cases["rd4-hash-differs"] = lambda: mk(
        "rd4-hash-differs",
        """R-LV2 R-LV11 R-SG3 R-SE11 R-CV6 Q647 (slice 269d1, B3). As rd1, but the leaf of 0.1.0 (log index 20) has the group and the version of the release and ANOTHER sha256 than the row (the row has the sha256 that GitHub has for the asset): exit 16 (T1) with the entry of the leaf in the text, before the prompt and the download. A release is not trusted by its GitHub digest when the log says another hash.
Red today: the release row is skipped, so 0.1.0 comes from GitHub.""",
        ["roc install 0.1.0"],
        {0: page([n, r], yanked=[])},
        leaves={10: leaf(n), 20: leaf(r, hash_=OTHER)},
        size=20,
    )

    # rd8, rd9: RQ24 (b), Q269d1-2 (a): a wrong asset_name, and a leaf time newer than the row.
    n, r = nightly(10), rel("0.1.0", 20)
    cases["rd8-asset-name-differs"] = lambda: mk(
        "rd8-asset-name-differs",
        """R-CV3 R-AP80 R-LV2 R-SE11 Q647 Q670 RQ24 (slice 269d1, B2, Q269d1-2 (a), D-ASSET). As rd1, but the row of 0.1.0 names the asset `roc-source-0.1.0.tar.gz` (a real asset of the release, but not the compiler): D-ASSET is exactly `roc-<target>-<tag>.tar.gz` (`.zip` for windows_x86_64). Exit 16 as for a hash mismatch, text (TW24 proposal) `0.1.0 (linux_x86_64): the registry row names the asset roc-source-0.1.0.tar.gz, but the asset of the release is roc-linux_x86_64-0.1.0.tar.gz. Talon wrote nothing.` The stop is before the log call, the prompt and the download; no GitHub request. The rows are still read and pinned (the list part is done).
Red today: the release row is skipped, so 0.1.0 comes from GitHub.""",
        ["roc install 0.1.0"],
        {0: page([n, rel("0.1.0", 20, asset="roc-source-0.1.0.tar.gz")], yanked=[])},
        leaves={10: leaf(n), 20: leaf(r)},
        size=20,
    )

    cases["rd9-leaf-time-newer"] = lambda: mk(
        "rd9-leaf-time-newer",
        """R-LV2 R-LV11 R-SG3 R-SE11 Q647 Q670 RQ24 (slice 269d1, B3, Q269d1-2 (a), IR-B4). As rd1, but the leaf of 0.1.0 has the time 2026-12-05T08:00:00Z, later than the `published_at` of the row (2026-11-30T02:25:48Z): the row makes the release look older than the log says (a row that is too old would pass min-release-age). Group, version and hash are right. Exit 16 as for a hash mismatch, text (TW24 proposal) `0.1.0 (linux_x86_64): the log of http://127.0.0.1:9 has the time 2026-12-05T08:00:00Z at log index 20, later than the row time 2026-11-30T02:25:48Z. Talon wrote nothing.` No prompt, no download, no log copy. A leaf time equal to or older than the row is good (rd1).
Red today: the release row is skipped, so 0.1.0 comes from GitHub.""",
        ["roc install 0.1.0"],
        {0: page([n, r], yanked=[])},
        leaves={10: leaf(n), 20: leaf(r, time=1796457600000)},
        size=20,
    )

    # rd5: kept rows of an older list, then a release row.
    n, r = nightly(10), rel("0.1.0", 20)
    cases["rd5-rows-after-update"] = lambda: mk(
        "rd5-rows-after-update",
        """R-AP47 R-IX4 R-CV1 R-LV1 R-AP5 (slice 269d1, B5). The kept file toolchains.json has ONE row (the nightly, log index 10, as written by tln 0.0.1), no member `yanked`, and the kept checkpoint of size 10. The registry has since listed the release 0.1.0 at log index 20 (its page after=10 has that row and the member yanked).
Run 1: `tln roc install 0.1.0`: ONE GET with after=10 (the largest kept log index: no second full read, R-AP47), no request with after=0; the file after the read has both rows and the member `yanked` (the set read on the page, here the empty set: the page has the member, so the file gets it, also when it is empty); the log check reads the checkpoint of size 20; the install as in rd1.
Run 2: `tln roc install nightly-2026-10-12-2664a27`: after=20 (the release row is a kept row now), an empty page, no write of the rows; the nightly installs from its leaf. So a kept release row of 0.0.2 does not make a second full read, also when an older tln (a downgrade, which keeps the unknown rows of the file as they are) is run between the two.
Red today: the release row is skipped by from_rows, the member yanked is not read or written.""",
        ["roc install 0.1.0", f"roc install {NIGHTLY}"],
        {10: page([r], yanked=[]), 20: page([], yanked=[])},
        leaves={10: leaf(n), 20: leaf(r)},
        size=20,
        kept_rows=[n],
        kept_log=dict(size=10, tiles=True),
    )

    # rd6: --snapshot log:N hides a listed release.
    d6 = os.path.join(CASES, "rd6-snapshot")

    def build_rd6():
        src = os.path.join(ROOT, "tests/commands/cases/roc/ri15-snapshot-log")
        subprocess.run(["rm", "-rf", d6], check=True)
        subprocess.run(["cp", "-a", src, d6], check=True)
        subprocess.run(["rm", "-rf", os.path.join(d6, "expect"), os.path.join(d6, "fx/http/api.github.com")], check=True)
        os.makedirs(os.path.join(d6, "expect"), exist_ok=True)
        rows = [
            dict(tag="nightly-2026-10-11-1a2b3c4", target="linux_x86_64", asset_name="roc_nightly-linux_x86_64-2026-10-11-1a2b3c4.tar.gz", sha256="3e4ebcdac764d6259eb45a22f647754c94d15d36f0a04ede0cdd83f0ca28a703", size=1010, published_at=1791676800000, log_index=10),
            dict(tag="nightly-2026-10-12-2664a27", target="linux_x86_64", asset_name="roc_nightly-linux_x86_64-2026-10-12-2664a27.tar.gz", sha256="fc5fa5a2d050ea058f960436a9514119f70d405a8eb17adf3dac6855b127b4e4", size=1020, published_at=1791763200000, log_index=19),
            rel("0.1.0", 41, size=95016159, pub=1791849600000),
        ]
        write(os.path.join(d6, "fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0"), page(rows, yanked=[]))
        write(os.path.join(d6, "rules"), """R-AP19 R-AP50 R-CV1 R-DT3 Q647 Q650 (slice 269d1, B4; a copy of roc/ri15-snapshot-log, which has no row of 0.1.0). Here the registry LISTS 0.1.0: its row has log index 41 (the third row), and `[toolchain] roc = "=0.1.0"`. `tln update --no-check --dry-run --snapshot log:30`: the row of log index 41 is hidden as any row (R-AP19), so the release is not a candidate; it is LISTED (the registry has the row), so Talon does not take it from GitHub (Q647) and does not say that it has no log index (that text is for an unlisted compiler, ri15): the failure is the range failure of R-SO13, exit 10, `no compiler release is in [toolchain] roc (=0.1.0)`. No request to api.github.com.
The old text of ri15 for an unlisted 0.1.0 stays in ri15. This case is a guard that a listed release is hidden by the snapshot as a nightly is (it can be green today: the tag is in the tags of the read, and no row is shown).""" + "\n")

    cases["rd6-snapshot"] = build_rd6

    # rd7: RQ18 (a): a listed release with no row for the host target. A copy of roc/ri17-no-asset-windows-arm64 (the Windows layout of the home).
    d7 = os.path.join(CASES, "rd7-listed-no-host-row")

    def build_rd7():
        src = os.path.join(ROOT, "tests/commands/cases/roc/ri17-no-asset-windows-arm64")
        subprocess.run(["rm", "-rf", d7], check=True)
        subprocess.run(["cp", "-a", src, d7], check=True)
        subprocess.run(["rm", "-rf", os.path.join(d7, "expect"), os.path.join(d7, "fx/http/api.github.com")], check=True)
        os.makedirs(os.path.join(d7, "expect"), exist_ok=True)
        rows = [rel("0.1.0", 20 + i, target=t) for i, t in enumerate(["linux_x86_64", "linux_arm64", "macos_apple_silicon", "macos_x86_64", "windows_x86_64"])]
        write(os.path.join(d7, "fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0"), page(rows, yanked=[]))
        write(os.path.join(d7, "rules"), """R-CV2 R-CV8 R-AP80 R-IK9 Q647 RQ18 (slice 269d1, B1; the answer RQ18 (a) of the user, 2026-12-02; a copy of roc/ri17-no-asset-windows-arm64). The registry LISTS 0.1.0: rows for linux_x86_64, linux_arm64, macos_apple_silicon, macos_x86_64 and windows_x86_64 (the 5 targets of 0.1.0, D-DONE), and none for windows_arm64. The host is windows arm64. `tln roc install 0.1.0 --yes`: the release is listed, so Talon does NOT read GitHub (ri17 reads the tag from GitHub, because its registry does not list 0.1.0); the release has no asset for the host: exit 2, `0.1.0 has no asset for windows_arm64` (the text of Toolchain.pick_failed, as in ri17). No prompt, no download, no log call (the registry is not asked for a log proof of a compiler that is not installed).
Red today: from_rows skips the release rows, and the tag is read from GitHub (a request that this case does not answer: exit 15).""" + "\n")

    cases["rd7-listed-no-host-row"] = build_rd7

    # Yank (Q670 Y2, B11). World: nightly (10), 0.1.0 (20), 0.1.1 (30). NOW is 2026-12-10, so each release is older than 2 days.
    n, r0, r1 = nightly(10), rel("0.1.0", 20), rel("0.1.1", 30, pub=PUB_011, size=95100000)
    lv = {10: leaf(n), 20: leaf(r0), 30: leaf(r1)}
    NOW = "2026-12-10T12:00:00Z"

    cases["rd20-yanked-auto"] = lambda: mk(
        "rd20-yanked-auto",
        """R-CV1 R-NS3 R-AP5 R-IX4 R-LV1 Q670 (slice 269d1, B11, Y2; mutant M9). The registry lists the nightly (log index 10), 0.1.0 (20) and 0.1.1 (30). Each page has `"yanked":["0.1.1"]`: 0.1.1 is yanked. TALON_NOW 2026-12-10: both releases are older than 2 days, so only the yank keeps 0.1.1 from the choice. No compiler is installed.
Run 1: `tln roc update stable` (the automatic choice of the release line): the newest release that is NOT yanked is 0.1.0 (an automatic choice skips a yanked compiler; without the yank it would be 0.1.1, the newest). It is log checked (leaf 20, checkpoint of size 30), prompted, installed, and becomes the default. 0.1.1 is not mentioned (the skip is silent: a warning is for a name, rd21). The 3 rows are pinned (a yanked compiler keeps its row: the pin is recorded as for any row, R-CV6). The kept file gets the member `yanked` with the set of the page, after the rows.
Run 2: the same command: `after=30`, an empty page with the same set: no write; 0.1.0 is installed and is the newest allowed release: `0.1.0 is the newest`.
Red today: the member yanked is not read, and the release rows are skipped.""",
        ["roc update stable", "roc update stable"],
        {0: page([n, r0, r1], yanked=["0.1.1"]), 30: page([], yanked=["0.1.1"])},
        leaves=lv,
        size=30,
        now=NOW,
    )

    cases["rd21-yanked-named"] = lambda: mk(
        "rd21-yanked-named",
        """R-CV1 R-LV1 R-LV2 R-AP5 Q647 Q650 Q670 (slice 269d1, B11, Y2; mutant M10: a yanked row is read as not listed). As rd20 (0.1.1 is yanked, its row and its leaf are good). `tln roc install 0.1.1`: a NAME still works. The yank is tested before "not listed": 0.1.1 has its row, so it is listed (a yanked compiler keeps its row), and it never takes the GitHub path (no request to api.github.com, no note `is not in the registry log`). The check is the full check of any compiler: the sha256 of the row, and the log check of the leaf at log index 30 (R-LV1). A warning on stderr (TW24 proposal): `warning: 0.1.1 is yanked by the registry. Talon uses it because you named it.` Then the prompt, the download of the roc-lang/roc URL, the install.
Red today: the release row is skipped, so 0.1.1 is read from GitHub.""",
        ["roc install 0.1.1"],
        {0: page([n, r0, r1], yanked=["0.1.1"])},
        leaves=lv,
        size=30,
        now=NOW,
    )

    cases["rd22-yanked-kept-list"] = lambda: mk(
        "rd22-yanked-kept-list",
        """R-AP47 R-IX4 R-IX6 R-AP5 R-CV1 Q670 (slice 269d1, B11, Y2; mutant M9: the yank set is not stored when there is no new row). The kept file has the 3 rows (log index up to 30) and the member `"yanked":[]`: the registry yanks 0.1.1 AFTER the rows were read. The page after=30 has NO new row and `"yanked":["0.1.1"]`: the set is new.
Run 1: `tln roc update stable`: ONE GET after=30 (R-AP47: no full read); the set of the page is used at once (0.1.1 is skipped, 0.1.0 is picked, installed, default) and is STORED: the kept file is written with the member `yanked` = ["0.1.1"], also with no new row. The rows of the file do not change.
Run 2: `tln roc update stable --offline`: no request; the set of the kept file is used, so the pick is 0.1.0, which is installed: `0.1.0 is the newest`. (With the old set the pick would be 0.1.1, which is not installed: an offline failure.)
Red today: no member yanked is read.""",
        ["roc update stable", "roc update stable --offline"],
        {30: page([], yanked=["0.1.1"])},
        leaves=lv,
        size=30,
        now=NOW,
        kept_rows=[n, r0, r1],
        kept_yanked=[],
        kept_log=dict(size=30, tiles=True),
    )

    cases["rd23-yanked-offline"] = lambda: mk(
        "rd23-yanked-offline",
        """R-IX6 R-AP5 R-IX4 R-NS3 Q670 (slice 269d1, B11, Y2). The kept file has the 3 rows and `"yanked":["0.1.1"]`. `tln roc update stable --offline`: no request. The kept set is used: 0.1.0 is picked (0.1.1 is the newest release, but it is yanked). Nothing is installed and --offline sends no request, so the stop is the offline text of today for a missing compiler, and it names 0.1.0, not 0.1.1: `0.1.0 is not installed and --offline is set` (Toolchain.offline_missing, exit 15). The kept file is not changed (no write with --offline).
Red today: the release rows are skipped, so no release is picked.""",
        ["roc update stable --offline"],
        {},
        leaves=lv,
        size=30,
        now=NOW,
        kept_rows=[n, r0, r1],
        kept_yanked=["0.1.1"],
        kept_log=dict(size=30, tiles=True),
    )

    cases["rd24-all-yanked"] = lambda: mk(
        "rd24-all-yanked",
        """R-NS2 R-NS3 R-CV1 Q647 Q670 (slice 269d1, B11, Y2, condition 2 of D-STOP: an automatic choice that finds only yanked rows never goes to GitHub). The registry lists the nightly and the 2 releases, and yanks both releases: `"yanked":["0.1.0","0.1.1"]`. `tln roc update stable`: the release line has no compiler that an automatic choice may take: exit 10 (R-NS2: no compiler), the text is a TW24 proposal: `every release that the registry lists for linux_x86_64 is yanked`. No request to api.github.com (the log of calls has no GitHub URL), no prompt, no download. The nightly is not a release, so `stable` does not take it.
Red today: no member yanked is read, and the release rows are skipped.""",
        ["roc update stable"],
        {0: page([n, r0, r1], yanked=["0.1.0", "0.1.1"])},
        leaves=lv,
        size=30,
        now=NOW,
    )

    n2 = nightly(40, tag="nightly-2026-12-09-abcdef0", pub=1796800000000)
    cases["rd25-yanked-member-absent"] = lambda: mk(
        "rd25-yanked-member-absent",
        """R-AP47 R-IX4 R-AP5 R-AP44 Q670 (slice 269d1, B11, Y2: an absent member is unknown, the kept set stays). The kept file has the 3 rows and `"yanked":["0.1.1"]`. The page after=30 has ONE new row (a nightly, log index 40) and NO member `yanked` (a Worker of before slice 268, or a proxy that cut it; `decode_yank_page` gives `Err(Missing)`). `tln roc update stable`: the kept set stays: 0.1.1 is still skipped, 0.1.0 is picked, log checked (the kept checkpoint of size 30 covers its index), installed, default. The file is written with the new row (a new row is written), and the member `yanked` keeps its kept value ["0.1.1"] (it is not dropped and not set to []).
Red today: the release rows are skipped, and no member is read.""",
        ["roc update stable"],
        {30: page([n2], yanked=None)},
        leaves={**lv, 40: leaf(n2)},
        size=40,
        now=NOW,
        kept_rows=[n, r0, r1],
        kept_yanked=["0.1.1"],
        kept_log=dict(size=30, tiles=True),
    )

    for name, fn in cases.items():
        if only and not any(name.startswith(o) for o in only):
            continue
        fn()
        print("wrote", name)


main(sys.argv[1:])
