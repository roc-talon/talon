#!/usr/bin/env python3
"""Slice 317 (docs/slices/317-header-spelling.md): makes the L2 registry cases `hs1` to `hs4`.

The world is registry/gs9-header-other-case (slice 316): the header has `acme/json`, the closure answer has the rows of json in the spelling `Acme/Json` (the Worker answers with the stored spelling).
Method (as slice 314c2a): each red case has an ANALOG world that today's code handles: the same answer, but the rows of json have the spelling of the header (`acme/json`).
`gen.py analog` writes the analog cases into <root>/.tmp/analog317/registry/. The runner bakes them (`CASES=.tmp/analog317 UPDATE=1 tests/commands/run.sh <id>`), and the expected files are read by hand.
`gen.py final` copies each baked analog into tests/commands/cases/registry/ and puts the spelling `Acme/Json` back into the answer, and into the URL that `update` writes (the stored spelling, rule HS4).
The guard cases (`hs3`, `hs5`) have the final answer in both worlds and are baked with today's code.
Usage: gen.py analog|final   (run from the repo root)
"""
import os, shutil, sys, json

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases/registry")
ANALOG = os.path.join(ROOT, ".tmp/analog317/registry")
BASE = "gs9-header-other-case"
H211 = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"  # json 2.1.1 (log 26), not yanked

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)

def copy_tree(src, dst):
    if os.path.exists(dst):
        shutil.rmtree(dst)
    for dp, dn, fn in os.walk(src):
        rel_dp = os.path.relpath(dp, src)
        if rel_dp == "expect" or rel_dp.startswith("expect/"):
            continue
        for f in fn:
            sp = os.path.join(dp, f)
            tp = os.path.join(dst, os.path.relpath(sp, src))
            os.makedirs(os.path.dirname(tp), exist_ok=True)
            shutil.copy2(sp, tp)

CLOSURE = "fx/http/127.0.0.1%3A9/v1/closure.POST"

U3 = """app [main!] {
	pf: platform "https://github.com/acme/pfx/releases/download/0.1.1/9LFkxQ6m3iAu5J8inRcoFjJRHZVevMogAyiPEhPZERUK.tar.zst",
	json: "https://github.com/acme/json/releases/download/2.1.1/%s.tar.zst",
	parser: "https://github.com/acme/parser/releases/download/1.1.0/u2J5ZhgwXSYn55Ac7xti1xFYVGz78yhBDqfZY2ZtFR6.tar.zst",
	roc: "nightly-2026-10-14-38a3029",
}

main! = |_args| Ok({})
""" % H211

def u_file(alias, version, h):
    return """app [main!] {
	pf: platform "https://github.com/acme/pfx/releases/download/0.1.1/9LFkxQ6m3iAu5J8inRcoFjJRHZVevMogAyiPEhPZERUK.tar.zst",
	%s: "https://github.com/acme/json/releases/download/%s/%s.tar.zst",
	roc: "nightly-2026-10-14-38a3029",
}

main! = |_args| Ok({})
""" % (alias, version, h)

# u4, u5, u6: one value that is in the answer in ANOTHER group (see impostor_rows): the tag form, the repository, the file prefix
U456 = {"u4": u_file("tagform", "9.1.0", "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"),
        "u5": u_file("other", "9.0.0", "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"),
        "u6": u_file("prefix", "9.2.0", "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA")}

SPECS = {}
def spec(cid, cmds, rules, guard=False, spelled=(), impostors=False):
    SPECS[cid] = dict(cmds=cmds, rules=rules, guard=guard, spelled=spelled, impostors=impostors)

# Rows that a wrong or hostile registry could give. Each has the field `repo` `acme/json` (so a filter by that field alone keeps it) but another group. None is the group of the header.
def impostor_rows():
    def row(idx, h, group, version, url):
        return {"log_index": idx, "hash": h, "group": group, "series": version.split(".")[0], "version": version, "url": url, "tag": version, "roc_version": None, "repo": "acme/json",
                "published_at": 1788609600000, "yanked": False, "yank_reason": None, "withdrawn": None, "provenance": ["webhook"]}
    d = "https://github.com/"
    return [
        row(45, "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU", "github.com/Acme/Jsonx/releases/download/{v}/", "9.0.0", d + "Acme/Jsonx/releases/download/9.0.0/AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU.tar.zst"),
        row(46, "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA", "github.com/Acme/Json/releases/download/v{v}/", "9.1.0", d + "Acme/Json/releases/download/v9.1.0/CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA.tar.zst"),
        row(47, "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA", "github.com/Acme/Json/releases/download/{v}/Engine-", "9.2.0", d + "Acme/Json/releases/download/9.2.0/Engine-G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA.tar.zst"),
        row(48, "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y", "github.com/Evil/Json/releases/download/{v}/", "9.3.0", d + "Evil/Json/releases/download/9.3.0/7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y.tar.zst"),
        row(49, "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp", "gitlab.com/acme/json/releases/download/{v}/", "9.4.0", "https://gitlab.com/acme/json/releases/download/9.4.0/2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp.tar.zst"),
    ]

NOTE = "(slice 317, docs/slices/317-header-spelling.md; entry `commands`; the world of registry/gs9-header-other-case, slice 316). The header has `acme/json`, and the registry has `Acme/Json` (the answer of the closure query has the stored spelling, as the Worker gives it after rule S0).\n"

spec("hs1-update-other-case", [
        "update --file u2/main.roc --no-check --dry-run",
        "update json --file u2/main.roc --no-check --dry-run",
        "outdated --file u2/main.roc",
        "install --no-check --dry-run --file u2/main.roc",
     ],
     "HS1 HS2 HS4 Q726 R-UP1 R-AP17 R-DI14 R-C6 R-C9 " + NOTE +
     "The same commands as gs9, the same answer. Rule HS1: the group of the header and the groups of the rows are the same group (owner and repository with no ASCII letter case). So `update` and `update json` move json 2.1.0 to 2.1.1 (the header value 2.1.0 is yanked, R-C9; 2.1.1 is the newest that is not yanked; 2.2.0 is too young), and `outdated` has the line for json. The expected files are those of registry/yf1-update-yanked (run 2 and `outdated`) for the same world with one spelling.\n"
     "Red before the slice: gs9 shows today's output: json is not in the result (`nothing to change`, no line). The expected files here are the files of the analog world (the rows have the spelling `acme/json`), baked with today's code and read (research/slice-317-gen/gen.py).\n")

spec("hs2-update-writes-stored-spelling", [
        "update json --file u2/main.roc --no-check",
     ],
     "HS1 HS4 Q726 R-UP1 R-AP17 " + NOTE +
     "`tln update json` with no dry run. Rule HS4: the new URL is the URL of the row that the registry has, so it has `Acme/Json`: the file is written with `https://github.com/Acme/Json/releases/download/2.1.1/<hash>.tar.zst`, not with the spelling of the header. The other lines of the header stay as they are (`acme/pfx`, `acme/parser` have the spelling of the registry already).\n"
     "Red before the slice: `nothing to change`, no file is written. The expected files are the analog (spelling `acme/json` in the rows), baked and read, with the URL of the new line changed to `Acme/Json`.\n",
     spelled=("acme/json/releases/download/2.1.1/",))

spec("hs3-up-to-date-no-rewrite", [
        "update --file u3/main.roc --no-check",
        "outdated --file u3/main.roc",
     ],
     "HS5 Q726 R-UP1 " + NOTE +
     "Guard (green before the slice, and it stays green): the header (u3) has json 2.1.1, the newest that is not yanked and not too young, in the spelling `acme/json`. Rule HS5: a different letter case alone is no change. `update` prints `nothing to change` and writes nothing (the tree has no change of u3/main.roc): the spelling `Acme/Json` of the registry is NOT written for a dependency that does not move. `outdated` has no line for json (it is current). parser and the platform are current too.\n",
     guard=True)

spec("hs4-audit-other-case", [
        "audit --file u2/main.roc",
     ],
     "HS3 Q726 R-AU1 R-AU2 R-AP17 R-AP32 " + NOTE +
     "`tln audit`: json 2.1.0 is yanked in the registry (log 25, reason `parse bug`). Rule HS3: the release row of the entry is found by the hash, the version and the group with no letter case, so the yank is found: the finding for json and exit 21 (as the audit of registry/yf1-update-yanked would give for one spelling). Red before the slice: gs9 has no audit; today's text is the note `not checked: ...: the registry has no release of it` and exit 0 (slice 316, 3.1).\n"
     "The expected files are the analog (the rows have `acme/json`), baked and read.\n")

spec("hs5-refuses-other-groups", [
        "update --file u3/main.roc --no-check --dry-run",
        "outdated --file u3/main.roc",
        "audit --file u4/main.roc",
        "audit --file u5/main.roc",
        "audit --file u6/main.roc",
     ],
     "HS6 HS3 Q726 R-AP17 R-DI14 R-UP1 R-AU1 " + NOTE +
     "Guard (green before the slice, and it stays green): a registry that is wrong or hostile gives, in the answer, rows that have the field `repo` `acme/json` but another group: another repository (`Acme/Jsonx`, 9.0.0), another tag form (`v{v}`, 9.1.0), another file prefix (`Engine-`, 9.2.0), another owner (`Evil/Json`, 9.3.0) and another host (`gitlab.com/acme/json`, 9.4.0). Rule HS6: the relaxed compare of HS1 gives none of them to the dep json (u3: 2.1.1). So `update` and `outdated` have no change for json, and the audit has no finding.\n"
     "The header (u3) has the newest json, 2.1.1, so any release of another group above it would show as a move. The headers u4, u5 and u6 have a value whose hash and version ARE in the answer, but in another group (the tag form `v{v}`, the repository `Jsonx`, the file prefix `Engine-`): the audit says `not checked` for each, as today. A value of the same group in another letter case (hs4) is checked.\n",
     guard=True, impostors=True)

def analog_all():
    shutil.rmtree(os.path.dirname(ANALOG), ignore_errors=True)
    for cid, s in SPECS.items():
        if s["guard"]:
            continue
        dst = os.path.join(ANALOG, cid)
        make(dst, s, analog=True)
    print("analog cases:", len([1 for s in SPECS.values() if not s["guard"]]))

def make(dst, s, analog):
    copy_tree(os.path.join(CASES, BASE), dst)
    p = os.path.join(dst, CLOSURE)
    body = open(p).read()
    if analog:
        body = body.replace("github.com/Acme/Json/", "github.com/acme/json/")
    if s["impostors"]:
        doc = json.loads(body)
        rows = impostor_rows()
        doc["releases"] = doc["releases"] + rows
        for r in rows:
            doc["artifacts"].append({"hash": r["hash"], "kind": "package", "exposed": [], "platform_hash": None, "roc_pin": None, "size": 1000, "deps": [], "target_names": []})
        body = json.dumps(doc, separators=(",", ":"))
    open(p, "w").write(body)
    write(os.path.join(dst, "fx/commands"), "\n".join(s["cmds"]) + "\n")
    write(os.path.join(dst, "rules"), s["rules"])
    write(os.path.join(dst, "entry"), "commands\n")
    # u3: json 2.1.1 (a package with the cached main.roc)
    write(os.path.join(dst, "given/project/u3/main.roc"), U3)
    write(os.path.join(dst, f"given/home/.cache/roc/packages/{H211}/main.roc"), "package [Lib] {}\n")
    # u4: 3 values that are in the answer in ANOTHER group (see impostor_rows)
    for u, text in U456.items():
        write(os.path.join(dst, f"given/project/{u}/main.roc"), text)
    for h in ("CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA", "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU", "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"):
        write(os.path.join(dst, f"given/home/.cache/roc/packages/{h}/main.roc"), "package [Lib] {}\n")

def final_all():
    for cid, s in SPECS.items():
        dst = os.path.join(CASES, cid)
        make(dst, s, analog=False)
        if s["guard"]:
            continue
        src = os.path.join(ANALOG, cid)
        if not os.path.isdir(os.path.join(src, "expect")):
            sys.exit(f"{cid}: the analog is not baked")
        shutil.copytree(os.path.join(src, "expect"), os.path.join(dst, "expect"))
        for dp, dn, fn in os.walk(os.path.join(dst, "expect")):
            for f in fn:
                p = os.path.join(dp, f)
                t = open(p).read()
                for a in s["spelled"]:
                    t = t.replace("github.com/" + a, "github.com/" + a.replace("acme/json", "Acme/Json"))
                open(p, "w").write(t)
    print("final cases:", len(SPECS))

if __name__ == "__main__":
    {"analog": analog_all, "final": final_all}[sys.argv[1]]()
