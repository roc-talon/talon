#!/usr/bin/env python3
"""Slice 314c2a (docs/slices/314c2-tln.md): makes the L2 registry cases of the slice.

Method (the same as slice 314b and 315): each case has an ANALOG world that today's code handles: the app has a real file prefix (`joy-<hash>.tar.zst`) in `releases`.
`gen.py analog` writes the analog cases into <root>/.tmp/analog/ (a CASES tree). The runner bakes them (`CASES=.tmp/analog UPDATE=1 tests/commands/run.sh`), and the expected files are read by hand.
`gen.py final` copies each baked analog case into tests/commands/cases/registry/ and makes the 3 changes that the slice needs: the registry answer has the app in `apps` (derived group, URL with no prefix),
the URL of the app in the expected files has no prefix, and the cached answer in tree.diff is the new answer. Nothing else changes: the flow of the analog is the flow that the slice wants.
Usage: gen.py analog|final   (run from the repo root)
"""
import os, shutil, sys, json, re

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases/registry")
ANALOG = os.path.join(ROOT, ".tmp/analog/registry")

PF = "BS1t7F2NzCnftJYorVoADdyAoJcBpffWnLwdPWbWDZiy"  # a bare platform of k1 (kind platform, never fetched)
APP = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"  # the app bundle of k1
BARE = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"  # a bare app bundle of k4
ENG = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"  # a package that is never fetched here (another prefixed app row)

def row(repo, prefix, h, version, kind, idx, bare_url, series):
    url_file = h if bare_url else prefix + h
    return {"log_index": idx, "hash": h, "group": f"github.com/{repo}/releases/download/{{v}}/{prefix}", "series": series, "version": version,
            "url": f"https://github.com/{repo}/releases/download/{version}/{url_file}.tar.zst", "tag": version, "roc_version": None, "repo": repo.lower(),
            "published_at": 1785585600000, "yanked": False, "yank_reason": None, "withdrawn": None, "provenance": ["ingest"], "kind": kind}

def body(releases, apps=None):
    d = {"releases": releases}
    if apps:
        d["apps"] = apps
    d["checked"] = None
    d["repos"] = []
    return json.dumps(d, separators=(",", ":"))

def copy_tree(src, dst, repl, path_repl):
    if os.path.exists(dst):
        shutil.rmtree(dst)
    for dp, dn, fn in os.walk(src):
        for f in fn:
            sp = os.path.join(dp, f)
            rel = os.path.relpath(sp, src)
            for a, b in path_repl:
                rel = rel.replace(a, b)
            tp = os.path.join(dst, rel)
            os.makedirs(os.path.dirname(tp), exist_ok=True)
            data = open(sp, "rb").read()
            try:
                t = data.decode()
                for a, b in repl:
                    t = t.replace(a, b)
                open(tp, "w").write(t)
            except UnicodeDecodeError:
                open(tp, "wb").write(data)
            shutil.copymode(sp, tp)

def joy_repl(owner_repo, prefix, key, version="0.35.0"):
    # k1 world (acme/qux, engine-, 2.0.0) into another repository
    return [("acme/qux", owner_repo), ("engine-", prefix), ("engine", key), ('"series":"2"', '"series":"0.35"'), ("2.0.0", version)]

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def reg_file(case_dir, repo):
    return os.path.join(case_dir, "fx/http/127.0.0.1%3A9/v1/packages", repo, "releases")

# case id -> dict
SPECS = {}

def spec(cid, base, repo, prefix, key, cmd, rules, analog_rows, final_releases, final_apps, version="0.35.0", final_extra=None, post=None, rename=True):
    SPECS[cid] = dict(base=base, repo=repo, prefix=prefix, key=key, cmd=cmd, rules=rules, analog_rows=analog_rows, final_releases=final_releases, final_apps=final_apps, version=version, final_extra=final_extra, post=post, rename=rename)

S = "0.35"
V = "0.35.0"
J = "niclas-ahden/joy"

def joy_rows(bare_url, with_pf=True):
    rows = []
    if with_pf:
        rows.append(row(J, "", PF, V, "platform", 1, True, S))
    rows.append(row(J, "joy-", APP, V, "app", 2, bare_url, S))
    return rows

spec("n1-short-name", "k1-one-prefix", J, "joy-", "joy", "tool install niclas-ahden/joy",
     "Slice 314c2a (docs/slices/314c2-tln.md, rules N1, N12, N14; the world of Joy 0.35.0). R-T10 R-SC3 R-AD35 R-AP1 R-ID3 (template registry/k1-one-prefix): `tln tool install niclas-ahden/joy` with a registry.\n"
     "The R-AP1 answer has the bare platform in `releases` and the app in `apps`: its group is `.../{v}/joy-` (derived from the repository), its URL has no prefix. `releases` has no app row.\n"
     "N14: the app whose name is the derived name wins. The flow goes on as if the user typed `niclas-ahden/joy/joy`: one line on stderr first (as K9), the install, the key `joy`, and `tools.json` has the name `niclas-ahden/joy/joy` and the URL with no prefix (N12). Red before c2a: `apps` is not read, so there is no app (`ToolKind.choose` gives `NoApp`).\n"
     "The expected files are the files of the analog world (the same app as the file `joy-<hash>` in `releases`), baked with the code of today, read, and changed only in the URL of the app and in the cached answer (`research/slice-314c2a-gen/gen.py`).\n",
     joy_rows(False), joy_rows(True, True)[:1], [joy_rows(True)[-1]])

spec("n2-full-name", "k1-one-prefix", J, "joy-", "joy", "tool install niclas-ahden/joy/joy",
     "Slice 314c2a (rules N12, K14). R-T10 R-SC8 R-AP1: `tln tool install niclas-ahden/joy/joy`, the full name, with a registry.\n"
     "The same answer as `n1-short-name`. A typed full name is the flow of today (K14): no line `the app is ...`. The rows of `releases` of that name are none, so the candidate is the row of `apps` whose name is, by its GROUP (N12), `niclas-ahden/joy/joy`. The URL has no prefix, so the name by URL would be `niclas-ahden/joy`.\n"
     "Red before c2a: `decoded` keeps only the rows of `releases` of the typed name, so there is no candidate.\n",
     joy_rows(False), joy_rows(True, True)[:1], [joy_rows(True)[-1]])

spec("n3-app-alone", "k1-one-prefix", J, "joy-", "joy", "tool install niclas-ahden/joy",
     "Slice 314c2a (rules N12, N14, section 3 of slice 314c: an app that is alone in its release has the derived name too). R-T10 R-AP1: `tln tool install niclas-ahden/joy` with a registry.\n"
     "The R-AP1 answer has `\"releases\":[]` and one row in `apps`: the app of the repository, alone. The answer is not an error and not empty: the line `niclas-ahden/joy: the app is niclas-ahden/joy/joy` and the install follow, as in `n1-short-name`.\n"
     "Red before c2a: `releases` is empty, so today there is no candidate.\n",
     joy_rows(False, with_pf=False), [], [joy_rows(True, with_pf=False)[-1]])

RX = "acme/roc-x"
spec("n4-roc-x", "k1-one-prefix", RX, "x-", "x", "tool install acme/roc-x",
     "Slice 314c2a (rules N1, N12, N14; slice 314c section 7: the repository `roc-x` gives the file prefix `x-`). R-ID3 R-T10: `tln tool install acme/roc-x` with a registry.\n"
     "The app row of `apps` has the group `.../{v}/x-` (Ident.shown drops `roc-`). The name is `acme/roc-x/x`, the binary name (key) is `x`. Red before c2a: no app is read.\n",
     [row(RX, "", PF, V, "platform", 1, True, S), row(RX, "x-", APP, V, "app", 2, False, S)], [row(RX, "", PF, V, "platform", 1, True, S)], [row(RX, "x-", APP, V, "app", 2, True, S)])

# n6: the same world as n1, with one more row in `releases`: a real prefixed app. Only the cached answer changes (same flow as n1).
spec("n6-derived-beats-prefix", "k1-one-prefix", J, "joy-", "joy", "tool install niclas-ahden/joy",
     "Slice 314c2a (rule N14: the app whose name is the derived name wins). R-T10 R-AP1: `tln tool install niclas-ahden/joy` with a registry.\n"
     "`releases` has the bare platform and a real prefixed app `engine-<hash>` (kind app, version 0.34.0). `apps` has the derived app 0.35.0. Without N14 the choice is `Several` (2 names): exit 2. With N14 the derived name wins: the same flow and output as `n1-short-name` (the extra row is only in the cached answer).\n"
     "Red before c2a: the derived app is not read, so the choice is the one prefix `engine` (`niclas-ahden/joy/engine`) and the install builds that app.\n",
     joy_rows(False), joy_rows(True)[:1], [joy_rows(True)[-1]],
     final_extra=lambda: [row(J, "engine-", ENG, "0.34.0", "app", 0, False, S)])


# n5: an older registry has a bare app row in `releases`: it wins first (N14 row 1), also when a derived app is newer. Template k4-bare-app-wins (the bare app 1.0.0 and a newer app 2.0.0 with the derived prefix `qux-`).
Q = "acme/qux"
spec("n5-bare-row-wins", "k4-bare-app-wins", Q, "qux-", "qux", "tool install acme/qux",
     "Slice 314c2a (rule N14 row 1; slice 314b K8). R-T10 R-AP1 (template registry/k4-bare-app-wins): `tln tool install acme/qux` with a registry.\n"
     "`releases` has a bare app row (1.0.0, kind app, group `.../{v}/`: a row of an older registry, with the plain label) and `apps` has a newer derived app (2.0.0, group `.../{v}/qux-`). The bare app row wins first: `qux 1.0.0` is installed under the name `acme/qux`, with no line.\n"
     "Green before c2a (a guard): the answer member `apps` is not read today, so today's choice is also the bare app. It stays green after c2a (N14 row 1 comes before the derived name).\n",
     [row(Q, "", BARE, "1.0.0", "app", 1, True, "1"), row(Q, "qux-", APP, "2.0.0", "app", 2, False, "2")],
     [row(Q, "", BARE, "1.0.0", "app", 1, True, "1")], [row(Q, "qux-", APP, "2.0.0", "app", 2, True, "2")], version="2.0.0")

# n7: `tln x`, the same world as n1 (template k9-x-one-prefix).
spec("n7-x-short-name", "k9-x-one-prefix", J, "joy-", "joy", "x niclas-ahden/joy -- a",
     "Slice 314c2a (rules N12, N14; slice 314b K18). R-X1 R-T10 R-AP1 (template registry/k9-x-one-prefix): `tln x niclas-ahden/joy -- a` with a registry.\n"
     "The same answer as `n1-short-name` (the app is in `apps`). `tln x` takes the same choice as `tool install`: the line `niclas-ahden/joy: the app is niclas-ahden/joy/joy`, the build, then the app runs (the fake exec gives exit 3).\n"
     "Red before c2a: no app is read.\n",
     joy_rows(False), joy_rows(True)[:1], [joy_rows(True)[-1]])

# n8: the derived app has no `roc:` pin in its header (slice 315): it installs, with the line of U8.
def no_pin(dst):
    p = os.path.join(dst, "fx/src/qux-0.35.0.src")
    t = open(p).read()
    open(p, "w").write("".join(l for l in t.splitlines(True) if "roc:" not in l))
spec("n8-no-pin", "k1-one-prefix", J, "joy-", "joy", "tool install niclas-ahden/joy",
     "Slice 314c2a (rules N12, N14) with slice 315 (U1, U3, U8): the app of Joy has no `roc:` pin in its header. R-T29 is gone: the app installs. Template registry/k1-one-prefix.\n"
     "The answer is the one of `n1-short-name`. The header of the app (`fx/src/qux-0.35.0.src`) has no `roc:` line. The installed compiler is tried (U3) and builds, and one line on stderr says that the author names none (U8, P1).\n"
     "Red before c2a: no app is read.\n",
     joy_rows(False), joy_rows(True)[:1], [joy_rows(True)[-1]], post=no_pin)

def analog_all():
    shutil.rmtree(os.path.dirname(ANALOG), ignore_errors=True)
    for cid, s in SPECS.items():
        dst = os.path.join(ANALOG, cid)
        base = os.path.join(CASES, s["base"])
        copy_tree(base, dst, joy_repl(s["repo"], s["prefix"], s["key"], s["version"]), [("acme/qux", s["repo"]), ("2.0.0", s["version"])])
        # the answer
        write(reg_file(dst, s["repo"]), body(s["analog_rows"]))
        write(os.path.join(dst, "fx/commands"), s["cmd"] + "\n")
        if s["post"]:
            s["post"](dst)
        write(os.path.join(dst, "rules"), s["rules"])
        shutil.rmtree(os.path.join(dst, "expect"), ignore_errors=True)
    print("analog cases:", len(SPECS))

def final_all():
    for cid, s in SPECS.items():
        src = os.path.join(ANALOG, cid)
        dst = os.path.join(CASES, cid)
        if not os.path.isdir(os.path.join(src, "expect")):
            sys.exit(f"{cid}: the analog is not baked")
        copy_tree(src, dst, [], [])
        releases = list(s["final_releases"])
        if s["final_extra"]:
            releases = releases + s["final_extra"]()
        new_body = body(releases, s["final_apps"])
        old_body = open(reg_file(src, s["repo"])).read()
        write(reg_file(dst, s["repo"]), new_body)
        for dp, dn, fn in os.walk(os.path.join(dst, "expect")):
            for f in fn:
                p = os.path.join(dp, f)
                t = open(p).read()
                t = t.replace("+" + old_body, "+" + new_body)
                t = t.replace(f"{s['prefix']}{APP}.tar.zst", f"{APP}.tar.zst")
                open(p, "w").write(t)
    print("final cases:", len(SPECS))

if __name__ == "__main__":
    {"analog": analog_all, "final": final_all}[sys.argv[1]]()
