#!/usr/bin/env python3
"""Slice 315, answer N4 (docs/slices/315-tool-no-pin.md section 10): `tool update` of a tool whose new release has no pin, no known release, one installed release (A) that has no local fail.
No pinned analog gives these flows (the plan of today counts the download of the pin first), so the expected files are made from `tool/tu3-evidence` (today's baked update of foo to 1.2.0) with the calls of the try inserted:
the segments are those that `tool install` has for the same steps (see np12-git and np4a). The order of the calls is the reading of the test agent (TW18: the code agent writes a dispute if it needs another order).
Run after make.sh (it reads the analog np4a). Cases: np16-update-untested, np17-update-u3-fails-person, np18-update-u3-fails-no-person."""
import os, re, shutil
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = f"{ROOT}/tests/commands/cases/tool"
BASE = f"{OUT}/tu3-evidence"
ANA = f"{ROOT}/.tmp/analog/tool"
A = "nightly-2026-10-14-38a3029"
CAND = "nightly-2026-10-12-2664a27"
BUNDLE = "AuoSBcU9ixCmSt4rKTZpZ4eVbXY1E4Qqh4Kpw2odg7Gc"
PF = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"
DIGEST = "c67cd640e0c72930dbdc05d5bfa9854712b0cdff2ce26ece9cbf5f1b8112e179"
PASS = "0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}"
ENV = "    env XDG_CACHE_HOME=$HOME/.cache ROC_CACHE_DIR=$HOME/.cache/roc TALON_IN_PROXY=1"
RULES_HEAD = "Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725, answer N4): `tool update foo` where the new release foo 1.2.0 has NO `roc:` pin and no installed release is known to work for it. The world of `tu3-evidence` (A = nightly-2026-10-14-38a3029 is the only installed compiler, `TALON_NOW=2026-10-15T12:00:00Z`) without the recorded pass of A; the newest release of the channel (R-SO23, 2 days) is nightly-2026-10-12-2664a27 (73.6 MB, not installed). The plan counts no download (A has no local fail); U3 runs in the build. The calls of the try are inserted at the place that `tool install` has for them (a reading of the test agent)."

def w(p, t):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "w").write(t)

def world(name, cmds, probes, units, answers=None):
    d = f"{OUT}/{name}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(BASE, d, ignore=shutil.ignore_patterns("expect", "rules"))
    w(f"{d}/entry", "commands\n")
    w(f"{d}/fx/commands", cmds + "\n")
    w(f"{d}/fx/probes", "# One row for each build, in order (the build probes of the case).\n" + "".join(p + "\n" for p in probes))
    p = f"{d}/fx/src/foo-1.2.0.src"
    t = open(p).read()
    w(p, re.sub(r'\troc: "[^"]*",\n', "", t))
    w(f"{d}/given/home/.cache/roc/talon/compat.tsv", "format\t1\n")
    if units:
        w(f"{d}/fx/units", f"# <bundle hash>:<compiler id> <TAB> code <TAB> stdout <TAB> stderr. A check with no row passes. foo 1.2.0 ({BUNDLE}) fails its check with each compiler.\n{BUNDLE}\t1\t-\t../fixtures/check/out/syntax.stderr\n")
    if answers:
        w(f"{d}/fx/answers", "".join(a + "\n" for a in answers))
    return d

base_calls = open(f"{BASE}/expect/calls.log").read().split("\n")
base_tree = open(f"{BASE}/expect/tree.diff").read().split("\n")

def split_at_plan(calls):
    i = next(k for k, l in enumerate(calls) if l.startswith("db_query ") and "facts=" in l)
    return calls[:i + 2], calls[i + 2:]   # up to and with the list_dirs after db_query

def check_segment(fail):
    return [f"write_atomic $HOME/.cache/roc/toolchains/{A}/.last-use", "canonical $HOME/.cache $HOME/.cache/roc", "probes 1",
            f"  probe $HOME/.cache/roc/packages/{BUNDLE} {A} $HOME/.cache/roc/toolchains/{A}/roc check main.roc timeout=30", ENV,
            "db_write $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts=1 existing=replace"]

def np4a_lines(kind):
    lines = open(f"{ANA}/np4a-u4-cancel/expect/calls.log").read().split("\n")
    ask = next(j for j, m in enumerate(lines) if m.startswith("ask "))
    start = max(i for i, l in enumerate(lines[:ask]) if l.startswith("db_write ") and "pinned=" not in l)
    offer = lines[start + 1:ask]
    return offer, lines[ask:]

def tree_without_roc(lines):
    out, i = [], 0
    while i < len(lines):
        m = re.match(r"^@@ -0,0 \+1,(\d+) @@$", lines[i])
        if m:
            j = i + 1
            body = []
            while j < len(lines) and not lines[j].startswith(("@@", "--- ", "+++ ")):
                body.append(lines[j]); j += 1
            kept = [l for l in body if not re.match(r'^\+\troc: "', l)]
            n = int(m.group(1)) - (len(body) - len(kept))
            out.append(f"@@ -0,0 +1,{n} @@" if n != 1 else "@@ -0,0 +1 @@"); out.extend(kept); i = j
        else:
            out.append(lines[i]); i += 1
    return out

def hunks(lines):
    # [(path, [lines of the hunk incl. the two header lines])]
    res, cur = [], None
    for l in lines:
        if l.startswith("--- "):
            cur = [l]; res.append(cur)
        elif cur is not None and l != "" or (cur is not None and l == "" and False):
            cur.append(l)
    return [(h[0][4:], h) for h in res]

def tree_of(parts):
    # parts: dict path -> hunk lines; the order is the byte order of the path (as the harness gives it)
    out = []
    for path in sorted(parts):
        out.extend(parts[path])
    return "\n".join(out) + "\n"

def compat_hunk(rows):
    new = ["format\t1"] + rows
    return ["--- home/.cache/roc/talon/compat.tsv", "+++ home/.cache/roc/talon/compat.tsv", f"@@ -1 +1,{len(new)} @@", " format\t1"] + ["+" + r for r in rows]

PINNED = [l[1:] for l in open(f"{ANA}/np4a-u4-cancel/expect/tree.diff").read().split("\n") if l.startswith("+pinned\t")]

def nightlies_hunk():
    a = open(f"{ANA}/np4a-u4-cancel/expect/tree.diff").read().split("\n")
    i = next(k for k, l in enumerate(a) if l.startswith("--- ") and l.endswith("index/github/roc-lang/nightlies/1.json"))
    j = next(k for k in range(i + 1, len(a)) if a[k].startswith("--- "))
    return a[i:j]

# ---------- np16: U3 in the build works ----------
d = world("np16-update-untested", "tool update foo env:TALON_INTERACTIVE=0", [PASS], units=False)
head, tail = split_at_plan(base_calls)
calls = head + check_segment(False) + tail
# the build records its pass (R-T21), after the build probe and its drawing
k = next(i for i, l in enumerate(calls) if l.startswith("lock $HOME/.local/share/talon/tools.json"))
calls = calls[:k] + ["db_write $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts=1 existing=replace"] + calls[k:]
e = f"{d}/expect"
w(f"{e}/calls.log", "\n".join(calls))
w(f"{e}/stdout", "== tool update foo env:TALON_INTERACTIVE=0\nupdated foo 1.1.0 to 1.2.0 (acme/foo)\nexit 0\n")
w(f"{e}/exit", "0\n")
st = open(f"{BASE}/expect/stderr").read().replace(f"(pin: nightly-2026-10-11-1a2b3c4)", "(the app has no roc: pin)")
w(f"{e}/stderr", "trying 1 installed compiler release\n" + st)
parts = dict((p, h) for p, h in hunks(tree_without_roc(base_tree)))
parts["home/.cache/roc/talon/compat.tsv"] = compat_hunk([f"fact\t{BUNDLE}\t{A}\tany\tpass\t\t", f"fact\t{PF}\t{A}\tx64musl\tpass\t\t{DIGEST}"])
w(f"{e}/tree.diff", tree_of(parts))
w(f"{d}/rules", "R-T30 R-T24 R-T25 R-NI17 R-T18 R-T19 R-T21 " + RULES_HEAD + "\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool update foo env:TALON_INTERACTIVE=0` | no fact: the plan counts no download. U3 in the build: `trying 1 installed compiler release`, the check and the build with A pass, and both are facts. foo is 1.2.0. No prompt, no stop with no person | U3, U8, U9, N4 |\n")

# ---------- np17 and np18: U3 fails ----------
def failing(name, cmds, answers, person):
    d = world(name, cmds, [], units=True, answers=answers)
    e = f"{d}/expect"
    head, tail = split_at_plan(base_calls)
    offer, ask = np4a_lines("x")
    calls = head + check_segment(True) + offer
    if person:
        q = "\n".join(ask).rstrip("\n")
        q = re.sub(r'ask "acme/cancel 1.0.0 was tested with compiler release \S+\. It is not installed\.\nNo installed compiler release built it:\n(?:  .*\n)+\n  1\) Download \S+ \(73.2 MB\)',
                   f'ask "acme/foo 1.2.0 has no roc: pin. {CAND} is the newest release. It is not installed.\nNo installed compiler release built it:\n  {A}: check failed: expected list separator\n\n  1) Download {CAND} (73.6 MB)', q)
        calls += q.split("\n")
    w(f"{e}/calls.log", "\n".join(calls) + "\n")
    w(f"{e}/exit", "0\n")
    tried = f"{A}: check failed: expected list separator"
    if person:
        err = f"tln: error[consent]: the compiler {CAND} is not installed. Nothing was downloaded and nothing was built. Run: tln roc install {CAND}, pass --yes, or set TALON_AUTO_INSTALL=yes."
    else:
        err = f"tln: error[consent]: no installed compiler release built acme/foo 1.2.0 ({tried}). It has no roc: pin. To download {CAND}, pass --yes or set TALON_AUTO_INSTALL=yes."
    w(f"{e}/stdout", f"== {cmds}\nexit 13\n")
    w(f"{e}/stderr", f"trying 1 installed compiler release\n{err}\n")
    parts = dict((p, h) for p, h in hunks(tree_without_roc(base_tree)))
    for p in ("home/.local/bin/foo", "home/.local/share/talon/bin/foo", "home/.local/share/talon/tools.json"):
        del parts[p]
    parts["home/.cache/roc/talon/compat.tsv"] = compat_hunk([f"fact\t{BUNDLE}\t{A}\tany\tfail\tmain.roc\t"] + PINNED)
    nh = nightlies_hunk()
    parts["home/.cache/roc/talon/index/github/roc-lang/nightlies/1.json"] = nh
    # a failed check starts no build: the platform of the app was fetched for the header only, the build dir is not made
    w(f"{e}/tree.diff", tree_of(parts))
    return d

d = failing("np17-update-u3-fails-person", "tool update foo", ["3"], True)
w(f"{d}/rules", "R-T30 R-T24 R-T25 R-NI17 R-T20 R-NI8 " + RULES_HEAD + " The answers file has `3`.\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool update foo` (answer `3`) | the check of A fails (a fact). U4: the prompt P2 with the newest release of the channel, 2664a27, and the list of the failed release. `3`: exit 13 (P5, nothing built). The tool foo stays 1.1.0: `tools.json`, the bin file and the link are not changed | U3, U4, N4 |\n")
d = failing("np18-update-u3-fails-no-person", "tool update foo env:TALON_INTERACTIVE=0", None, False)
w(f"{d}/rules", "R-T30 R-T24 R-T25 R-NI17 R-T16 R-NM5 " + RULES_HEAD + "\n\n| Run | Words | Result | Rules |\n| --- | --- | --- | --- |\n| 1 | `tool update foo env:TALON_INTERACTIVE=0` | the check of A fails (a fact). U4 with no person and no flag: exit 13, the text P3 (the flags `--yes` and `TALON_AUTO_INSTALL=yes` work for `tool update`, R-DL5). The tool foo stays 1.1.0 | U3, U4, N4, R-T16 |\n")
print("np16 to np18 written")
