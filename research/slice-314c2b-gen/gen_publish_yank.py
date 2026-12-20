#!/usr/bin/env python3
"""Slice 314c2b (docs/slices/314c2b-publish-yank-audit.md): makes the L2 cases of `tln publish` and `tln yank` for an app with no file prefix.

Method: the cases are copies of publish/a313-app-beside-platform and of yank/yk1 with their fixtures changed. The expected files are written by hand from the rules N17 and N18
(the calls of `pc10-second-fails` and `pf6-multi-package` are the model of 2 writes; the second write has no API check). They are NOT baked from the code: today's code fails them.
Only the guards (`n17-package-409`, `n17-prefixed-pair`) are baked with today's code (`UPDATE=1`, one case each) and read by hand.
Usage: gen_publish_yank.py   (run from the repo root)
"""
import sys as _sys
if __name__ == "__main__":
    _sys.exit("gen_publish_yank.py wrote the cases of slice 314c2b, which are committed now (a313-app-beside-platform is deleted). It would write over them. Do not run it; it stays as the record of the method.")

import os, shutil, json

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
A313 = os.path.join(CASES, "publish/a313-app-beside-platform")

APP = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"  # the app (first asset)
PLAT = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"  # the platform (second asset)
OLD = "4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq"  # a hash of another bundle (the old release in the 409 text)
REG = "127.0.0.1%3A9"
OIDC = "127.0.0.1%3A8"
DL = "https://github.com/acme/joy/releases/download/0.35.0/"

def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def r(path):
    return open(path).read()

def row(idx, h, group, bare, prefix="", yanked=False, reason=None, prov="oidc"):
    f = h if bare else prefix + h
    return {"log_index": idx, "hash": h, "group": group, "series": "0.35", "version": "0.35.0", "url": f"{DL}{f}.tar.zst", "tag": "0.35.0", "roc_version": None,
            "repo": "acme/joy", "published_at": 1792065600000, "yanked": yanked, "yank_reason": reason, "withdrawn": None, "provenance": [prov]}

def js(o):
    return json.dumps(o, separators=(",", ":"))

G_PLAIN = "github.com/acme/joy/releases/download/{v}/"
G_APP = "github.com/acme/joy/releases/download/{v}/joy-"

POST_META = lambda status: f"""status {status}
header Content-Type: application/json
header Cache-Control: no-store
require authorization: Bearer jwt1
require user-agent: tln/<tln-version>
require content-type: application/json
require-none talon-contributor
"""

def copy_a313(name):
    dst = os.path.join(CASES, "publish", name)
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.copytree(A313, dst)
    shutil.rmtree(os.path.join(dst, "expect"))
    os.makedirs(os.path.join(dst, "expect"))
    return dst

def fx_reg(dst, f):
    return os.path.join(dst, "fx/http", REG, "v1", f)

# The stderr and the calls of a313 up to the first POST (the platform).
A313_CALLS = r(os.path.join(A313, "expect/calls.log"))
A313_TREE = r(os.path.join(A313, "expect/tree.diff"))
WARN_PLAT = f"warning: no probe facts for {PLAT}: run tln probe --range <bundle file> before tln publish\n"
NOTE = "note: no earlier release of github.com/acme/joy/releases/download/{v}/ before 0.35.0: roc bump did not run\n"
WARN_APP = f"warning: no probe facts for {APP}: run tln probe --range <bundle file> before tln publish\n"

APP_FACTS_AND_POST = f"""db_query $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts_of={APP}
http_send POST http://127.0.0.1:9/v1/releases timeout=20
  User-Agent: tln/<tln-version>
  Content-Type: application/json
  Authorization: Bearer jwt1
  <body> {{"url":"{DL}{APP}.tar.zst"}}
"""

def finish(dst, rules, stdout, stderr, calls, tree=A313_TREE, command=None):
    w(os.path.join(dst, "rules"), rules + "\n")
    if command:
        w(os.path.join(dst, "fx/commands"), command + "\n")
    w(os.path.join(dst, "expect/stdout"), stdout)
    w(os.path.join(dst, "expect/stderr"), stderr)
    w(os.path.join(dst, "expect/calls.log"), calls)
    w(os.path.join(dst, "expect/tree.diff"), tree)
    w(os.path.join(dst, "expect/exit"), "0\n")

PLAT_LINE = f"published acme/joy 0.35.0: {PLAT}, no facts sent\n"
APP_LINE = f"published acme/joy/joy 0.35.0: {APP}, no facts sent\n"

def second_post(dst, status, body):
    w(fx_reg(dst, "releases.POST.2"), body)
    w(fx_reg(dst, "releases.POST.2.meta"), POST_META(status))

# ---------------------------------------------------------------------------------------------------------------- publish
def publish():
    # n17-pair: the pair of a313 (assets: app, platform). 2 writes: the platform first, then the app. One token. No API check for the app.
    d = copy_a313("n17-pair")
    second_post(d, 201, js(row(42, APP, G_APP, True)))
    finish(d, "R-PUB2 R-PUB4 R-DI4 R-OUT2 N17 (slice 314c2b): the pair of publish/a313-app-beside-platform (2 bundles with no prefix, assets in the order app, platform; each bundle is read, in asset order). The registry takes a package URL for each request (R-AP75), so a pair gives 2 writes with ONE token: the PLATFORM first, then the app, whatever the asset order. Each write has its facts read (db_query), so the app has the warning `no probe facts` too. The API check (R-PUB4 item 13) runs for the platform only: the app has no API, and a second run for the same bare group would bump the same file twice (a proposal, question Q-b2). The answer for the app has the derived group `joy-` and the real URL (slice 314c1): the result line names it `acme/joy/joy`. Red now: only the platform is written.",
           f"== publish\n{PLAT_LINE}{APP_LINE}exit 0\n",
           WARN_PLAT + NOTE + WARN_APP,
           A313_CALLS + APP_FACTS_AND_POST)

    # n17-pair-json: the same with --json: `data.publish` has 2 objects, the second names the app.
    d = copy_a313("n17-pair-json")
    second_post(d, 201, js(row(42, APP, G_APP, True)))
    out = js({"schema": 1, "command": "publish", "ok": True, "data": {"publish": [
        {"repository": "acme/joy", "tag": "0.35.0", "hash": PLAT, "created": True, "facts": 0},
        {"repository": "acme/joy/joy", "tag": "0.35.0", "hash": APP, "created": True, "facts": 0}]}, "error": None})
    finish(d, "R-PUB2 R-OUT2 R-OUT4 R-J4 N17 (slice 314c2b): n17-pair with --json. `data.publish` is a list of 2 objects, in the order of the writes (platform, app). The `repository` of the second is the name of the app, `acme/joy/joy`. Red now: one object, not a list.",
           f"== publish --json\n{out}\nexit 0\n",
           WARN_PLAT + NOTE + WARN_APP,
           A313_CALLS + APP_FACTS_AND_POST, command="publish --json")

    # n17-app-alone: one bare asset (the app). `One(url)`: no bundle is read, so the kind is not known to tln. The answer names the app.
    d = copy_a313("n17-app-alone")
    tags = os.path.join(d, "fx/http/api.github.com/repos/acme/joy/releases/tags/0.35.0")
    w(tags, js({"tag_name": "0.35.0", "draft": False, "prerelease": False, "published_at": "2026-10-14T10:00:00Z", "assets": [
        {"name": f"{APP}.tar.zst", "size": 1234, "browser_download_url": f"{DL}{APP}.tar.zst"}]}))
    for p in ["fx/jobs", "fx/pkgs", "fx/programs", "fx/gitdirs", "fx/path-roc"]:
        q = os.path.join(d, p)
        if os.path.isdir(q): shutil.rmtree(q)
        elif os.path.exists(q): os.remove(q)
    w(fx_reg(d, "releases.POST"), js(row(41, APP, G_APP, True)))
    calls = f"""args
env_all
env_all
read_files $HOME/.config/talon/config.toml
http_get https://api.github.com/repos/acme/joy/releases/tags/0.35.0
  User-Agent: tln/<tln-version>
  Authorization: Bearer gh1
db_query $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts_of={APP}
http_get http://127.0.0.1:9/v1/releases?group=github.com%2Facme%2Fjoy%2Freleases%2Fdownload%2F%7Bv%7D%2F
  User-Agent: tln/<tln-version>
  Cache-Control: no-cache
http_send GET http://127.0.0.1:8/token?api-version=2.0&audience=http%3A%2F%2F127.0.0.1%3A9 timeout=20
  Authorization: bearer req1
http_send POST http://127.0.0.1:9/v1/releases timeout=20
  User-Agent: tln/<tln-version>
  Content-Type: application/json
  Authorization: Bearer jwt1
  <body> {{"url":"{DL}{APP}.tar.zst"}}
"""
    finish(d, "R-PUB2 R-OUT2 N17 N10 (slice 314c2b): the release has ONE asset with no prefix, and it is an app. `tln publish` reads no bundle for one asset (J18), so it does not know the kind: it sends the one URL, as today (the API check runs, as for any single write). The registry reads the kind and gives the derived label: the answer has the group `joy-` and the real URL, so the result line names the app `acme/joy/joy`, not `acme/joy`. Red now: the line has `acme/joy`.",
           f"== publish\n{APP_LINE}exit 0\n",
           WARN_APP.replace(APP, APP) + NOTE, calls, tree="")
    # a single write has no bundle in the cache
    w(os.path.join(d, "expect/tree.diff"), "")

    # n17-package-409: a guard. The first write (the platform) is refused with 409: exit 20, nothing is written for the app, no request for it.
    d = copy_a313("n17-package-409")
    w(fx_reg(d, "releases.POST"), js({"type": "/errors/label-conflict", "title": "T", "status": 409, "detail": f"the label github.com/acme/joy/releases/download/{{v}}/ 0.35.0 has the hash {OLD} in the index, not {PLAT}: release a new version"}))
    w(fx_reg(d, "releases.POST.meta"), POST_META(409))
    w(os.path.join(d, "rules"), "R-PUB2 R-AP75 R-E6 R-EC20 N17 (slice 314c2b), a guard: the pair of n17-pair, and the registry refuses the FIRST write (the platform) with 409 `label-conflict`. Nothing is published, so stdout has no result line; the app is NOT written (no facts read, no second POST): a write that follows a failed one would put an app in the index with no package for its release. Exit 20. Green now and after (today only the platform is written). Baked with today's code, read by hand.\n")
    w(os.path.join(d, "fx/commands"), "publish\n")

    # n17-app-409: the platform is written (201), the app is refused (409). The line of the platform stays, the error follows, exit 20.
    d = copy_a313("n17-app-409")
    second_post(d, 409, js({"type": "/errors/label-conflict", "title": "T", "status": 409, "detail": f"the label github.com/acme/joy/releases/download/{{v}}/joy- 0.35.0 has the hash {OLD} in the index, not {APP}: release a new version"}))
    err = f"tln: error[rejected]: the label github.com/acme/joy/releases/download/{{v}}/joy- 0.35.0 has the hash {OLD} in the index, not {APP}: release a new version (/errors/label-conflict). The tag was released again. Release a new version.\n"
    finish(d, "R-PUB2 R-AP75 R-E6 R-EC20 R-OUT2 N17 (slice 314c2b): the pair of n17-pair. The first write (the platform) gives 201 and its result line. The second write (the app) is refused with 409 `label-conflict` (the registry holds another app for the label `joy-`, N6). A publish cannot be undone, so the line of the platform stays, then the error of the app on stderr, exit 20 (as publish/pc10-second-fails for 2 packages). The text of the error is the detail of the registry. Red now: the app is not written, exit 0.",
           f"== publish\n{PLAT_LINE}exit 20\n",
           WARN_PLAT + NOTE + WARN_APP + err,
           A313_CALLS + APP_FACTS_AND_POST)

    # n17-app-409-json: the same with --json: `error.details.published` has the platform.
    d = copy_a313("n17-app-409-json")
    second_post(d, 409, js({"type": "/errors/label-conflict", "title": "T", "status": 409, "detail": f"the label github.com/acme/joy/releases/download/{{v}}/joy- 0.35.0 has the hash {OLD} in the index, not {APP}: release a new version"}))
    msg = f"the label github.com/acme/joy/releases/download/{{v}}/joy- 0.35.0 has the hash {OLD} in the index, not {APP}: release a new version (/errors/label-conflict). The tag was released again. Release a new version."
    out = js({"schema": 1, "command": "publish", "ok": False, "data": None, "error": {"kind": "rejected", "code": 20, "message": msg, "details": {"status": 409, "type": "/errors/label-conflict",
          "published": [{"repository": "acme/joy", "tag": "0.35.0", "hash": PLAT, "created": True, "facts": 0}]}}})
    finish(d, "R-PUB2 R-OUT4 R-J5 R-EC20 N17 (slice 314c2b): n17-app-409 with --json. The failure of the app has `error.details.published`: the object of the platform (P11 of slice 279c, as publish/pc10b-second-fails-json). Red now: exit 0.",
           f"== publish --json\n{out}\nexit 20\n",
           WARN_PLAT + NOTE + WARN_APP + f"tln: error[rejected]: {msg}\n",
           A313_CALLS + APP_FACTS_AND_POST, command="publish --json")

    # n17-rerun: the second run after n17-app-409 is fixed (or after a first run that stopped after the platform): the platform is `published already` (200), the app is new (201). Safe: a write is idempotent (R-PU14).
    d = copy_a313("n17-rerun")
    w(fx_reg(d, "releases.POST"), js(row(41, PLAT, G_PLAIN, True)))
    w(fx_reg(d, "releases.POST.meta"), POST_META(200))
    second_post(d, 201, js(row(42, APP, G_APP, True)))
    finish(d, "R-PUB2 R-AP34 R-PU14 R-OUT2 N17 (slice 314c2b): the run again after a run that wrote the platform and failed on the app (n17-app-409, or a cut connection). The platform is the same label with the same hash: 200, the line `is published already`. The app is new: 201, the line `published`. Exit 0. So the run again is safe, with no flag. Red now: only the platform line.",
           f"== publish\nacme/joy 0.35.0 is published already: {PLAT}, no facts sent\n{APP_LINE}exit 0\n",
           WARN_PLAT + NOTE + WARN_APP,
           A313_CALLS + APP_FACTS_AND_POST)

    # n17-app-also-exists: the first write (the platform) is fine, the app was written before (200 `published already`).
    d = copy_a313("n17-app-exists")
    second_post(d, 200, js(row(42, APP, G_APP, True)))
    finish(d, "R-PUB2 R-PU14 R-OUT2 N17 (slice 314c2b): the app was published before (a run with only the app), the platform is new: 201 for the platform, 200 for the app. The line of the app says `is published already` and names the app `acme/joy/joy`. Red now: only the platform line.",
           f"== publish\n{PLAT_LINE}acme/joy/joy 0.35.0 is published already: {APP}, no facts sent\nexit 0\n",
           WARN_PLAT + NOTE + WARN_APP,
           A313_CALLS + APP_FACTS_AND_POST)

# ---------------------------------------------------------------------------------------------------------------- yank
YK1 = os.path.join(CASES, "yank/yk1-yank-undo")
def yank_case(name, rules, commands, listing, replies, stdout, stderr, calls):
    dst = os.path.join(CASES, "yank", name)
    if os.path.exists(dst):
        shutil.rmtree(dst)
    os.makedirs(os.path.join(dst, "fx/http", REG, "v1/packages/acme/joy"))
    shutil.copy(os.path.join(YK1, "entry"), dst)
    env = r(os.path.join(YK1, "fx/env")).replace("acme/json", "acme/joy")
    w(os.path.join(dst, "fx/env"), env)
    shutil.copytree(os.path.join(YK1, "fx/http", OIDC), os.path.join(dst, "fx/http", OIDC))
    w(os.path.join(dst, "fx/commands"), "\n".join(commands) + "\n")
    meta = r(os.path.join(YK1, "fx/http", REG, "v1/packages/acme/json/releases.meta"))
    for i, body in enumerate(listing):
        suffix = "" if i == 0 else f".{i + 1}"
        w(os.path.join(dst, "fx/http", REG, f"v1/packages/acme/joy/releases{suffix}"), body)
        w(os.path.join(dst, "fx/http", REG, f"v1/packages/acme/joy/releases{suffix}.meta"), meta)
    for (idx, method, n), body in replies.items():
        suffix = "" if n == 1 else f".{n}"
        base = os.path.join(dst, "fx/http", REG, f"v1/releases/{idx}/yank.{method}{suffix}")
        w(base, body)
        ym = r(os.path.join(YK1, "fx/http", REG, f"v1/releases/41/yank.{method}.meta"))
        w(base + ".meta", ym)
    w(os.path.join(dst, "rules"), rules + "\n")
    w(os.path.join(dst, "expect/stdout"), stdout)
    if stderr: w(os.path.join(dst, "expect/stderr"), stderr)
    w(os.path.join(dst, "expect/calls.log"), calls)

def listing(releases, apps):
    d = {"releases": releases}
    if apps: d["apps"] = apps
    d["checked"] = None
    d["repos"] = []
    return js(d)

def put_answer(rw, **kw):
    x = dict(rw); x.update(kw)
    return js({"release": x})

CALLS_HEAD = """args
env_all
env_all
read_files $HOME/.config/talon/config.toml
http_get http://127.0.0.1:9/v1/packages/acme/joy/releases
  User-Agent: tln/<tln-version>
  Cache-Control: no-cache
"""
TOKEN = """http_send GET http://127.0.0.1:8/token?api-version=2.0&audience=http%3A%2F%2F127.0.0.1%3A9 timeout=20
  Authorization: bearer req1
"""
def put_call(idx, body):
    return f"""http_send PUT http://127.0.0.1:9/v1/releases/{idx}/yank timeout=20
  User-Agent: tln/<tln-version>
  Content-Type: application/json
  Authorization: Bearer jwt1
  <body> {body}
"""
def del_call(idx):
    return f"""http_send DELETE http://127.0.0.1:9/v1/releases/{idx}/yank timeout=20
  User-Agent: tln/<tln-version>
  Authorization: Bearer jwt1
"""

def yank():
    pkg = row(41, PLAT, G_PLAIN, True)
    app = row(42, APP, G_APP, True)
    # n18-pair: the pair. Run 1: `yank 0.35.0` yanks the package (a guard for the package: as today). Run 2: `yank --tool 0.35.0 --reason bad-build` yanks the app. Run 3: the same with --json.
    yank_case("n18-pair",
        "R-CM21 R-YK1 R-YK3 R-OUT2 R-OUT4 R-FL12 N18 (slice 314c2b): the release 0.35.0 of acme/joy has a package (log index 41, in `releases`) and an app with no prefix (log index 42, in `apps`, derived group `joy-`). Run 1: `tln yank 0.35.0` yanks the PACKAGE, as today (PUT of 41, the name `acme/joy`): the row of `apps` is not touched. Run 2: `tln yank --tool 0.35.0 --reason bad-build` yanks the APP: PUT of 42, the name in the line is the derived name `acme/joy/joy`. Run 3: the same with --json: `data.name` is `acme/joy/joy`, `log_index` 42. The route is the log index (N18): no new route. Red now: run 1 passes, runs 2 and 3 stop with exit 2 (`--tool` is not a flag of yank).",
        ["yank 0.35.0", "yank --tool 0.35.0 --reason bad-build", "yank --tool 0.35.0 --json"],
        [listing([pkg], [app])],
        {(41, "PUT", 1): put_answer(pkg, yanked=True), (42, "PUT", 1): put_answer(app, yanked=True, yank_reason="bad-build"), (42, "PUT", 2): put_answer(app, yanked=True)},
        "== yank 0.35.0\nyanked acme/joy 0.35.0 (tag 0.35.0)\nexit 0\n"
        "== yank --tool 0.35.0 --reason bad-build\nyanked acme/joy/joy 0.35.0 (tag 0.35.0): bad-build\nexit 0\n"
        "== yank --tool 0.35.0 --json\n" + js({"schema": 1, "command": "yank", "ok": True, "data": {"name": "acme/joy/joy", "tag": "0.35.0", "version": "0.35.0", "log_index": 42, "yanked": True, "reason": None, "changed": True}, "error": None}) + "\nexit 0\n",
        "",
        CALLS_HEAD + TOKEN + put_call(41, "{}") + CALLS_HEAD + TOKEN + put_call(42, '{"reason":"bad-build"}') + CALLS_HEAD + TOKEN + put_call(42, "{}"))

    # n18-app-only: a release with only an app (`releases` has no row of the tag; the answer is 200 with `apps` only, N9). No flag: the app. `--tool` is the same. `--undo` works.
    yank_case("n18-app-only",
        "R-CM21 R-YK1 R-YK3 R-OUT2 N18 N9 (slice 314c2b): the release 0.35.0 of acme/joy has ONLY an app with no prefix (log index 42): the answer of R-AP1 is 200 with `releases` [] and the row in `apps`. Run 1: `tln yank 0.35.0 --reason bad-build` needs no flag: it yanks the app (PUT of 42), the name is `acme/joy/joy`. Run 2: `tln yank --tool 0.35.0 --undo`: the same release with the flag, DELETE of 42, the line `unyanked acme/joy/joy 0.35.0 (tag 0.35.0)`. Red now: run 1 gives `no indexed release for the tag`, run 2 stops at the flag (exit 2).",
        ["yank 0.35.0 --reason bad-build", "yank --tool 0.35.0 --undo"],
        [listing([], [app]), listing([], [dict(app, yanked=True, yank_reason="bad-build")])],
        {(42, "PUT", 1): put_answer(app, yanked=True, yank_reason="bad-build"), (42, "DELETE", 1): put_answer(app)},
        "== yank 0.35.0 --reason bad-build\nyanked acme/joy/joy 0.35.0 (tag 0.35.0): bad-build\nexit 0\n"
        "== yank --tool 0.35.0 --undo\nunyanked acme/joy/joy 0.35.0 (tag 0.35.0)\nexit 0\n",
        "",
        CALLS_HEAD + TOKEN + put_call(42, '{"reason":"bad-build"}') + CALLS_HEAD + TOKEN + del_call(42))

    # n18-tool-no-app: `--tool` on a release that has only a package, with an older registry (no `apps`) or a pair of another tag: exit 2, no token request, no write.
    yank_case("n18-tool-no-app",
        "R-CM21 R-YK3 R-EC2 N18 (slice 314c2b): `tln yank --tool 0.35.0` for a release that has only a package (log index 41, no `apps`: also what an older registry answers). exit 2 (`usage`) with the text P3, after the read of R-AP1 and before the token request: no `Authorization`, no PUT. Run 2: `--tool` with a tag that has no release: the text of `no indexed release` (as yank/yk5-no-release). Run 3 (a guard): `tln yank 0.35.0` for the same package: yanked, as today. Red now: runs 1 and 2 stop at the flag with another text (`flag '--tool' is not for 'yank'`).",
        ["yank --tool 0.35.0", "yank --tool 0.36.0", "yank 0.35.0"],
        [listing([pkg], [])],
        {(41, "PUT", 1): put_answer(pkg, yanked=True)},
        "== yank --tool 0.35.0\nexit 2\n== yank --tool 0.36.0\nexit 2\n== yank 0.35.0\nyanked acme/joy 0.35.0 (tag 0.35.0)\nexit 0\n",
        "tln: error[usage]: acme/joy has no app for the tag 0.35.0: the release has only a package. Run tln yank 0.35.0 with no --tool to yank the package.\n"
        "tln: error[usage]: acme/joy has no indexed release for the tag 0.36.0. Run tln publish for the tag first, or wait until the registry indexes it.\n",
        CALLS_HEAD + CALLS_HEAD + CALLS_HEAD + TOKEN + put_call(41, "{}"))

if __name__ == "__main__":
    publish()
    yank()

def prefixed_pair():
    # n17-prefixed-pair: a guard (N4). 2 bundles with the REAL prefix `engine-`: only the platform is written (slice 313), as today. Baked with today's code, read by hand.
    d = copy_a313("n17-prefixed-pair")
    tags = os.path.join(d, "fx/http/api.github.com/repos/acme/joy/releases/tags/0.35.0")
    w(tags, js({"tag_name": "0.35.0", "draft": False, "prerelease": False, "published_at": "2026-10-14T10:00:00Z", "assets": [
        {"name": f"engine-{APP}.tar.zst", "size": 1234, "browser_download_url": f"{DL}engine-{APP}.tar.zst"},
        {"name": f"engine-{PLAT}.tar.zst", "size": 1234, "browser_download_url": f"{DL}engine-{PLAT}.tar.zst"}]}))
    reg = os.path.join(d, "fx/http", REG, "v1")
    for f in os.listdir(reg):
        if f.startswith("releases%3Fgroup="):
            new = f.replace("%252F", "%252Fengine-") if False else f
    old = [f for f in os.listdir(reg) if f.startswith("releases%3Fgroup=")]
    for f in old:
        os.rename(os.path.join(reg, f), os.path.join(reg, f.replace("%257Bv%257D%252F", "%257Bv%257D%252Fengine-")))
    w(fx_reg(d, "releases.POST"), js(row(41, PLAT, "github.com/acme/joy/releases/download/{v}/engine-", False, "engine-")))
    w(os.path.join(d, "rules"), "R-PUB2 R-DI4 N4 N17 (slice 314c2b), a guard: a pair with a REAL prefix (`engine-<hash>`, 2 bundles, one an app) stays as in slice 313: one write, the platform. The registry gives the app of such a pair no label (N4), so tln must not send it. The result line names the platform `acme/joy/engine`. Green now and after. Baked with today's code, read by hand.\n")

if __name__ == "__main__":
    prefixed_pair()
