#!/usr/bin/env python3
"""Slice 314c2b, the answers Q-b1 (yank of an app with a real prefix) and Q-b4 (an audit ignore item of a derived tool): the new L2 cases.
It writes only NEW case dirs and stops when a dir is there (it never writes over a committed case).
  gen_q.py yank            writes yank/n18-real-prefix-app and yank/n18-real-prefix-app-alone (hand-written expected files)
  gen_q.py audit-analog    writes the ANALOG case (the tool URL has a real prefix) into .tmp/analog2/audit/; the runner bakes it, the expected files are read by hand
  gen_q.py audit-final     writes audit/n9-ignore-derived from the baked analog (the URL has no prefix, the row is in `apps`, the item of run 1 is `acme/fmt@...`)
Run from the repo root."""
import os, sys, json, shutil

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
YK1 = os.path.join(CASES, "yank/yk1-yank-undo")
REG = "127.0.0.1%3A9"; OIDC = "127.0.0.1%3A8"
PLAT = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
APP = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"
DL = "https://github.com/acme/joy/releases/download/0.35.0/"

def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def r(path): return open(path).read()
def js(o): return json.dumps(o, separators=(",", ":"))

def fresh(dst):
    if os.path.exists(dst):
        sys.exit(f"{dst} is there: this generator never writes over a case")

def row(idx, h, group, file, kind):
    d = {"log_index": idx, "hash": h, "group": group, "series": "0.35", "version": "0.35.0", "url": f"{DL}{file}.tar.zst", "tag": "0.35.0", "roc_version": None,
         "repo": "acme/joy", "published_at": 1792065600000, "yanked": False, "yank_reason": None, "withdrawn": None, "provenance": ["oidc"]}
    if kind: d["kind"] = kind
    return d

G_PLAIN = "github.com/acme/joy/releases/download/{v}/"
G_ENG = "github.com/acme/joy/releases/download/{v}/engine-"
HEAD = """args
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
def put(idx, body):
    return f"http_send PUT http://127.0.0.1:9/v1/releases/{idx}/yank timeout=20\n  User-Agent: tln/<tln-version>\n  Content-Type: application/json\n  Authorization: Bearer jwt1\n  <body> {body}\n"
def delete(idx):
    return f"http_send DELETE http://127.0.0.1:9/v1/releases/{idx}/yank timeout=20\n  User-Agent: tln/<tln-version>\n  Authorization: Bearer jwt1\n"

def yank_case(name, rules, commands, releases, replies, stdout, calls):
    dst = os.path.join(CASES, "yank", name)
    fresh(dst)
    shutil.copy2(os.path.join(YK1, "entry"), os.path.join(dst, "entry")) if os.makedirs(dst) is None else None
    w(os.path.join(dst, "fx/env"), r(os.path.join(YK1, "fx/env")).replace("acme/json", "acme/joy"))
    shutil.copytree(os.path.join(YK1, "fx/http", OIDC), os.path.join(dst, "fx/http", OIDC))
    w(os.path.join(dst, "fx/commands"), "\n".join(commands) + "\n")
    base = os.path.join(dst, "fx/http", REG, "v1")
    w(os.path.join(base, "packages/acme/joy/releases"), js({"releases": releases, "checked": None, "repos": []}))
    w(os.path.join(base, "packages/acme/joy/releases.meta"), r(os.path.join(YK1, "fx/http", REG, "v1/packages/acme/json/releases.meta")))
    for (idx, method), body in replies.items():
        p = os.path.join(base, f"releases/{idx}/yank.{method}")
        w(p, js({"release": body}))
        w(p + ".meta", r(os.path.join(YK1, "fx/http", REG, f"v1/releases/41/yank.{method}.meta")))
    w(os.path.join(dst, "rules"), rules + "\n")
    w(os.path.join(dst, "expect/stdout"), stdout)
    w(os.path.join(dst, "expect/calls.log"), calls)

def yank():
    pkg = row(41, PLAT, G_PLAIN, PLAT, "package")
    eng = row(43, APP, G_ENG, "engine-" + APP, "app")
    yank_case("n18-real-prefix-app",
        "R-CM21 R-YK1 R-YK3 R-OUT2 N18 (slice 314c2b, answer Q-b1): the release 0.35.0 of acme/joy has a package (log index 41, kind package) and an app with a REAL prefix (`engine-`, log index 43, kind app): both are in `releases` (the registry puts only a bare app in `apps`). Run 1: `tln yank 0.35.0` yanks the one row that is NOT an app, the package (PUT of 41, the name `acme/joy`). Today: 2 rows, an internal error. Run 2: `tln yank --tool 0.35.0 --reason bad-build`: `apps` has no row, so the one app row of `releases` is yanked (PUT of 43). The name is the name of its group: `acme/joy/engine` (N12). Red now: run 1 is an internal error, run 2 stops at the flag.",
        ["yank 0.35.0", "yank --tool 0.35.0 --reason bad-build"], [pkg, eng],
        {(41, "PUT"): dict(pkg, yanked=True), (43, "PUT"): dict(eng, yanked=True, yank_reason="bad-build")},
        "== yank 0.35.0\nyanked acme/joy 0.35.0 (tag 0.35.0)\nexit 0\n== yank --tool 0.35.0 --reason bad-build\nyanked acme/joy/engine 0.35.0 (tag 0.35.0): bad-build\nexit 0\n",
        HEAD + TOKEN + put(41, "{}") + HEAD + TOKEN + put(43, '{"reason":"bad-build"}'))
    yank_case("n18-real-prefix-app-alone",
        "R-CM21 R-YK1 R-YK3 R-OUT2 N18 (slice 314c2b, answer Q-b1): the release 0.35.0 of acme/joy has ONLY an app with a real prefix (`engine-`, log index 43, kind app, in `releases`). Run 1: `tln yank 0.35.0 --reason old` yanks it with no flag, as today (the name is `acme/joy`: a guard, green now). Run 2: `tln yank --tool 0.35.0 --undo` takes the same row (the app row of `releases`) and removes the yank (DELETE of 43): `unyanked acme/joy/engine 0.35.0 (tag 0.35.0)`. Red now: run 2 stops at the flag (exit 2).",
        ["yank 0.35.0 --reason old", "yank --tool 0.35.0 --undo"], [eng],
        {(43, "PUT"): dict(eng, yanked=True, yank_reason="old"), (43, "DELETE"): eng},
        "== yank 0.35.0 --reason old\nyanked acme/joy 0.35.0 (tag 0.35.0): old\nexit 0\n== yank --tool 0.35.0 --undo\nunyanked acme/joy/engine 0.35.0 (tag 0.35.0)\nexit 0\n",
        HEAD + TOKEN + put(43, '{"reason":"old"}') + HEAD + TOKEN + delete(43))

# ---- audit ----
BASE = os.path.join(CASES, "audit/au1-tool")
ANALOG = os.path.join(ROOT, ".tmp/analog2/audit")
FINAL = os.path.join(CASES, "audit")
FMT = "9ZhQXvAQ3cvrFKyEzGsNcQw24d2x2rPitgwfEBQqA9ws"
NAME = "n9-ignore-derived"
POST = "fx/http/127.0.0.1%3A9/v1/closure.POST"
RULES = ("R-AU1 R-AU9 R-AU10 R-AU11 R-AU3 N9 N15 (slice 314c2b, answer Q-b4): the tool `fmt` is a bare app in `apps` and is yanked (as n9-yanked-app). `[audit] ignore` items by `--ignore`. "
         "Run 1: the item `acme/fmt@1.0.0:yanked` (`owner/repo`, the name of the `ref` of the key) ignores the finding of the derived tool `acme/fmt/fmt`: the note `ignored: <item>`, exit 0. "
         "Run 2: the derived name `acme/fmt/fmt@1.0.0:yanked` does the same. Run 3: an item of another file prefix, `acme/fmt/other@1.0.0:yanked`, does not match: the finding stays (exit 21) and the item is `unused ignore`. "
         "Red now: the tool is `not checked` in all 3 runs (N9: `apps` is not read yet), so no finding and every item is `unused ignore`. After N9 only the item of run 1 needs the new rule (L0 `AppPubTest` tests that rule alone).")
ITEMS_FINAL = ["acme/fmt@1.0.0:yanked", "acme/fmt/fmt@1.0.0:yanked", "acme/fmt/other@1.0.0:yanked"]
ITEMS_ANALOG = ["acme/fmt/fmt@1.0.0:yanked", "acme/fmt/fmt@1.0.0:yanked", "acme/fmt/other@1.0.0:yanked"]

def audit(final):
    dst = os.path.join(FINAL if final else ANALOG, NAME)
    if final: fresh(dst)
    elif os.path.exists(dst): shutil.rmtree(dst)
    shutil.copytree(BASE, dst)
    shutil.rmtree(os.path.join(dst, "expect"))
    items = ITEMS_FINAL if final else ITEMS_ANALOG
    w(os.path.join(dst, "rules"), RULES + "\n")
    w(os.path.join(dst, "fx/commands"), "".join(f"audit --file p6/main.roc --ignore {i}\n" for i in items))
    body = json.load(open(os.path.join(dst, POST)))
    rel = [x for x in body["releases"] if x["hash"] == FMT][0]
    rel["group"] = "github.com/acme/fmt/releases/download/{v}/fmt-"
    if final:
        body["releases"] = [x for x in body["releases"] if x["hash"] != FMT]
        body = {"apps": [rel], **body}
        src = os.path.join(ANALOG, NAME, "expect")
        shutil.copytree(src, os.path.join(dst, "expect"))
        # run 1 of the analog has the item `acme/fmt/fmt@...`: the final has `acme/fmt@...`
        text = r(os.path.join(dst, "expect/stdout"))
        head, _, rest = text.partition("== audit --file p6/main.roc --ignore acme/fmt/fmt@1.0.0:yanked\n")
        run1, sep, rest2 = rest.partition("exit 0\n")
        run1 = run1.replace("acme/fmt/fmt@1.0.0:yanked", "acme/fmt@1.0.0:yanked")
        text = head + "== audit --file p6/main.roc --ignore acme/fmt@1.0.0:yanked\n" + run1 + sep + rest2
        w(os.path.join(dst, "expect/stdout"), text)
    else:
        toml = os.path.join(dst, "given/project/p6/talon.toml")
        t = r(toml).replace(f"/{FMT}.tar.zst", f"/fmt-{FMT}.tar.zst")
        w(toml, t)
        rel["url"] = rel["url"].replace(FMT, "fmt-" + FMT)
    rel["yanked"] = True; rel["yank_reason"] = "bad build"
    w(os.path.join(dst, POST), json.dumps(body, separators=(",", ":")))

if __name__ == "__main__":
    {"yank": yank, "audit-analog": lambda: audit(False), "audit-final": lambda: audit(True)}[sys.argv[1]]()
