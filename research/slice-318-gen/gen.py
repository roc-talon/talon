#!/usr/bin/env python3
"""Slice 318 (docs/slices/318-unknown-repo-app.md): makes the L2 registry cases `ur1` to `ur6`.

Method (as slice 314c2a): each case has an ANALOG world that today's code handles: the app has a real file prefix (`joy-<hash>.tar.zst`) in the GitHub list and in the registry answer.
`gen.py analog` writes the analog cases into <root>/.tmp/analog318/registry/. The runner bakes them (`CASES=.tmp/analog318 UPDATE=1 tests/commands/run.sh <id>`), and the expected files are read by hand.
`gen.py final` copies each baked analog case into tests/commands/cases/registry/ and makes the changes that the slice needs (section 4 of the slice file):
 - the GitHub list has the app as a bare file (and, for `ur3`, the platform as a bare file),
 - the URL of the app in the expected files has no file prefix,
 - the answer of R-AP1 has the app in `apps` (derived group, real URL),
 - for `ur3` the second ingest (the platform) is added to calls.log, as the code of the slice must send it.
Usage: gen.py analog|final   (run from the repo root)
"""
import os, shutil, sys, json

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases/registry")
ANALOG = os.path.join(ROOT, ".tmp/analog318/registry")

PF = "BS1t7F2NzCnftJYorVoADdyAoJcBpffWnLwdPWbWDZiy"   # bare platform 0.35.0 (never fetched)
APP = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"  # app bundle 0.35.0 (fetched, header in fx/src)
PF34 = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"  # 0.34.0 files, never fetched
APP34 = "2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN"
J = "niclas-ahden/joy"
PUB = {"0.35.0": "2026-08-01T12:00:00Z", "0.34.0": "2026-07-01T12:00:00Z"}
MS = {"0.35.0": 1785585600000, "0.34.0": 1782907200000}
BOOK = ["0000000a-00000010-00004c60-8e61", "0000000b-00000011-00004c61-8e62", "0000000c-00000012-00004c62-8e63", "0000000d-00000013-00004c63-8e64"]

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def copy_tree(src, dst, skip=()):
    if os.path.exists(dst):
        shutil.rmtree(dst)
    for dp, dn, fn in os.walk(src):
        rel_dp = os.path.relpath(dp, src)
        if any(rel_dp == s or rel_dp.startswith(s + "/") for s in skip):
            continue
        for f in fn:
            sp = os.path.join(dp, f)
            tp = os.path.join(dst, os.path.relpath(sp, src))
            os.makedirs(os.path.dirname(tp), exist_ok=True)
            shutil.copy2(sp, tp)

def row(prefix, h, version, kind, idx, bare_url, series="0.35"):
    f = h if bare_url else prefix + h
    return {"log_index": idx, "hash": h, "group": f"github.com/{J}/releases/download/{{v}}/{prefix}", "series": series, "version": version,
            "url": f"https://github.com/{J}/releases/download/{version}/{f}.tar.zst", "tag": version, "roc_version": None, "repo": J,
            "published_at": MS[version], "yanked": False, "yank_reason": None, "withdrawn": None, "provenance": ["ingest"], "kind": kind}

def body(releases, apps=None):
    d = {"releases": releases}
    if apps:
        d["apps"] = apps
    d["checked"] = None
    d["repos"] = []
    return json.dumps(d, separators=(",", ":"))

def page(releases):
    # releases: list of (tag, [asset names]) in the order of the page
    out = []
    for tag, names in releases:
        assets = ",".join('{"name":"%s","size":1000,"browser_download_url":"https://github.com/%s/releases/download/%s/%s"}' % (n, J, tag, n) for n in names)
        out.append('{"tag_name":"%s","draft":false,"prerelease":false,"published_at":"%s","assets":[%s]}' % (tag, PUB[tag], assets))
    return "[" + ",".join(out) + "]"

def post_answer(prefix, h, version, kind_is_app, idx):
    g = f"github.com/{J}/releases/download/{{v}}/{prefix}"
    f = h if (kind_is_app and prefix == "") else prefix + h
    return '{"release":{"log_index":%d,"provenance":["ingest"],"hash":"%s","group":"%s","series":"0.35","version":"%s","url":"https://github.com/%s/releases/download/%s/%s.tar.zst","tag":"%s","roc_version":null,"repo":"%s","published_at":%d,"yanked":false,"yank_reason":null,"withdrawn":null}}' % (idx, h, g, version, J, version, f, version, J, MS[version])

def http_dir(case):
    return os.path.join(case, "fx/http")

def reg(case, name):
    return os.path.join(http_dir(case), "127.0.0.1%3A9/v1", name)

def setup(case, base, cmd, rules, gh_releases, posts, answer_body, final):
    """gh_releases: the GitHub page. posts: list of body files for the POSTs, in the order of the calls. answer_body: the answer of the second read of R-AP1."""
    copy_tree(os.path.join(CASES, base), case, skip=("expect", "fx/http"))
    shutil.rmtree(os.path.join(case, "fx/http"), ignore_errors=True)
    # the guard
    gh = os.path.join(http_dir(case), "api.github.com/repos", J)
    write(gh + "/@", '{"id":1,"full_name":"%s","private":false,"fork":false}' % J)
    write(gh + ".meta", "status 200\nheader Content-Type: application/json\n")
    write(gh + "/releases%3Fper_page=100", gh_releases)
    write(gh + "/releases%3Fper_page=100.meta", 'status 200\nheader Content-Type: application/json\nheader ETag: "g1"\n')
    # the first read of R-AP1: 404
    rel = reg(case, "packages/" + J + "/releases")
    write(rel, '{"type":"/errors/not-found","title":"Not found","status":404,"detail":"x"}')
    write(rel + ".meta", "status 404\nheader Content-Type: application/problem+json\nrequire-none authorization\nrequire-none cache-control\nrequire-none if-none-match\n")
    # the ingests
    if not posts:
        write(os.path.join(case, "fx/commands"), cmd + "\n")
        write(os.path.join(case, "rules"), rules)
        write(os.path.join(case, "entry"), "commands\n")
        return
    for i, b in enumerate(posts):
        suffix = "" if i == 0 else f".{i + 1}"
        write(reg(case, "releases.POST") + suffix, b)
        write(reg(case, "releases.POST") + suffix + ".meta", "status 201\nheader Location: /v1/artifacts/x\nheader Content-Type: application/json\nheader Talon-Bookmark: %s\nrequire content-type: application/json\nrequire-none authorization\nrequire-none talon-contributor\n" % BOOK[i])
    # the second read
    largest = BOOK[len(posts) - 1]
    write(rel + ".2", answer_body)
    write(rel + ".2.meta", 'status 200\nheader Content-Type: application/json\nheader ETag: "r1"\nheader Cache-Control: max-age=60\nrequire cache-control: no-cache\nrequire talon-bookmark: %s\nrequire-none if-none-match\nrequire-none authorization\n' % largest)
    write(os.path.join(case, "fx/commands"), cmd + "\n")
    write(os.path.join(case, "rules"), rules)
    write(os.path.join(case, "entry"), "commands\n")

SPECS = {}
def spec(cid, **kw):
    SPECS[cid] = kw

APP_NOTE = "R-AD35 R-AD2 R-SC3 R-AP9 R-AP1 R-DI4 R-T10 R-DA8 UR1 UR2 UR3 UR4 (slice 318, docs/slices/318-unknown-repo-app.md). The registry does not know niclas-ahden/joy: R-AP1 answers 404, the GitHub list is read, the ingests are sent, R-AP1 is read again with no-cache and the largest bookmark.\n"

# --- the worlds: each is (github page, posts, answer) for analog and final ---
def world_pair_one_release(final):
    app_file = APP + ".tar.zst" if final else "joy-" + APP + ".tar.zst"
    pg = page([("0.35.0", [PF + ".tar.zst", app_file])])
    posts = [post_answer("", PF, "0.35.0", False, 1), post_answer("joy-", APP, "0.35.0", True, 2)]
    if final:
        ans = body([row("", PF, "0.35.0", "platform", 1, True)], [row("joy-", APP, "0.35.0", "app", 2, True)])
    else:
        ans = body([row("", PF, "0.35.0", "platform", 1, True), row("joy-", APP, "0.35.0", "app", 2, False)])
    return pg, posts, ans

def world_full_name(final):
    # typed niclas-ahden/joy/joy. Analog: only the real file joy-<hash> is of that name (the platform is filtered out): ONE ingest. Final: 2 bare files, both are sent.
    if final:
        pg = page([("0.35.0", [PF + ".tar.zst", APP + ".tar.zst"])])
        posts = [post_answer("", PF, "0.35.0", False, 1), post_answer("joy-", APP, "0.35.0", True, 2)]
        ans = body([row("", PF, "0.35.0", "platform", 1, True)], [row("joy-", APP, "0.35.0", "app", 2, True)])
    else:
        pg = page([("0.35.0", [PF + ".tar.zst", "joy-" + APP + ".tar.zst"])])
        posts = [post_answer("joy-", APP, "0.35.0", True, 2)]
        ans = body([row("", PF, "0.35.0", "platform", 1, True), row("joy-", APP, "0.35.0", "app", 2, False)])
    return pg, posts, ans

def world_app_alone(final):
    app_file = APP + ".tar.zst" if final else "joy-" + APP + ".tar.zst"
    pg = page([("0.35.0", [app_file])])
    posts = [post_answer("joy-", APP, "0.35.0", True, 1)]
    if final:
        ans = body([], [row("joy-", APP, "0.35.0", "app", 1, True)])
    else:
        ans = body([row("joy-", APP, "0.35.0", "app", 1, False)])
    return pg, posts, ans

def world_two_releases(final):
    a35 = APP + ".tar.zst" if final else "joy-" + APP + ".tar.zst"
    a34 = APP34 + ".tar.zst" if final else "joy-" + APP34 + ".tar.zst"
    # the page lists the older release first: the order of the POSTs is by published_at, newest first, not the page order
    pg = page([("0.34.0", [PF34 + ".tar.zst", a34]), ("0.35.0", [PF + ".tar.zst", a35])])
    posts = [post_answer("", PF, "0.35.0", False, 3), post_answer("joy-", APP, "0.35.0", True, 4), post_answer("", PF34, "0.34.0", False, 1), post_answer("joy-", APP34, "0.34.0", True, 2)]
    if final:
        ans = body([row("", PF34, "0.34.0", "platform", 1, True, "0.34"), row("", PF, "0.35.0", "platform", 3, True)],
                   [row("joy-", APP34, "0.34.0", "app", 2, True, "0.34"), row("joy-", APP, "0.35.0", "app", 4, True)])
    else:
        ans = body([row("", PF34, "0.34.0", "platform", 1, True, "0.34"), row("joy-", APP34, "0.34.0", "app", 2, False, "0.34"),
                    row("", PF, "0.35.0", "platform", 3, True), row("joy-", APP, "0.35.0", "app", 4, False)])
    return pg, posts, ans

spec("ur1-pair-tool-install", base="n1-short-name", world=world_pair_one_release, cmd="tool install niclas-ahden/joy",
     rules=APP_NOTE + "`tln tool install niclas-ahden/joy`. Every release of the repository is a pair: a bare platform and a bare app (no file prefix). Rule UR1 (proposal): Talon sends BOTH files of the pair (2 ingests, the platform first: the order of the assets), because the kind is in the archive, not in the name. The registry gives the platform the plain label and the app the derived label (slice 314c1, N2, N3).\n"
           "Then R-AP1 has the platform in `releases` and the app in `apps`: the flow of registry/n1-short-name (the line `the app is niclas-ahden/joy/joy`, the install). Red before the slice: the pair is no candidate (the warning of R-DI4), so exit 2 and no ingest.\n"
           "The expected files are the files of the analog world (the app is the real file `joy-<hash>`), baked with today's code, read, and changed only in the URL of the app, the GitHub page, the cached answer (research/slice-318-gen/gen.py).\n")
spec("ur2-pair-x", base="n7-x-short-name", world=world_pair_one_release, cmd="x niclas-ahden/joy -- a",
     rules=APP_NOTE + "`tln x niclas-ahden/joy -- a`: the same world and the same ingests as ur1-pair-tool-install, and the flow of registry/n7-x-short-name (the app runs, the fake exec gives exit 3). Rule UR1. Red before the slice: exit 2, no ingest.\n")
spec("ur3-pair-full-name", base="n2-full-name", world=world_full_name, cmd="tool install niclas-ahden/joy/joy",
     rules=APP_NOTE + "`tln tool install niclas-ahden/joy/joy`: the user typed the derived full name. Rule UR2 (proposal): the same ingests as for `owner/repo`: both bare files are sent (the platform first). Today the name filter of `FullName.read_real!` keeps only a candidate whose name is the typed name, and a bare file has no name, so no file is sent: exit 2.\n"
           "No line `the app is` (a typed full name, N12). The flow of registry/n2-full-name.\n")
spec("ur4-app-alone-full-name", base="n2-full-name", world=world_app_alone, cmd="tool install niclas-ahden/joy/joy",
     rules=APP_NOTE + "`tln tool install niclas-ahden/joy/joy`: the release has ONE bare file, the app. Rule UR2: it is sent (1 ingest). R-AP1 has `releases: []` and the app in `apps` (as registry/n3-app-alone). Red before the slice: the typed full name filters the bare file out, so nothing is sent: exit 2.\n")
spec("ur5-app-alone-short-name", base="n3-app-alone", world=world_app_alone, cmd="tool install niclas-ahden/joy",
     rules=APP_NOTE + "`tln tool install niclas-ahden/joy`: the release has ONE bare file, the app. It is a candidate today (R-DI4: one asset with no prefix), so 1 ingest. Guard (green before the slice): the slice must keep this call count: 1 ingest, not 2.\n",
     guard=True)
spec("ur6-two-pairs", base="n1-short-name", world=world_two_releases, cmd="tool install niclas-ahden/joy",
     rules=APP_NOTE + "`tln tool install niclas-ahden/joy`: 2 releases, each a pair. Rule UR1: 4 ingests (2 for each release), newest release first (published_at), in each release the platform before the app. No selector, so every release is sent, as today for a release with one file (R-AD35 step 3: each candidate). The install is 0.35.0.\n")

def world_three_bare(final):
    # 3 bare files in one release: R-DI4 (Design Q727 (3)): no candidate and a warning. The same for `add` and for the tools.
    pg = page([("0.35.0", [PF + ".tar.zst", APP + ".tar.zst", PF34 + ".tar.zst"])])
    return pg, [], ""

def world_pair_add(final):
    pg = page([("0.35.0", [PF + ".tar.zst", APP + ".tar.zst"])])
    return pg, [], ""

spec("ur7-three-bare-files", base="n1-short-name", world=world_three_bare, cmd="tool install niclas-ahden/joy",
     rules=APP_NOTE + "`tln tool install niclas-ahden/joy`: the only release has THREE bare files. Guard (green before the slice, Design Q727 (3), R-DI4): no candidate, the warning of R-DI4 names the 3 files, no ingest, exit 2 with the text of `FullName.no_candidate`. Rule UR3: the slice does not send a release with 3 or more bare files.\n",
     guard=True)
spec("ur8-add-pair", base="ad35-add-ingest-429", world=world_pair_add, cmd="add niclas-ahden/joy --no-check --dry-run --file p1/main.roc",
     rules=APP_NOTE + "`tln add niclas-ahden/joy --dry-run`: the only release is a pair (a bare platform and a bare app). Guard (green before the slice) for the question Q-318-3 of the slice file: `add` is NOT changed by slice 318. R-DI4 gives no candidate for 2 bare files: the warning, no ingest, exit 2 with the text of `FullName.no_candidate`. If the human decides that `add` sends a pair too (Q-318-3 answer B), this case changes.\n",
     guard=True)

def analog_all():
    shutil.rmtree(os.path.dirname(ANALOG), ignore_errors=True)
    for cid, s in SPECS.items():
        if s.get("guard"):
            continue
        pg, posts, ans = s["world"](False)
        setup(os.path.join(ANALOG, cid), s["base"], s["cmd"], s["rules"], pg, posts, ans, False)
    print("analog cases:", len([1 for s in SPECS.values() if not s.get("guard")]))

def final_all():
    for cid, s in SPECS.items():
        dst = os.path.join(CASES, cid)
        apg, aposts, aans = s["world"](False)
        pg, posts, ans = s["world"](True)
        if s.get("guard"):
            setup(dst, s["base"], s["cmd"], s["rules"], pg, posts, ans, True)
            continue
        src = os.path.join(ANALOG, cid)
        if not os.path.isdir(os.path.join(src, "expect")):
            sys.exit(f"{cid}: the analog is not baked")
        setup(dst, s["base"], s["cmd"], s["rules"], pg, posts, ans, True)
        shutil.copytree(os.path.join(src, "expect"), os.path.join(dst, "expect"))
        for dp, dn, fn in os.walk(os.path.join(dst, "expect")):
            for f in fn:
                p = os.path.join(dp, f)
                t = open(p).read()
                t = t.replace(apg, pg).replace(aans, ans)
                for h in (APP, APP34):
                    t = t.replace("joy-" + h + ".tar.zst", h + ".tar.zst")
                if cid in ("ur3-pair-full-name",) and f == "calls.log":
                    # the second ingest: the platform, first (the order of the assets)
                    blk = lambda url: "http_send POST http://127.0.0.1:9/v1/releases timeout=20\n  User-Agent: tln/<tln-version>\n  Content-Type: application/json\n  <body> {\"url\":\"%s\"}\n" % url
                    app_url = f"https://github.com/{J}/releases/download/0.35.0/{APP}.tar.zst"
                    pf_url = f"https://github.com/{J}/releases/download/0.35.0/{PF}.tar.zst"
                    assert blk(app_url) in t, "the analog POST block is not in calls.log"
                    t = t.replace(blk(app_url), blk(pf_url) + blk(app_url))
                    # 2 ingests: the largest bookmark is the one of the second
                    t = t.replace("Talon-Bookmark: " + BOOK[0], "Talon-Bookmark: " + BOOK[1])
                open(p, "w").write(t)
    print("final cases:", len(SPECS))

if __name__ == "__main__":
    {"analog": analog_all, "final": final_all}[sys.argv[1]]()
