#!/usr/bin/env python3
"""Slice 329b (docs/slices/329-version-in-prefix.md, Design Q735): makes the L2 cases of the CLI part.

World: the repository lukewilliamboswell/roc-native-windows. Each release X.Y.Z has a platform `roc-native-windows-X_Y_Z-<P>.tar.zst` and an app `windows-X_Y_Z-<A>.tar.zst`
(the file prefix holds the version, slice 329 section 1). Releases 0.1.0, 0.1.1, 0.1.2, 0.2.0. The hashes are fixture hashes (real base58 texts of 32 bytes).
Method (as slice 317, research/slice-317-gen/gen.py): each case has an ANALOG world that today's code handles: the same files, but with the STABLE file names
(`roc-native-windows-<P>.tar.zst`, `windows-<A>.tar.zst`). A stable name gives the same index group, name and log leaf as the raw name gives after 329b (V2, V3).
  gen.py analog   writes the analog cases into <root>/.tmp/analog329/<area>/<id> (then: CASES=.tmp/analog329 UPDATE=1 tests/commands/run.sh <id>, and node tests/tools/mk-log.mjs <analog case> for the registry cases).
  gen.py final    copies each baked analog case into tests/commands/cases/<area>/<id> and puts the RAW file names back into every text file (fx, given, expect): the header values, the
                  GitHub list, the row urls, the download lines and the written URLs. A stable group form (`.../{v}/roc-native-windows-`) has no hash after it, so it does not change.
                  The audit case gets one more row in the final answer (the old raw row of log 883 style, yanked by the operator, before the stable rows).
Usage: gen.py analog|final   (run from the repo root)
"""
import json, os, shutil, sys

ROOT = os.getcwd()
ANALOG = os.path.join(ROOT, ".tmp/analog329")
FINAL = os.path.join(ROOT, "tests/commands/cases")
OWNER, REPO = "lukewilliamboswell", "roc-native-windows"
BASE = f"https://github.com/{OWNER}/{REPO}/releases/download"
FORM = f"github.com/{OWNER}/{REPO}/releases/download/{{v}}/"
PF, APP = "roc-native-windows-", "windows-"
NIGHTLY = "nightly-2026-10-14-38a3029"

# (version, published, platform hash, app hash, log index of the platform row)
RELEASES = [
    ("0.1.0", "2026-08-01T10:00:00Z", 1785578400000, "3CjxCHLyKRMyh9nKodyVQYJcsttYAyPLjYTpoH2fnZtA", "8FNd42oEnQP2CUSB4YWEqcsHBwCq8z26bL1Xk3PwDQ8f", 1),
    ("0.1.1", "2026-09-01T10:00:00Z", 1788256800000, "CPn9GfheMVLVbuEhuXk81TvvfeswKFFB4cAYUuvg57p2", "EUQ59oYxaBxvFpFSYhbkNUcMgDyiuG8TvXSTXttvA9jc", 3),
    ("0.1.2", "2026-10-01T10:00:00Z", 1790848800000, "895yiekWBru1NBsyGpzBzHzqjLdBGbe5MkhtZ4325wWw", "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU", 5),
    ("0.2.0", "2026-10-05T10:00:00Z", 1791194400000, "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA", "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y", 7),
]
H = {r[0]: r for r in RELEASES}
PLATFORM_ROC = 'platform "windows"\n\trequires {\n\t\tmain! : () => {}\n\t}\n\texposes [Std]\n\tpackages {}\n\tprovides { "roc_main": main_for_host! }\n'

def us(v):
    return v.replace(".", "_")

def stable_file(prefix, h):
    return f"{prefix}{h}.tar.zst"

def to_raw(text):
    # Each hash is the hash of one asset: put the version segment back between its prefix and its hash.
    for v, _, _, p, a, _ in RELEASES:
        text = text.replace(f"{PF}{p}", f"{PF}{us(v)}-{p}").replace(f"{APP}{a}", f"{APP}{us(v)}-{a}")
    return text

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)

def url(v, prefix, h):
    return f"{BASE}/{v}/{stable_file(prefix, h)}"

def common_fx(d, direct):
    # The registry cases: the test key of tests/tools/mk-log.mjs (its default seed; mk-log prints this line).
    env = "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\n" + ("TALON_REGISTRY=direct\n" if direct else "TALON_LOG_KEY=127.0.0.1:9/log+56ce7b6e+AVe39KgFjJZCyKJq5RMF6DDELMicWhqw/y2J3GSpbE2P\n")
    write(f"{d}/fx/env", env)
    write(f"{d}/fx/gitdirs", ".\n")
    write(f"{d}/fx/programs", "roc\ncurl\n")
    write(f"{d}/fx/path-roc", "# slice 022b: a tln of 5000 bytes and a roc of 1000 bytes. The sizes differ, so no file is hashed.\nexe /fake/bin/tln 5000 1700000000\nfile /fake/bin/roc 1000 1700000000\n")
    write(f"{d}/entry", "commands\n")

def jobs(d, hashes):
    lines = [f"version\t0\tRoc compiler version {NIGHTLY}\t-\t-"]
    for h in hashes:
        lines.append(f"unbundle {h}.tar.zst\t0\t-\t-\tdir:{{cwd}}/{h};copy:{{cwd}}/{h}/main.roc={{w}}/fx/pkgs/platform.roc")
        lines.append(f"{h}.0123456789abcdef.tmp/{h}.tar.zst\t0\t-\t-\tfile:{{out}}")
    write(f"{d}/fx/jobs", "\n".join(lines) + "\n")
    write(f"{d}/fx/pkgs/platform.roc", PLATFORM_ROC)

def github_list():
    rels = []
    for v, pub, _, p, a, _ in reversed(RELEASES):
        assets = [{"name": stable_file(PF, p), "size": 1000, "browser_download_url": url(v, PF, p)},
                  {"name": stable_file(APP, a), "size": 1000, "browser_download_url": url(v, APP, a)},
                  {"name": "windows.zip", "size": 1000, "browser_download_url": f"{BASE}/{v}/windows.zip"}]
        rels.append({"tag_name": v, "draft": False, "prerelease": False, "published_at": pub, "assets": assets})
    return json.dumps(rels, separators=(",", ":"))

def header(pf_url, extra=""):
    return f'app [main!] {{\n\tpf: platform "{pf_url}",\n\troc: "{NIGHTLY}",\n{extra}}}\n\nmain! = |_args| Ok({{}})\n'

def row(v, prefix, h, log_index, published, group=None, yanked=False, reason=None):
    return {"log_index": log_index, "hash": h, "group": group or f"{FORM}{prefix}", "series": "0." + v.split(".")[1], "version": v,
            "url": url(v, prefix, h), "tag": v, "roc_version": None, "repo": f"{OWNER}/{REPO}", "published_at": published,
            "yanked": yanked, "yank_reason": reason, "withdrawn": None, "provenance": ["ingest"]}

def rows(offset=0):
    out = []
    for v, _, ms, p, a, li in RELEASES:
        out.append(row(v, PF, p, li + offset, ms))
        out.append(row(v, APP, a, li + 1 + offset, ms))
    return out

def artifacts():
    out = []
    for v, _, _, p, a, _ in RELEASES:
        out.append({"hash": p, "kind": "platform", "exposed": [], "platform_hash": None, "roc_pin": None, "size": 1000, "deps": [], "target_names": ["x64musl"]})
        out.append({"hash": a, "kind": "app", "exposed": [], "platform_hash": None, "roc_pin": None, "size": 1000, "deps": [], "target_names": []})
    return out

def answer(release_rows):
    return json.dumps({"artifacts": artifacts(), "releases": release_rows, "epochs": [], "runs": [], "nearest": [], "hints": [], "log_size": 50, "unknown": [],
                       "checked": [{"name": f"{OWNER}/{REPO}", "checked_at": 1792065600000, "stale": False}],
                       "repos": [{"name": f"{OWNER}/{REPO}", "state": "active", "successor": None, "state_at": 1700000000000}]}, separators=(",", ":"))

HOST = "fx/http/127.0.0.1%3A9"
CLOSURE_META = "status 200\nheader Content-Type: application/json\nheader Cache-Control: no-store\nrequire content-type: application/json\nrequire-none authorization\n"

def registry_fx(d, release_rows):
    write(f"{d}/given/home/.config/talon/config.toml", 'registry = "http://127.0.0.1:9"\n')
    write(f"{d}/{HOST}/v1/closure.POST", answer(release_rows))
    write(f"{d}/{HOST}/v1/closure.POST.meta", CLOSURE_META)
    write(f"{d}/given/home/.cache/roc/talon/index/github/{OWNER}/{REPO}/repo.json", json.dumps({"id": 7, "full_name": f"{OWNER}/{REPO}", "private": False, "fork": False}, separators=(",", ":")))
    write(f"{d}/{HOST}/v1/packages/{OWNER}/{REPO}/releases", json.dumps({"releases": release_rows, "checked": None, "repos": []}, separators=(",", ":")))
    write(f"{d}/{HOST}/v1/packages/{OWNER}/{REPO}/releases.meta", 'status 200\nheader Content-Type: application/json\nheader ETag: "r1"\nheader Cache-Control: max-age=60\nrequire-none authorization\nrequire-none cache-control\n')

def mk_log(d):
    leaves = {}
    for r in rows():
        leaves[str(r["log_index"])] = f'{r["group"]} {r["version"]} {r["hash"]} {r["published_at"]}'
    write(f"{d}/mk-log.json", json.dumps({"host": "127.0.0.1:9", "leaves": leaves, "serve": [{"file": "checkpoint", "size": 9}]}, indent=1) + "\n")

def given_pkg(d, h):
    write(f"{d}/given/home/.cache/roc/packages/{h}/main.roc", PLATFORM_ROC)

CASES = {}

def case(area, cid):
    def reg(fn):
        CASES[(area, cid)] = fn
        return fn
    return reg

@case("add", "q735-add-version-prefix-direct")
def add_direct(d):
    common_fx(d, True)
    write(f"{d}/fx/commands", f"add --platform {OWNER}/{REPO}/native-windows --no-check --file p1/main.roc\n")
    write(f"{d}/fx/http/api.github.com/repos/{OWNER}/{REPO}/releases%3Fper_page=100", github_list())
    jobs(d, [H["0.2.0"][3]])
    write(f"{d}/given/project/p1/main.roc", 'app [main!] {\n\tpf: platform "./pf/main.roc",\n}\n\nmain! = |_args| Ok({})\n')
    write(f"{d}/given/project/p1/pf/main.roc", PLATFORM_ROC.replace('"windows"', '"mine"'))

@case("update", "q735-update-direct")
def update_direct(d):
    common_fx(d, True)
    write(f"{d}/fx/commands", "outdated --file u1/main.roc\nupgrade pf --no-check --dry-run --file u1/main.roc\nupdate --no-check --file u1/main.roc\n")
    write(f"{d}/fx/http/api.github.com/repos/{OWNER}/{REPO}/releases%3Fper_page=100", github_list())
    jobs(d, [H[v][3] for v in ("0.1.1", "0.1.2", "0.2.0")])
    given_pkg(d, H["0.1.0"][3])
    write(f"{d}/given/project/u1/main.roc", header(url("0.1.0", PF, H["0.1.0"][3])))

@case("add", "q735-add-version-prefix")
def add_registry(d):
    common_fx(d, False)
    registry_fx(d, rows())
    mk_log(d)
    write(f"{d}/fx/commands", f"add --platform {OWNER}/{REPO}/native-windows --no-check --file p1/main.roc\n")
    write(f"{d}/given/project/p1/main.roc", header(url("0.1.0", PF, H["0.1.0"][3])))
    given_pkg(d, H["0.1.0"][3])

@case("update", "q735-update-across-spellings")
def update_registry(d):
    common_fx(d, False)
    registry_fx(d, rows())
    mk_log(d)
    write(f"{d}/fx/commands", "outdated --file u1/main.roc\nupgrade pf --no-check --dry-run --file u1/main.roc\nupdate --no-check --file u1/main.roc\n")
    write(f"{d}/given/project/u1/main.roc", header(url("0.1.0", PF, H["0.1.0"][3])))
    given_pkg(d, H["0.1.0"][3])

@case("audit", "q735-old-group-yanked")
def audit_registry(d):
    common_fx(d, False)
    registry_fx(d, rows(10))
    write(f"{d}/fx/commands", "audit --file p1/main.roc\naudit --json --file p1/main.roc\n")
    write(f"{d}/given/project/p1/main.roc", header(url("0.1.2", PF, H["0.1.2"][3])))
    given_pkg(d, H["0.1.2"][3])

YANK_REASON = f"regrouped: the file prefix holds the version; the release is now in {FORM}{PF} (Design Q735)"

def final_extra(area, cid, d):
    if (area, cid) == ("audit", "q735-old-group-yanked"):
        v, _, ms, p, _, _ = H["0.1.2"]
        # The old row (log 883 style): the raw group, the same hash and url, yanked by the operator. It is before the stable rows (R-AP53: rising log_index).
        old = row(v, PF, p, 5, ms, group=f"{FORM}{PF}{us(v)}-", yanked=True, reason=YANK_REASON)
        old["url"] = to_raw(old["url"])
        path = f"{d}/{HOST}/v1/closure.POST"
        doc = json.load(open(path))
        doc["releases"] = [old] + doc["releases"]
        write(path, json.dumps(doc, separators=(",", ":")))

def is_text(path):
    try:
        open(path, encoding="utf-8").read()
        return True
    except UnicodeDecodeError:
        return False

def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode == "analog":
        for (area, cid), fn in CASES.items():
            d = os.path.join(ANALOG, area, cid)
            if os.path.exists(d):
                shutil.rmtree(d)
            fn(d)
            print(d)
    elif mode == "final":
        for (area, cid), _ in CASES.items():
            src = os.path.join(ANALOG, area, cid)
            dst = os.path.join(FINAL, area, cid)
            if os.path.exists(dst):
                shutil.rmtree(dst)
            for dp, _, fn in os.walk(src):
                for f in fn:
                    sp = os.path.join(dp, f)
                    tp = os.path.join(dst, os.path.relpath(sp, src))
                    os.makedirs(os.path.dirname(tp), exist_ok=True)
                    if is_text(sp):
                        write(tp, to_raw(open(sp, encoding="utf-8").read()))
                    else:
                        shutil.copy2(sp, tp)
            final_extra(area, cid, dst)
            print(dst)
    else:
        sys.exit("usage: gen.py analog|final")

main()
