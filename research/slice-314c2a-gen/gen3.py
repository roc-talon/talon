#!/usr/bin/env python3
"""Slice 314c2a: the log check of a tool with a derived group (N13), L2 cases of `registry/`. Based on the cases n1 (analog and final) of gen.py.
Steps (repo root): gen.py analog+final must have been run for n1. `gen3.py analog` writes .tmp/analog4/registry/n15-log-derived (the analog world, a real prefix) and the case n16 (no analog: it is green with today's code).
Then bake: CASES=.tmp/analog4 UPDATE=1 tests/commands/run.sh registry/n15 registry/n16.  Then `gen3.py final` writes tests/commands/cases/registry/n15-log-derived and n16-log-other-group.
`node tests/tools/mk-log.mjs <case dir>` makes the log files of the case (fx/http/<host>/log/...), with a throwaway TEST key.
"""
import os, shutil, sys, json, subprocess
ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases/registry")
ANALOG = os.path.join(ROOT, ".tmp/analog4/registry")
sys.path.insert(0, os.path.dirname(__file__))
import gen
APP = gen.APP; J = gen.J; V = gen.V; S = gen.S

def mklog(case_dir, group):
    spec = {"host": "127.0.0.1:9", "leaves": {"2": f"{group} {V} {APP} 1785585600000"}, "serve": [{"file": "checkpoint", "size": 2}]}
    json.dump(spec, open(os.path.join(case_dir, "mk-log.json"), "w"), indent=1)
    out = subprocess.run(["node", "tests/tools/mk-log.mjs", case_dir], capture_output=True, text=True, check=True).stdout.strip()
    env = os.path.join(case_dir, "fx/env")
    t = open(env).read().rstrip("\n")
    open(env, "w").write(t + "\n" + out + "\n")

def analog():
    shutil.rmtree(os.path.dirname(ANALOG), ignore_errors=True)
    # n15: the analog of n1 (the app has the file prefix `joy-`), with a log
    src = os.path.join(gen.ANALOG, "n1-short-name")
    dst = os.path.join(ANALOG, "n15-log-derived")
    shutil.copytree(src, dst)
    shutil.rmtree(os.path.join(dst, "expect"), ignore_errors=True)
    open(os.path.join(dst, "rules"), "w").write(
        "Slice 314c2a (rule N13). R-LV1 R-LV2 R-LV8 R-T10 (the world of registry/n1-short-name, the log of logproof/lp16-tool): `tln tool install niclas-ahden/joy` with a registry and a log key (`TALON_LOG_KEY`, a throwaway test key).\n"
        "The app is in `apps`: its group is `github.com/niclas-ahden/joy/releases/download/{v}/joy-`, its URL has no prefix. The log has the entry of that group (log index 2). The check of the tool accepts the URL with no prefix, because the group is the derived group of the repository of the URL (N13): the install ends with exit 0, as `n1-short-name`, with the log reads of lp16 (one checkpoint, the entry tile and the level 0 tile) between the bundle read and the platform fetch.\n"
        "Red before c2a: no app is read. After the choice, `LogProof.check_release` would give `UrlDiffers` (exit 16) for the URL with no prefix.\n"
        "The expected files are baked from the analog world (the app as the file `joy-<hash>`), where the log check passes with the code of today.\n")
    mklog(dst, f"github.com/{J}/releases/download/{{v}}/joy-")
    # n16: no analog. A bare app row in `releases` (kind app, group of ANOTHER repository, URL of this one).
    dst = os.path.join(ANALOG, "n16-log-other-group")
    shutil.copytree(src, dst)
    shutil.rmtree(os.path.join(dst, "expect"), ignore_errors=True)
    bad = gen.row(J, "", APP, V, "app", 2, True, S)
    bad["group"] = "github.com/someone/joy/releases/download/{v}/joy-"
    gen.write(gen.reg_file(dst, J), gen.body([bad]))
    open(os.path.join(dst, "rules"), "w").write(
        "Slice 314c2a (rule N13, the refusal; a guard). R-LV2 (T2b, `UrlDiffers`): `tln tool install niclas-ahden/joy` with a registry and a log key.\n"
        "`releases` has a bare app row (kind app, so the choice is `Bare`, N14 row 1) whose GROUP is `github.com/someone/joy/releases/download/{v}/joy-`, the derived group of ANOTHER repository, and whose URL is the URL of `niclas-ahden/joy` with no prefix. The log has the entry of that group. N13 accepts a URL with no prefix only for the derived group of the repository of the URL: the check fails with `UrlDiffers`, exit 16, nothing is written.\n"
        "Green before and after c2a (a guard): today the check is strict for every URL. It stays red-proof for a too lax N13.\n")
    mklog(dst, "github.com/someone/joy/releases/download/{v}/joy-")
    print("analog4 written")

def final():
    # n15
    src = os.path.join(ANALOG, "n15-log-derived")
    dst = os.path.join(CASES, "n15-log-derived")
    shutil.rmtree(dst, ignore_errors=True)
    shutil.copytree(src, dst)
    n1 = os.path.join(CASES, "n1-short-name")
    shutil.copy(gen.reg_file(n1, J), gen.reg_file(dst, J))
    old = open(gen.reg_file(src, J)).read()
    new = open(gen.reg_file(dst, J)).read()
    for dp, dn, fn in os.walk(os.path.join(dst, "expect")):
        for f in fn:
            p = os.path.join(dp, f)
            t = open(p).read()
            t = t.replace("+" + old, "+" + new).replace(f"joy-{APP}.tar.zst", f"{APP}.tar.zst")
            open(p, "w").write(t)
    # n16: baked from today's code
    src = os.path.join(ANALOG, "n16-log-other-group")
    dst = os.path.join(CASES, "n16-log-other-group")
    shutil.rmtree(dst, ignore_errors=True)
    shutil.copytree(src, dst)
    print("final written")

if __name__ == "__main__":
    {"analog": analog, "final": final}[sys.argv[1]]()
