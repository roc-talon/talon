#!/usr/bin/env python3
"""Slice 279b (test agent): writes the given and fx files of the new L2 cases (tests/commands/cases). The expect files are written by hand (see the slice file, section 9c).
Run from the repo root: python3 -I research/slice-279b/mk_cases.py. It overwrites only the files that it names."""
import json
import os

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")

# The real hashes of lukewilliamboswell/roc-signals 0.8.0 (research/index-missing/fixtures/rel-signals-0.8.0.json).
BARE = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"
ENGINE = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
SIGNALS = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"
# Made-up 0.7.0 hashes (real base58 texts of 32 bytes, from tests/unit/IndexTest.roc).
BARE7 = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"
ENGINE7 = "J3fdXfd44AGuuqZMdge6UxcjrCJBwHzF2uiQxbu2ZCnr"
PFX = "6ELEWECd4np7xs4pF1M2Acyy9ZXcKsJN36LKrNFDuoBL"
SAT = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"

REL = "https://github.com/lukewilliamboswell/roc-signals/releases/download"
LIST = "fx/http/api.github.com/repos/lukewilliamboswell/roc-signals/releases%3Fper_page=100"
PFX_PLATFORM = 'platform "acme"\n\trequires {} { main! : () => {} }\n\texposes [Std]\n\tpackages {}\n\tprovides [main_for_host!]\n'
PATH_ROC = "# slice 022b: a tln of 5000 bytes and a roc of 1000 bytes. The sizes differ, so no file is hashed.\nexe /fake/bin/tln 5000 1700000000\nfile /fake/bin/roc 1000 1700000000\n"


def put(case, rel, text):
    path = os.path.join(CASES, case, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def release(tag, published, files):
    assets = [{"name": n, "size": 1000, "browser_download_url": f"{REL}/{tag}/{n}"} for n in files]
    return {"tag_name": tag, "draft": False, "prerelease": False, "published_at": published, "html_url": f"https://github.com/lukewilliamboswell/roc-signals/releases/tag/{tag}", "assets": assets}


def releases(*rels):
    return json.dumps(list(rels), separators=(",", ":"))


SIG_080 = release("0.8.0", "2026-10-01T22:32:16Z", [f"engine-{ENGINE}.tar.zst", "environment.mjs", f"{BARE}.tar.zst", f"signals-{SIGNALS}.tar.zst", "signals.roc"])

ADD_ENV = "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nTALON_REGISTRY=direct\n"


def add_case(case, rules, command, rels, jobs_hash, pkg_text):
    put(case, "entry", "commands\n")
    put(case, "rules", rules)
    put(case, "fx/commands", command + "\n")
    put(case, "fx/env", ADD_ENV)
    put(case, "fx/gitdirs", ".\n")
    put(case, "fx/programs", "roc\ncurl\n")
    put(case, "fx/path-roc", PATH_ROC)
    put(case, LIST, releases(*rels))
    put(case, "given/project/p1/main.roc", "package [Lib] {}\n")
    if jobs_hash:
        put(case, "fx/pkgs/pkg.roc", pkg_text)
        put(case, "fx/jobs", "\n".join([
            f"# R-FE2 R-FE3 (slice 279b): the archive is <hash>.tar.zst, with no prefix; roc unbundle makes the dir <hash>.",
            "version\t0\tRoc compiler version nightly-2026-10-14-38a3029\t-\t-",
            f"unbundle {jobs_hash}.tar.zst\t0\t-\t-\tdir:{{cwd}}/{jobs_hash};copy:{{cwd}}/{jobs_hash}/main.roc={{w}}/fx/pkgs/pkg.roc",
            f"{jobs_hash}.0123456789abcdef.tmp/{jobs_hash}.tar.zst\t0\t-\t-\tfile:{{out}}",
        ]) + "\n")
    else:
        put(case, "fx/jobs", "version\t0\tRoc compiler version nightly-2026-10-14-38a3029\t-\t-\n")


add_case(
    "add/pf1-named-prefixed",
    "Slice 279b (L2-B1, L2-B3 naming). R-ID3 R-SC8 R-AD8 R-DI4 R-DI5 R-FE2 R-FE3 R-FE4 R-DA4 Q658 part 2 Q664 Q279-5 Q279-6 Q279-7: ONLINE `tln add lukewilliamboswell/roc-signals/engine` in `direct`.\n"
    "The release 0.8.0 has the assets of the real release: `engine-<E>`, the bare `<B>`, `signals-<S>` and other files. The name `owner/repo/<shown>` selects the `engine-` package (Q279-5).\n"
    "The list call is for `lukewilliamboswell/roc-signals` (owner and repo only). The download URL keeps the prefix; the file is `packages/<E>.<hex>.tmp/<E>.tar.zst` (no prefix: roc refuses\n"
    "`engine-<E>.tar.zst`, research/zero-hash/RESULT.md F2), `roc unbundle <E>.tar.zst`, and the dir is `packages/<E>` (the dir of roc, F1). The default alias is `engine` (Q279-7), the shown\n"
    "name is `lukewilliamboswell/roc-signals/engine` (P5). `--dry-run`: the header is not written. Exit 0.\n"
    "Red before 279b: `lukewilliamboswell/roc-signals/engine` is no GitHub repository name, and the `engine-` asset is no package asset.\n",
    "add lukewilliamboswell/roc-signals/engine --no-check --dry-run --file p1/main.roc",
    [SIG_080],
    ENGINE,
    "package [Engine] {}\n",
)

add_case(
    "add/pf2-bare-of-several",
    "Slice 279b (L2-B3). R-DI6 R-DI4 R-AD8 Q664 (3) Q279-4 (A): ONLINE `tln add lukewilliamboswell/roc-signals` in `direct`. The newest release 0.8.0 has 3 packages with one `published_at`\n"
    "(`engine-<E>` first in the asset list, the bare `<B>`, `signals-<S>`): `add owner/repo` takes the bare package, also when a prefixed asset is first. Download `<B>.tar.zst`, alias `signals`.\n"
    "Red before 279b: none, a guard (the prefixed assets are not candidates before 279b): the rule \"the first asset wins\" would take `engine-`.\n",
    "add lukewilliamboswell/roc-signals --no-check --dry-run --file p1/main.roc",
    [SIG_080],
    BARE,
    "package [Signals] {}\n",
)

add_case(
    "add/pf3-only-prefixed",
    "Slice 279b (L2-B3). R-DI6 R-ID3 R-E1 Q664 (3) Q279-4 (A): ONLINE `tln add lukewilliamboswell/roc-signals` in `direct`. The newest release 0.8.0 has only prefixed packages (`engine-<E>`,\n"
    "`signals-<S>`): exit 2, and the text lists the shown names (P5), in the order of the assets (text P8, a proposal of this slice, TW24). No download, no header write.\n"
    "Red before 279b: the release has no package asset, so `add` says that it finds no release.\n",
    "add lukewilliamboswell/roc-signals --no-check --dry-run --file p1/main.roc",
    [release("0.8.0", "2026-10-01T22:32:16Z", [f"engine-{ENGINE}.tar.zst", "runtime.mjs", f"signals-{SIGNALS}.tar.zst"])],
    None,
    None,
)

# update: each entry moves in its own group (L2-B2).
UPD = "update/pf4-own-group"
put(UPD, "entry", "commands\n")
put(UPD, "rules",
    "Slice 279b (L2-B2). R-DI6 R-H3 R-C9 R-ID2 R-DI5 Q658 part 2 (B6, M6, M8): `tln update` in `direct`. The header holds the bare `base` (roc-signals 0.7.0, `<b7>`) and `engine` (`engine-<e7>` of 0.7.0).\n"
    "The release 0.7.1 (same series) has both packages. Each entry moves in its own group: `base` to the bare `<B>`, `engine` to `engine-<E>`. The written URL of `engine` keeps the prefix `engine-`\n"
    "(the candidate URL), never the bare URL. All packages are in the cache (no download). Not a dry run: tree.diff has the header.\n"
    "Red before 279b: the `engine` entry is foreign (279a), so it does not move.\n")
put(UPD, "fx/commands", "update --no-check --file u1/main.roc\n")
put(UPD, "fx/env", ADD_ENV)
put(UPD, "fx/gitdirs", ".\n")
put(UPD, "fx/programs", "roc\n")
put(UPD, "fx/path-roc", PATH_ROC)
put(UPD, "fx/jobs", "version\t0\tRoc compiler version nightly-2026-10-14-38a3029\t-\t-\n")
put(UPD, LIST, releases(
    release("0.7.1", "2026-10-01T22:32:16Z", [f"engine-{ENGINE}.tar.zst", f"{BARE}.tar.zst"]),
    release("0.7.0", "2026-09-07T10:00:00Z", [f"engine-{ENGINE7}.tar.zst", f"{BARE7}.tar.zst"]),
))
put(UPD, "fx/http/api.github.com/repos/acme/pfx/releases%3Fper_page=100", releases({"tag_name": "0.1.0", "draft": False, "prerelease": False, "published_at": "2026-07-01T12:00:00Z", "assets": [{"name": f"{PFX}.tar.zst", "size": 1000, "browser_download_url": f"https://github.com/acme/pfx/releases/download/0.1.0/{PFX}.tar.zst"}]}))
put(UPD, "given/project/u1/main.roc", "app [main!] {\n"
    f"\tpf: platform \"https://github.com/acme/pfx/releases/download/0.1.0/{PFX}.tar.zst\",\n"
    f"\tbase: \"{REL}/0.7.0/{BARE7}.tar.zst\",\n"
    f"\tengine: \"{REL}/0.7.0/engine-{ENGINE7}.tar.zst\",\n"
    "\troc: \"nightly-2026-10-14-38a3029\",\n}\n\nmain! = |_args| Ok({})\n")
put(UPD, f"given/home/.cache/roc/packages/{PFX}/main.roc", PFX_PLATFORM)
for h in (BARE, ENGINE, BARE7, ENGINE7):
    put(UPD, f"given/home/.cache/roc/packages/{h}/main.roc", "package [Lib] {}\n")

# gc: the keep set has <E> of a prefixed entry (L2-B4).
GC = "gc/pf5-keep-prefixed"
put(GC, "entry", "commands\n")
put(GC, "rules",
    "Slice 279b (L2-B4). R-GC2 R-GC4 R-ID5 Q658 part 2 (B4, M5): `tln cache gc --dry-run`, gc-age 30 days (default), TALON_NOW 2026-10-15. The live project `p1` holds the bare roc-signals 0.8.0\n"
    "platform `<B>`; its header (the real header of 0.8.0, cut to the `engine` entry) names `engine-<E>`. All package dirs are old (fx/mtimes). `packages/<B>` and `packages/<E>` stay (the keep set\n"
    "has `<E>`, never `engine-<E>`); `packages/<b7>` (no project uses it) goes, so the run shows that GC removes an old dir.\n"
    "Red before 279b: the `engine-` URL is foreign (279a), so it names nothing, and `packages/<E>` would go.\n")
put(GC, "fx/commands", "cache gc --dry-run\n")
put(GC, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nTALON_GITHUB_API=https://api.github.com\n")
put(GC, "fx/mtimes", "".join(f"packages/{h}/main.roc 1000000000\n" for h in (BARE, ENGINE, BARE7)))
put(GC, "given/home/.cache/roc/talon/projects.json", '{"format":1,"projects":[{"path":"{w}/project/p1/main.roc","last_use":1791806400}]}')
put(GC, "given/project/p1/main.roc", f"app [main] {{\n\tpf: platform \"{REL}/0.8.0/{BARE}.tar.zst\",\n}}\n\nmain = {{}}\n")
put(GC, f"given/home/.cache/roc/packages/{BARE}/main.roc",
    "platform \"\"\n\trequires {\n\t\t[Store : st] for main : Engine.Program(st)\n\t}\n\texposes [Engine, Web]\n"
    f"\tpackages {{ engine: \"{REL}/0.8.0/engine-{ENGINE}.tar.zst\" }}\n\tprovides {{\n\t\t\"roc_engine_init\": init_for_host,\n\t}}\n")
put(GC, f"given/home/.cache/roc/packages/{ENGINE}/main.roc", "package [Engine] {}\n")
put(GC, f"given/home/.cache/roc/packages/{BARE7}/main.roc", "package [Old] {}\n")

# install: a header entry with a padded hash (P2, Q279-2 (A)); the staged plan research/slice-279a/staged-l2/README.md.
INS = "install/ht2-padded-entry"
put(INS, "entry", "commands\n")
put(INS, "rules",
    "Slice 279a L2-A2, made active in slice 279b (Q279-2 (A), Q664 (2)). R-H4 R-ID5 R-OUT2 Q658 (1) TW24: `tln install --no-check` of a header with the entry `sat` whose hash is padded\n"
    "(`13vAU...`, a leading `1` that roc does not write). The entry is foreign (R-H4): no index call, no download, not changed. One warning P2 (a proposal, TW24) names the roc text `3vAU...`,\n"
    "and the run goes on (no stop): the `pf` entry runs as before. Exit 0.\n"
    "Red now: no warning (279a makes the entry foreign with no text).\n")
put(INS, "fx/commands", "install --no-check --file p1/main.roc\n")
put(INS, "fx/env", ADD_ENV)
put(INS, "fx/gitdirs", ".\n")
put(INS, "fx/programs", "roc\ncurl\n")
put(INS, "fx/path-roc", PATH_ROC)
put(INS, "fx/jobs", "version\t0\tRoc compiler version nightly-2026-10-14-38a3029\t-\t-\n")
put(INS, "fx/http/api.github.com/repos/acme/pfx/releases%3Fper_page=100", releases({"tag_name": "0.1.0", "draft": False, "prerelease": False, "published_at": "2026-07-01T12:00:00Z", "assets": [{"name": f"{PFX}.tar.zst", "size": 1000, "browser_download_url": f"https://github.com/acme/pfx/releases/download/0.1.0/{PFX}.tar.zst"}]}))
put(INS, "given/project/p1/main.roc", "app [main!] {\n"
    f"\tpf: platform \"https://github.com/acme/pfx/releases/download/0.1.0/{PFX}.tar.zst\",\n"
    f"\tsat: \"https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/1{SAT}.tar.zst\",\n"
    "\troc: \"nightly-2026-10-14-38a3029\",\n}\n\nmain! = |_args| Ok({})\n")
put(INS, f"given/home/.cache/roc/packages/{PFX}/main.roc", PFX_PLATFORM)
print("ok")
