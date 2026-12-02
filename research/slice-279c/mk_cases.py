#!/usr/bin/env python3
"""Slice 279c (test agent): the given and fx files of the L2 cases of tool install, x, init and the failed multi-package publish.
Run from the repo root: python3 -I research/slice-279c/mk_cases.py [bare]. With `bare`, tool, x and init run the bare form of the command on a release whose
package asset has no prefix (the base of the expected files, made with UPDATE=1 on the code of today); with no word, the real commands (slice file, section 9g)."""
import json
import os
import shutil
import sys

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
BARE = len(sys.argv) > 1 and sys.argv[1] == "bare"
EH = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"  # the hash of the prefixed package `engine-<EH>`
PFX = "engine-"


def put(case, rel, text):
    path = os.path.join(CASES, case, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def cp(src_case, case, rel):
    dst = os.path.join(CASES, case, rel)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(os.path.join(CASES, src_case, rel), dst)


def dump(x):
    return json.dumps(x, separators=(",", ":"))


def release(owner, repo, tag, published, asset):
    url = f"https://github.com/{owner}/{repo}/releases/download/{tag}/{asset}"
    return [{"tag_name": tag, "draft": False, "prerelease": False, "published_at": published, "assets": [{"name": asset, "size": 1048576, "browser_download_url": url}]}]


asset = f"{EH}.tar.zst" if BARE else f"{PFX}{EH}.tar.zst"
name = "acme/qux" if BARE else "acme/qux/engine"
UNB = lambda h, src: f"unbundle {h}.tar.zst\t0\t-\t-\tdir:{{cwd}}/{h};copy:{{cwd}}/{h}/main.roc={{w}}/fx/src/{src}\n"
PLATFORM = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"
JOBS = ("# R-DA3 the download, R-FE2 `roc unbundle`, R-HF5 the extract, R-HF2 the chmod, R-GC10 the compat check. The first rule whose needle is in the arguments answers.\n"
        + UNB(EH, "qux-2.0.0.src") + UNB(PLATFORM, "platform-basic-cli.src") + "curl --fail\t0\t-\t-\tfile:{out}\n")

# ---- tool/pc11-tool-prefixed: `tln tool install acme/qux/engine` (Q279b-5 (A), R-SC8) ----
C = "tool/pc11-tool-prefixed"
T = "tool/ti1-install"
cp(T, C, "entry")
cp(T, C, "fx/env")
cp(T, C, "fx/programs")
cp(T, C, "fx/src/qux-2.0.0.src")
cp(T, C, "fx/src/platform-basic-cli.src")
cp(T, C, "given/home/.cache/roc/toolchains/nightly-2026-10-14-38a3029/.talon.json")
cp(T, C, "given/home/.config/talon/config.toml")
put(C, "fx/commands", f"tool install {name}\n")
put(C, "fx/jobs", JOBS)
put(C, "fx/probes", "# One row for each build, in order (the build probes of the case).\n0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}\n")
put(C, "fx/http/api.github.com/repos/acme/qux/releases%3Fper_page=100", dump(release("acme", "qux", "2.0.0", "2026-08-01T12:00:00Z", asset)) + "\n")
put(C, "rules",
    "Slice 279c (Q279b-5 (A), Design Q664 (4)). R-SC8 R-SC3 R-ID3 R-ID5 R-DI4 R-DI5 R-T1 R-T2 R-T4 R-T28 R-ST15 R-FE2 R-FE3 R-DA4 R-LY2 (template tool/ti1-install, direct): `tln tool install acme/qux/engine`.\n"
    "The release 2.0.0 of acme/qux has one package asset, `engine-<E>.tar.zst`, an app (`fx/src/qux-2.0.0.src`). The name `acme/qux/engine` is a full name in the scope Tool (R-SC8). It reads the release list of the repo\n"
    "`acme/qux` (R-DI2) and keeps the candidates of its own name (a prefixed name keeps its own package, as `add`, Q279-5). The key of `tools.json` and the binary name are the last part of the name\n"
    "(`ToolInstall.key`): `engine`. The entry has `name` `acme/qux/engine` and the URL `.../2.0.0/engine-<E>.tar.zst`. The download names the hash only for the file and the cache dir (R-ID5): `<E>.tar.zst`, `roc unbundle <E>.tar.zst`.\n"
    "The result line names the package by its full name: `installed engine 2.0.0 (acme/qux/engine)`.\n"
    "Red before 279c: `Ref.parse` refuses the name (`is not a package name`, exit 2).\n")

# ---- x/pc12-x-prefixed: `tln x acme/qux/engine -- a` ----
C = "x/pc12-x-prefixed"
X = "x/x1-run"
cp(X, C, "entry")
cp(X, C, "fx/env")
cp(X, C, "fx/gitdirs")
cp(X, C, "fx/programs")
cp(X, C, "fx/src/platform-basic-cli.src")
cp(T, C, "fx/src/qux-2.0.0.src")
cp(X, C, "given/home/.cache/roc/toolchains/nightly-2026-10-14-38a3029/.talon.json")
cp(X, C, "given/home/.config/talon/config.toml")
put(C, "fx/commands", f"x {name} -- a\n")
put(C, "fx/exec", ("qux" if BARE else "engine") + " a\t3\n")
put(C, "fx/jobs", JOBS)
put(C, "fx/probes", "# One row for each build, in order (the build probes of the case).\n0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}\n")
put(C, "fx/http/api.github.com/repos/acme/qux/releases%3Fper_page=100", dump(release("acme", "qux", "2.0.0", "2026-08-01T12:00:00Z", asset)) + "\n")
put(C, "rules",
    "Slice 279c (Q279b-5 (A), Design Q664 (4)). R-SC8 R-SC4 R-ID3 R-ID5 R-X1 R-X2 R-X3 R-X4 R-B9 R-DI4 (template x/x1-run, run 1, direct): `tln x acme/qux/engine -- a`.\n"
    "The release 2.0.0 of acme/qux has one package asset, `engine-<E>.tar.zst`, an app. The name is a full name in the scope X (R-SC8), read as `tool install` reads it (pc11): the release list of `acme/qux`, the candidates\n"
    "of the name `acme/qux/engine`. No cache entry matches: the app is built, the entry `talon/x/<digest>/` has the binary `engine` (the last part of the name) and the manifest, whose `name` is `acme/qux/engine`.\n"
    "The digest is the sha256 of `acme/qux/engine\\n<E>\\n<hashes>\\n<nightly>\\n<target>\\n` (`XCache.digest`; the bundle hash is the hash only, R-ID5). The app runs with `a`: exit code 3 (`fx/exec`).\n"
    "Red before 279c: `Ref.parse` refuses the name (`is not a package name`, exit 2).\n")

# ---- init/pc13-platform-prefixed: `tln init --platform acme/mpf/engine` (Q279b-4 (A), R-IN1) ----
C = "init/pc13-platform-prefixed"
I = os.path.join(CASES, "init/it2-platform")
dst = os.path.join(CASES, C)
if os.path.exists(dst):
    for entry in os.listdir(dst):
        if entry != "expect":  # the expected files stay
            shutil.rmtree(os.path.join(dst, entry)) if os.path.isdir(os.path.join(dst, entry)) else os.remove(os.path.join(dst, entry))
shutil.copytree(I, dst, ignore=shutil.ignore_patterns("expect"), dirs_exist_ok=True)
for d in os.listdir(os.path.join(dst, "given")):
    if d != "home2":
        shutil.rmtree(os.path.join(dst, "given", d))
for r in ("cnst", "mov", "web", "wpf"):
    shutil.rmtree(os.path.join(dst, "fx/http/api.github.com/repos/acme", r))
shutil.rmtree(os.path.join(dst, "fx/http/api.github.com/repos/roc-lang/basic-cli"))
MPF = "2U9LEQSTc2dyx3AKV5sBMbQ7873QE5sjM4TKstpWqYrC"
mpf_asset = f"{MPF}.tar.zst" if BARE else f"{PFX}{MPF}.tar.zst"
put(C, "fx/commands", "cwd:t2 env:HOME={w}/home2 init --platform " + ("acme/mpf" if BARE else "acme/mpf/engine") + "\n")
put(C, "fx/http/api.github.com/repos/acme/mpf/releases%3Fper_page=100", dump(release("acme", "mpf", "0.1.0", "2026-07-01T12:00:00Z", mpf_asset)) + "\n")
put(C, "rules",
    "Slice 279c (Q279b-4 (A), Design Q664 (4)). R-IN1 R-IN8 R-SC8 R-SC7 R-ID3 R-ID5 R-DI4 R-FE4 R-TG1 R-SM2 (template init/it2-platform, run 2 alone, direct): `tln init --platform acme/mpf/engine`.\n"
    "The release 0.1.0 of acme/mpf has one package asset, `engine-<E>.tar.zst`, a platform (the old form `requires {} { main! : () => {} }`, wasm32 and x64musl). The package cache of `home2` has it by its hash `<E>` (R-ID5: no prefix in the dir).\n"
    "`--platform` takes the name as `add` reads a full name (R-IN1, Q560): `owner/repo/<shown>` is the prefixed package of the repo `acme/mpf`. The release list is the one of the repo `acme/mpf`, and the start release is the newest of the\n"
    "package `acme/mpf/engine` (a prefixed name keeps its own candidates, Q279-5). `main.roc` is the stub app of run 2 of it2 (`main! = || crash \"write the app\"`), and its `pf` entry is the URL `.../0.1.0/engine-<E>.tar.zst`.\n"
    "Red before 279c: `Init.start_url!` (Init.roc:193) refuses the name: `is not a platform name: use owner/repo`, exit 2.\n")

# ---- publish/pc10*: a later package fails, and the success output of 2 packages ----
P = "publish/pf6-multi-package"
for C, cmd, note in (
    ("publish/pc10-second-fails", "publish", "text"),
    ("publish/pc10b-second-fails-json", "publish --json", "json"),
    ("publish/pc10c-two-packages-json", "publish --json", "ok"),
):
    for dp, dirs, files in os.walk(os.path.join(CASES, P)):
        rel = os.path.relpath(dp, os.path.join(CASES, P))
        if rel.split(os.sep)[0] == "expect":
            continue
        for fn in files:
            cp(P, C, os.path.normpath(os.path.join(rel, fn)))
    put(C, "fx/commands", cmd + "\n")
    if note != "ok":
        # the second POST (the bare package) is refused: exit 20, as publish/pu9-refused
        cp("publish/pu9-refused", C, "fx/http/127.0.0.1%3A9/v1/releases.POST.meta")
        shutil.copyfile(os.path.join(CASES, "publish/pu9-refused/fx/http/127.0.0.1%3A9/v1/releases.POST"), os.path.join(CASES, C, "fx/http/127.0.0.1%3A9/v1/releases.POST.2"))
        shutil.copyfile(os.path.join(CASES, "publish/pu9-refused/fx/http/127.0.0.1%3A9/v1/releases.POST.meta"), os.path.join(CASES, C, "fx/http/127.0.0.1%3A9/v1/releases.POST.2.meta"))
        shutil.copyfile(os.path.join(CASES, P, "fx/http/127.0.0.1%3A9/v1/releases.POST.meta"), os.path.join(CASES, C, "fx/http/127.0.0.1%3A9/v1/releases.POST.meta"))
for C, text in (
    ("publish/pc10-second-fails",
     "Slice 279c (decision 3, Design R-PUB2). R-PUB2 R-AP75 R-TP2 R-E6 R-EC2 R-OUT2 Q279-8: as publish/pf6-multi-package (2 packages in asset order: `engine-<E>`, then the bare one, one token), and the POST of the second package is refused\n"
     "(422 `label-conflict`, as publish/pu9-refused). The first package is published already (a publish cannot be undone). Text: stdout has the result line of the first package (`published acme/json/engine 2.1.0: ...`), stderr has the notes\n"
     "of both checks and the error line of the second, exit 20. The second package has no line. A guard: the text is green with the code of 279b (the lines of the earlier packages come before the failure).\n"),
    ("publish/pc10b-second-fails-json",
     "Slice 279c (decision 3, Design R-PUB2, TW24 proposal). R-PUB2 R-J1 R-J3 R-J4 R-J5 R-E6 R-OUT2 Q279-8: the case of pc10-second-fails with `--json`. stdout is one envelope: `ok` false, `data` null (R-J4), `error` with `kind` `rejected`, `code` 20, the `message`,\n"
     "and `details` (the `status` and `type` of the refusal, then `published`): the array of the packages that are published already, in asset order, each the object of one package in `data.publish` of a success (`repository`, `tag`, `hash`, `created`, `facts`). Here: one object (the engine package).\n"
     "stderr is the human text (R-J2) and has the notes and the error line. A failure of the first package has no `details.published` (nothing is published: `error.details` as before).\n"
     "Red before 279c: the envelope has no `details`.\n"),
    ("publish/pc10c-two-packages-json",
     "Slice 279c (decision 3, TW24 proposal). R-PUB2 R-J1 R-J3 R-OUT2 Q279-8: the case of pf6-multi-package with `--json`, both packages published. `data.publish` is an array of 2 objects in asset order (the TW24 proposal of 279b round 2 `Publish.data_all`):\n"
     "`{\"repository\",\"tag\",\"hash\",\"created\",\"facts\"}` for each. It fixes the element that `error.details.published` (pc10b) reuses. A guard: green with the code of 279b.\n"),
):
    put(C, "rules", text)
print("ok", "bare" if BARE else "real")
