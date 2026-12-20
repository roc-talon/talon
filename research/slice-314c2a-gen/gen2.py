#!/usr/bin/env python3
"""Slice 314c2a: the L2 cases of the GitHub list (direct), `tool update`, the same tool under 2 names, and `x --offline`. See gen.py for the method (analog world, bake, final world).
Usage (repo root): gen2.py analog | final.  Between the two: CASES=.tmp/analog2 UPDATE=1 tests/commands/run.sh tool/n x/n
"""
import os, shutil, sys, json
ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
ANALOG = os.path.join(ROOT, ".tmp/analog2")
A = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"   # the app bundle of k10
P = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"   # a platform bundle (the job gives the platform header)
OLD = "2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN"   # the installed release, 0.34.0
J = "niclas-ahden/joy"

def page(rel):
    """rel: list of (tag, [(file, size)])"""
    out = []
    for tag, assets in rel:
        a = [{"name": n, "size": 1048576, "browser_download_url": f"https://github.com/{J}/releases/download/{tag}/{n}"} for n in assets]
        out.append({"tag_name": tag, "draft": False, "prerelease": False, "published_at": "2026-08-01T12:00:00Z", "assets": a})
    return json.dumps(out, separators=(",", ":"))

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

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def tools_json(name, version, url, key="joy"):
    return json.dumps({"format": 1, "tools": {key: {"name": name, "source": {"kind": "release", "version": version, "url": url}, "build": {"hashes": ["4uPftcQA1Veb7PYxeGS64BBpy65Tpgt4Tjfpqs9YPSge"], "nightly": "nightly-2026-10-14-38a3029", "target": "x64musl"}, "sha256": "0" * 64, "libs": [], "installed_at": "2026-09-01T00:00:00Z"}}}, separators=(",", ":")) + "\n"

LIST = "fx/http/api.github.com/repos/niclas-ahden/joy/releases%3Fper_page=100"
TJ = "given/home/.local/share/talon/tools.json"
CACHE_LIST = "home/.cache/roc/talon/index/github/niclas-ahden/joy/1.json"

def base_edit(dst):
    pass

SPECS = {}
def spec(cid, **kw):
    SPECS[cid] = kw

U = lambda tag, f: f"https://github.com/{J}/releases/download/{tag}/{f}.tar.zst"

# n10: `tool install niclas-ahden/joy/joy` with direct: the app alone in its release (bare file).
spec("tool/n10-direct-app-alone", base="tool/k10-direct-unchanged", cmd="tool install niclas-ahden/joy/joy",
     analog_page=page([("0.35.0", [f"joy-{A}.tar.zst"])]), final_page=page([("0.35.0", [f"{A}.tar.zst"])]),
     swaps=[(f"joy-{A}.tar.zst", f"{A}.tar.zst")],
     rules="Slice 314c2a (rules N16, N12; slice 314c section 5, `Index.roc`). R-DI4 R-DI6 R-T10 R-T28 (template tool/k10-direct-unchanged): `tln tool install niclas-ahden/joy/joy` with `TALON_REGISTRY=direct`.\n"
           "The GitHub list has one release 0.35.0 with one bare file `<hash>.tar.zst` (the app). For the name `niclas-ahden/joy/joy` (the derived name of the repository) a bare file is a candidate (N16). The install gives `installed joy 0.35.0 (niclas-ahden/joy/joy)` and `tools.json` has the URL with no prefix.\n"
           "Red before c2a: the bare file has the name `niclas-ahden/joy`, so the list of the name `niclas-ahden/joy/joy` is empty (exit 2).\n")

# n11: a pair in the GitHub list: the bare platform first, then the bare app, both of 0.35.0. The platform is tried first and skipped (R-T10).
spec("tool/n11-direct-pair", base="tool/k10-direct-unchanged", cmd="tool install niclas-ahden/joy/joy",
     analog_page=page([("0.36.0", [f"joy-{P}.tar.zst"]), ("0.35.0", [f"joy-{A}.tar.zst"])]), final_page=page([("0.35.0", [f"{P}.tar.zst", f"{A}.tar.zst"])]),
     swaps=[(f"0.36.0/joy-{P}.tar.zst", f"0.35.0/{P}.tar.zst"), (f"joy-{A}.tar.zst", f"{A}.tar.zst")],
     jobs_extra=f"unbundle {P}.tar.zst\t0\t-\t-\tdir:{{cwd}}/{P};copy:{{cwd}}/{P}/main.roc={{w}}/fx/src/platform-basic-cli.src\n",
     rules="Slice 314c2a (rules N16, N12; a release of a pair). R-DI4 R-T10 (template tool/k10-direct-unchanged): `tln tool install niclas-ahden/joy/joy` with `TALON_REGISTRY=direct`.\n"
           "The GitHub list has one release 0.35.0 with 2 bare files, in this order: a platform and the app. For the derived name both are candidates (N16), and no warning is printed for the pair. `first_app!` reads the header of the first (a platform), skips it, and takes the second (the app): the bundle of the platform is fetched, then the bundle of the app.\n"
           "The expected files are the files of the analog world (a platform 0.36.0 and the app 0.35.0, both with the prefix `joy-`), baked with the code of today, with the URLs changed (`gen2.py`).\n"
           "Red before c2a: 2 bare files give no candidate and the warning of R-DI4.\n")

# n12: `tool update joy`, the tool is `niclas-ahden/joy/joy` from a bare file (0.34.0). The list has 0.35.0 (a pair).
spec("tool/n12-update", base="tool/k10-direct-unchanged", cmd="tool update joy",
     analog_page=page([("0.35.0", [f"joy-{A}.tar.zst"]), ("0.34.0", [f"joy-{OLD}.tar.zst"])]),
     final_page=page([("0.35.0", [f"{P}.tar.zst", f"{A}.tar.zst"]), ("0.34.0", [f"{OLD}.tar.zst"])]),
     given_tools=(tools_json("niclas-ahden/joy/joy", "0.34.0", U("0.34.0", "joy-" + OLD)), tools_json("niclas-ahden/joy/joy", "0.34.0", U("0.34.0", OLD))),
     swaps=[(f"joy-{A}.tar.zst", f"{A}.tar.zst"), (f"joy-{OLD}.tar.zst", f"{OLD}.tar.zst")],
     bins=True,
     rules="Slice 314c2a (rules N16, N15). R-T24 R-T13 (template tool/tu1-update): `tln tool update joy` with `TALON_REGISTRY=direct`.\n"
           "`tools.json` has `joy` = `niclas-ahden/joy/joy` 0.34.0 from a bare file. The GitHub list (`tool update` reads this list only, no kind) has 0.35.0 with a bare platform and a bare app, and 0.34.0. The update finds 0.35.0 (N16): `updated joy 0.34.0 to 0.35.0`.\n"
           "Red before c2a: the bare pair gives no candidate for the name `niclas-ahden/joy/joy` (and a warning for the pair), so the tool stays at 0.34.0.\n"
           "The analog world has the apps with the file prefix `joy-` and no platform in 0.35.0 (the pair is covered by n11). Its expected files are baked with the code of today.\n")

# n13: the tool `joy` is installed as `niclas-ahden/joy` (from a bare file, an older tln). `tool install niclas-ahden/joy/joy` is the same tool (N15): it replaces it, no clash.
spec("tool/n13-same-tool", base="tool/k10-direct-unchanged", cmd="tool install niclas-ahden/joy/joy",
     analog_page=page([("0.35.0", [f"joy-{A}.tar.zst"])]), final_page=page([("0.35.0", [f"{A}.tar.zst"])]),
     given_tools=(tools_json("niclas-ahden/joy/joy", "0.34.0", U("0.34.0", "joy-" + OLD)), tools_json("niclas-ahden/joy", "0.34.0", U("0.34.0", OLD))),
     swaps=[(f"joy-{A}.tar.zst", f"{A}.tar.zst")],
     bins=True,
     rules="Slice 314c2a (rule N15). R-T26 R-T27 R-T28 (template tool/k10-direct-unchanged): `tln tool install niclas-ahden/joy/joy` with `TALON_REGISTRY=direct`.\n"
           "`tools.json` has `joy` = `niclas-ahden/joy` 0.34.0 (installed from a bare file). The same key and the full name `niclas-ahden/joy/joy`: the same tool (N15), so the build replaces it and `tools.json` has the new name. Without N15 it is a binary name clash (exit 2).\n"
           "The expected files are baked from the analog world, in which the installed name is already `niclas-ahden/joy/joy`.\n")

# n17: `tln add --tool niclas-ahden/joy/joy` (the `[tools]` step reads the GitHub list only): a bare app is a candidate for the derived name (N16).
spec("ptool/n17-add-tool-derived", base="ptool/k13-add-tool-github-only", cmd="add --tool niclas-ahden/joy/joy --file p1/main.roc",
     analog_page=page([("0.35.0", [f"joy-{A}.tar.zst"])]), final_page=page([("0.35.0", [f"{A}.tar.zst"])]),
     swaps=[(f"joy-{A}.tar.zst", f"{A}.tar.zst")],
     rules="Slice 314c2a (rule N16, N15; `add --tool`). R-PT1 R-PT4 R-DI4 (template ptool/k13-add-tool-github-only): `tln add --tool niclas-ahden/joy/joy --file p1/main.roc` with a registry in `config.toml`.\n"
           "`add --tool` reads the GitHub list only (no kind, no request to the registry). The list has one release 0.35.0 with one bare file (the app). For the derived name a bare file is a candidate (N16): `talon.toml` gets `tools.joy = { ref = \"niclas-ahden/joy/joy@^0.35.0\", url = <the URL with no prefix> }`.\n"
           "Red before c2a: the bare file has the name `niclas-ahden/joy`, so the list of the name is empty. The expected files are baked from the analog world (the app as `joy-<hash>`).\n")

# Section 10, Design Q727 (2): `tool update` of a tool that is stored as `niclas-ahden/joy` (a bare file, an older tln). The update reads the derived name (a pair), the name in `tools.json` becomes the full name, the key stays.
for cid, key, cmd in (("tool/n22-update-old-name", "joy", "tool update joy"), ("tool/n23-update-old-name-as", "j", "tool update j")):
    spec(cid, base="tool/k10-direct-unchanged", cmd=cmd, key=key,
         analog_page=page([("0.35.0", [f"joy-{A}.tar.zst"]), ("0.34.0", [f"joy-{OLD}.tar.zst"])]),
         final_page=page([("0.35.0", [f"{P}.tar.zst", f"{A}.tar.zst"]), ("0.34.0", [f"{OLD}.tar.zst"])]),
         given_tools=(tools_json("niclas-ahden/joy/joy", "0.34.0", U("0.34.0", "joy-" + OLD), key), tools_json("niclas-ahden/joy", "0.34.0", U("0.34.0", OLD), key)),
         swaps=[(f"joy-{A}.tar.zst", f"{A}.tar.zst"), (f"joy-{OLD}.tar.zst", f"{OLD}.tar.zst")],
         bins=True,
         rules="Slice 314c2a, section 10 (Design Q727 (2), N15, N16). R-T24 R-T13 (template tool/k10-direct-unchanged): `tln " + cmd + "` with `TALON_REGISTRY=direct`.\n"
               "`tools.json` has the key `" + key + "` with the name `niclas-ahden/joy` (0.34.0, from a bare file: the tool of an older tln" + (", installed with `--as j`" if key != "joy" else "") + "). The GitHub list has 0.35.0 as a pair (bare platform, bare app) and 0.34.0. The update reads the derived name (a pair works), and `tools.json` gets the FULL name `niclas-ahden/joy/joy` for the key `" + key + "` (the key stays: the command that the user types stays the same).\n"
               "Red before c2a: the name `niclas-ahden/joy` reads the pair as 2 bare packages: no candidate, a warning, the tool stays at 0.34.0.\n"
               "The expected files are baked from the analog world (the name in `tools.json` is already `niclas-ahden/joy/joy`, the files have the prefix `joy-`). The name in the `-` line of `tree.diff` is then `niclas-ahden/joy` (`gen2.py`).\n")

ONLY = os.environ.get("ONLY")  # a part of a case id: only these cases (the other baked cases are not touched)

def chosen():
    return {k: v for k, v in SPECS.items() if not ONLY or ONLY in k}

def analog_all():
    if not ONLY:
        shutil.rmtree(ANALOG, ignore_errors=True)
    for cid, s in chosen().items():
        dst = os.path.join(ANALOG, cid)
        repl = [("acme/qux", J), ("engine-", "joy-"), ("engine", "joy"), ("qux", "joy"), ("2.0.0", "0.35.0")]
        copy_tree(os.path.join(CASES, s["base"]), dst, repl, [("acme/qux", J), ("qux", "joy"), ("2.0.0", "0.35.0")])
        write(os.path.join(dst, LIST), s["analog_page"])
        write(os.path.join(dst, "fx/commands"), s["cmd"] + "\n")
        write(os.path.join(dst, "rules"), s["rules"])
        shutil.rmtree(os.path.join(dst, "expect"), ignore_errors=True)
        if s.get("jobs_extra"):
            j = os.path.join(dst, "fx/jobs")
            t = open(j).read().split("\n")
            # the job rules are tried in order: the new rule goes before the `curl` rule
            idx = [i for i, l in enumerate(t) if l.startswith("curl --fail")][0]
            t.insert(idx, s["jobs_extra"].rstrip("\n"))
            # the analog needs the platform file prefix `joy-` in the file: the unbundle needle is the file name, which has no prefix
            open(j, "w").write("\n".join(t))
        if s.get("given_tools"):
            write(os.path.join(dst, TJ), s["given_tools"][0])
        if s.get("bins"):
            k = s.get("key", "joy")
            write(os.path.join(dst, "given/home/.local/bin/" + k), "old joy")
            write(os.path.join(dst, "given/home/.local/share/talon/bin/" + k), "old joy")
        # the version of the app source name
        for f in os.listdir(os.path.join(dst, "fx/src")):
            pass
    print("analog2:", len(SPECS))

def final_all():
    for cid, s in chosen().items():
        src = os.path.join(ANALOG, cid)
        dst = os.path.join(CASES, cid)
        if not os.path.isdir(os.path.join(src, "expect")):
            sys.exit(f"{cid}: not baked")
        copy_tree(src, dst, [], [])
        write(os.path.join(dst, LIST), s["final_page"])
        if s.get("given_tools"):
            write(os.path.join(dst, TJ), s["given_tools"][1])
        if s.get("jobs_extra"):
            pass
        for dp, dn, fn in os.walk(os.path.join(dst, "expect")):
            for f in fn:
                p = os.path.join(dp, f)
                t = open(p).read()
                t = t.replace("+" + s["analog_page"], "+" + s["final_page"])
                if s.get("given_tools"):
                    t = t.replace(s["given_tools"][0].rstrip("\n"), s["given_tools"][1].rstrip("\n"))
                for a, b in s["swaps"]:
                    t = t.replace(a, b)
                open(p, "w").write(t)
    print("final2:", len(SPECS))

if __name__ == "__main__":
    {"analog": analog_all, "final": final_all}[sys.argv[1]]()
