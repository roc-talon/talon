#!/usr/bin/env python3
"""Slice 315: turn the baked files of the ANALOG of a case (`.tmp/analog/tool/<name>/expect/`, baked with today's code, see gen_l2.py) into the expected files of the case.
The edits are only the lines that the design (Q725, the rules U1 to U11 and the proposals P1 to P6 of the slice file) changes. The test agent read each result by hand (TW21).
Usage: python3 research/slice-315-gen/derive_l2.py <name> [<name> ...]"""
import os, re, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = f"{ROOT}/tests/commands/cases/tool"
ANA = f"{ROOT}/.tmp/analog/tool"
PIN = "nightly-2026-10-11-1a2b3c4"
NOPIN = "(the app has no roc: pin)"

def read(p):
    return open(p).read() if os.path.exists(p) else None

def common(text, pin):
    # P1 (U8): the line after a build.
    return re.sub(r"^built with (\S+) \(pin: \S+\)$", lambda m: f"built with {m.group(1)} {NOPIN}", text, flags=re.M)

def add_built_after_download(text, cand):
    # U8: a release that was downloaded for the build is a release that built the tool: the line follows `building ... with <cand>`.
    return re.sub(r"^(building \S+ \S+ with " + re.escape(cand) + r")$", lambda m: m.group(1) + f"\nbuilt with {cand} {NOPIN}", text, flags=re.M)

def question(name, version, cand, why, size, tried, default_line=False):
    head = {"channel": f"{cand} is the newest release.", "registry": f"The registry says that {cand} builds it."}[why]
    s = f"{name} {version} has no roc: pin. {head} It is not installed."
    if default_line:
        s += "\nIt becomes the default compiler."
    if tried:
        s += "\nNo installed compiler release built it:" + "".join(f"\n  {t}" for t in tried)
    return s + f"\n\n  1) Download {cand} ({size})    [default]\n  3) Cancel\n\nSelect an option"

def tree(text):
    # an unpacked app of the analog has the line `roc: "<pin>",`: the app of the case has none (the hunk is 1 line shorter).
    out, lines = [], text.split("\n")
    i = 0
    while i < len(lines):
        m = re.match(r"^@@ -0,0 \+1,(\d+) @@$", lines[i])
        if m:
            j = i + 1
            body = []
            while j < len(lines) and not lines[j].startswith(("@@", "--- ", "+++ ")):
                body.append(lines[j]); j += 1
            kept = [l for l in body if not re.match(r'^\+\troc: "', l)]
            n = int(m.group(1)) - (len(body) - len(kept))
            out.append(f"@@ -0,0 +1,{n} @@" if n != 1 else "@@ -0,0 +1 @@")
            out.extend(kept)
            i = j
        else:
            out.append(lines[i]); i += 1
    return "\n".join(out)

def derive(name, pin=PIN, cmds=(), edits=()):
    a, o = f"{ANA}/{name}/expect", f"{OUT}/{name}/expect"
    os.makedirs(o, exist_ok=True)
    for f in ("stdout", "stderr", "exit", "calls.log", "tree.diff"):
        t = read(f"{a}/{f}")
        if t is None:
            continue
        t = common(t, pin)
        if f == "tree.diff":
            t = tree(t)
        for old, new in cmds:
            t = t.replace(f"== {old}\n", f"== {new}\n")
        for fname, fn in edits:
            if fname == f:
                t = fn(t)
        open(f"{o}/{f}", "w").write(t)

def ask_block(old_head_re, new_text):
    # the `ask "..."` line of calls.log (it spans lines): replace the question
    def fn(t):
        return re.sub(r'ask "' + old_head_re + r'Select an option', lambda m: 'ask "' + new_text, t, flags=re.S)
    return fn

CAND = "nightly-2026-10-16-1df370f"
TRIED4 = ["nightly-2026-10-14-38a3029: check failed: expected list separator", "nightly-2026-10-12-2664a27: check failed: expected list separator",
          "nightly-2026-10-05-aaaaaaa: check failed: expected list separator", "nightly-2026-10-01-bbbbbbb: check failed: expected list separator"]

def ask_block(old_head_re, new_text):
    # the `ask "..."` line of calls.log (it spans lines): replace the question
    def fn(t):
        return re.sub(r'ask "' + old_head_re + r'Select an option', lambda m: 'ask "' + new_text, t, flags=re.S)
    return fn

CAND = "nightly-2026-10-16-1df370f"
TRIED4 = ["nightly-2026-10-14-38a3029: check failed: expected list separator", "nightly-2026-10-12-2664a27: check failed: expected list separator",
          "nightly-2026-10-05-aaaaaaa: check failed: expected list separator", "nightly-2026-10-01-bbbbbbb: check failed: expected list separator"]

def declined(t):
    # P5: the cancel of the prompt (option 3). The flag `--roc pinned` is no way out for an app with no pin.
    return re.sub(r"(Nothing was downloaded( and nothing was built)?\. Run: tln roc install \S+), pass --roc pinned, or set", r"\1, pass --yes, or set", t)

def stop_text(t):
    # P3: the stop with no person and no consent.
    return re.sub(r"\)(?:, and the|\. The) compiler (\S+) is not installed\. (?:Pass --roc pinned or --yes, or set TALON_AUTO_INSTALL=yes\.(?: \(--roc installed tries the installed compilers\.\))?|Pass --allow-downloads or set TALON_AUTO_INSTALL=yes\.)$",
                  lambda m: f"). It has no roc: pin. To download {m.group(1)}, pass --yes or set TALON_AUTO_INSTALL=yes.", t, flags=re.M)

def offer_segment(src="np4a-u4-cancel"):
    # the calls of the offer of the download (the compiler list is read, the digests are pinned), as the analog np4a has them: after the facts of the try, before `ask`.
    lines = open(f"{ANA}/{src}/expect/calls.log").read().split("\n")
    stop = next(j for j, m in enumerate(lines) if m.startswith("ask "))
    start = max(i for i, l in enumerate(lines[:stop]) if l.startswith("db_write ") and "compat.db" in l and "pinned=" not in l)
    return lines[start + 1:stop]

def splice_offer_from(src):
    def fn(t):
        lines = t.rstrip("\n").split("\n")
        last = max(i for i, l in enumerate(lines) if l.startswith("db_write ") and "compat.db" in l and "pinned=" not in l)
        return "\n".join(lines[:last + 1] + offer_segment(src) + lines[last + 1:]) + "\n"
    return fn

def splice_offer(t):
    # the stop with no person offers nothing but names the candidate, so the list is read (`RocInstall.offer!`) before the stop: the same calls as the prompt has before `ask`.
    lines = t.rstrip("\n").split("\n")
    last = max(i for i, l in enumerate(lines) if l.startswith("db_write ") and "compat.db" in l and "pinned=" not in l)
    return "\n".join(lines[:last + 1] + offer_segment() + lines[last + 1:]) + "\n"

def splice_offer_tree_from(src, with_list=True):
    def fn(t):
        return splice_offer_tree(t, src, with_list)
    return fn

def splice_offer_tree(t, src="np4a-u4-cancel", with_list=True):
    if not with_list:
        return t  # the unpack of the bundle read the list and wrote the digests already
    # the offer of the stop also writes the kept compiler list and the pinned digests (`compat.tsv`): the files of the offer of np4a.
    a = open(f"{ANA}/{src}/expect/tree.diff").read().split("\n")
    pinned = [l for l in a if l.startswith("+pinned\t")]
    i = next(k for k, l in enumerate(a) if l.startswith("--- ") and l.endswith("index/github/roc-lang/nightlies/1.json"))
    j = next(k for k in range(i + 1, len(a)) if a[k].startswith("--- "))
    block = a[i:j]
    lines = t.rstrip("\n").split("\n")
    # compat.tsv hunk: more lines at its end, and the new count of its header
    c = next(k for k, l in enumerate(lines) if l.startswith("+++ ") and l.endswith("talon/compat.tsv"))
    h = c + 1
    if lines[h].startswith("@@ -0,0 +1,"):
        lines[h] = lines[h].replace("@@ -0,0 +1,", "@@ -1,0 +1,") if False else lines[h]
        m0 = re.match(r"^@@ -0,0 \+1,(\d+) @@$", lines[h])
        e0 = next((k for k in range(h + 1, len(lines)) if lines[k].startswith("--- ")), len(lines))
        lines[h] = f"@@ -0,0 +1,{int(m0.group(1)) + len(pinned)} @@"
        lines[e0:e0] = pinned
        if with_list:
            k = next(k for k, l in enumerate(lines) if l.startswith("--- ") and l[4:] > "home/.cache/roc/talon/index/github/roc-lang/nightlies/1.json")
            lines[k:k] = block
        return "\n".join(lines) + "\n"
    m = re.match(r"^@@ -(\d+),(\d+) \+(\d+),(\d+) @@$", lines[h])
    e = next((k for k in range(h + 1, len(lines)) if lines[k].startswith("--- ")), len(lines))
    lines[h] = f"@@ -{m.group(1)},{m.group(2)} +{m.group(3)},{int(m.group(4)) + len(pinned)} @@"
    lines[e:e] = pinned
    # the list file goes before the first file that follows it in byte order (not when the unpack of the bundle wrote it already)
    if with_list:
        k = next(k for k, l in enumerate(lines) if l.startswith("--- ") and l[4:] > "home/.cache/roc/talon/index/github/roc-lang/nightlies/1.json")
        lines[k:k] = block
    return "\n".join(lines) + "\n"

def no_candidate_text(t):
    # P8: no candidate is left (exit 11).
    t = re.sub(r"^tln: error\[consent\]: no installed compiler release built (\S+ \S+) \((.*)\)(?:, and the compiler|\. The compiler) \S+ is not installed\. Pass --roc pinned or --yes, or set TALON_AUTO_INSTALL=yes\.(?: \(--roc installed tries the installed compilers\.\))?$",
               lambda m: f"tln: error[app_error]: no compiler release built {m.group(1)} ({m.group(2)}). The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again.", t, flags=re.M)
    return t

def project_tail(t):
    # P3 for a project tool: the flag that works is `--allow-downloads` (R-DL5, Q719), as the rewrite of today has it.
    return re.sub(r"(To download \S+), pass --yes or set TALON_AUTO_INSTALL=yes\.$", r"\1, pass --allow-downloads or set TALON_AUTO_INSTALL=yes.", t, flags=re.M)

def exit11(t):
    return t.replace("\nexit 13\n", "\nexit 11\n")

def stderr_pinned(t):
    # P4
    return re.sub(r"^tln: error\[usage\]: (\S+ \S+) has no roc: pin in its app header, so tln cannot tell which compiler to build with$",
                  lambda m: f"tln: error[usage]: --roc pinned needs a roc: pin, and {m.group(1)} has none. Leave out --roc, or pass --roc installed.", t, flags=re.M)

def keep_today(name, edits):
    # a case whose analog is the case itself baked with today's code (exit 2 at the same place): only the text changes.
    o = f"{OUT}/{name}/expect"
    for f, fn in edits:
        p = f"{o}/{f}"
        text = open(p).read()
        open(p, "w").write(fn(text))

def git_check_dir(t):
    # FINDING: the check of the try of a `--git` app runs in the dir of the source (the dir of the build probe), not in `Package(<commit>)`.
    build_dir = re.search(r"^  probe (\S+) \S+ \S+ build main\.roc", t, flags=re.M).group(1)
    return re.sub(r"^(  probe )\$HOME/\.cache/roc/packages/aaaaaaaa\w+( \S+ \S+ check main\.roc)", lambda m: m.group(1) + build_dir + m.group(2), t, flags=re.M)

def reask(why):
    # the question of the prompt in calls.log: the first line of the analog (`<name> <version> was tested with compiler release <id>. It is not installed.`) becomes P2. The other lines (the default line, the list, the menu) stay.
    sentence = {"channel": "{id} is the newest release.", "registry": "The registry says that {id} builds it."}[why]
    def fn(t):
        return re.sub(r'ask "(\S+ \S+) was tested with compiler release (\S+)\. It is not installed\.',
                      lambda m: f'ask "{m.group(1)} has no roc: pin. ' + sentence.format(id=m.group(2)) + " It is not installed.", t)
    return fn

CASES = {
    "np1-u2-local": dict(),
    "np2-u3-try": dict(cmds=[("tool install acme/two --roc installed", "tool install acme/two")]),
    "np3-u4-download": dict(pin=CAND, cmds=[("tool install acme/dl --roc installed", "tool install acme/dl")], edits=[
        ("stderr", lambda t: add_built_after_download(t, CAND)),
        ("calls.log", ask_block(re.escape("acme/dl 1.0.0 was tested with compiler release " + CAND) + r".*?", question("acme/dl", "1.0.0", CAND, "channel", "73.2 MB", TRIED4))),
    ]),
    "np4a-u4-cancel": dict(pin=CAND, cmds=[("tool install acme/cancel --roc installed", "tool install acme/cancel")], edits=[
        ("stderr", declined),
        ("calls.log", ask_block(re.escape("acme/cancel 1.0.0 was tested with compiler release " + CAND) + r".*?", question("acme/cancel", "1.0.0", CAND, "channel", "73.2 MB", TRIED4))),
    ]),
    "np4b-u4-no-consent": dict(pin=CAND, edits=[("stderr", stop_text), ("calls.log", splice_offer), ("tree.diff", splice_offer_tree)]),
    "np4c-u7-installed-person": dict(pin=CAND, edits=[
        ("stderr", declined),
        ("calls.log", ask_block(re.escape("acme/again 1.0.0 was tested with compiler release " + CAND) + r".*?", question("acme/again", "1.0.0", CAND, "channel", "73.2 MB", TRIED4))),
    ]),
    "np4d-u7-installed-no-person": dict(pin=CAND, edits=[("stderr", stop_text), ("calls.log", splice_offer), ("tree.diff", splice_offer_tree)]),
    "np5-u4-yes": dict(pin=CAND, edits=[("stderr", lambda t: add_built_after_download(t, CAND))]),
    "np7-u6-nothing-installed": dict(),
    "np14-u5-none-left": dict(pin=PIN, cmds=[(f"tool install acme/dl --roc installed env:TALON_INTERACTIVE=0", "tool install acme/dl env:TALON_INTERACTIVE=0")], edits=[
        ("stderr", no_candidate_text), ("stdout", exit11), ("calls.log", splice_offer_from("np4a-u4-cancel")), ("tree.diff", splice_offer_tree_from("np4a-u4-cancel"))]),
    "np15-u6-one-fails": dict(cmds=[("tool install acme/x --roc installed env:TALON_AUTO_INSTALL=yes env:TALON_INTERACTIVE=0", "tool install acme/x env:TALON_AUTO_INSTALL=yes")], edits=[
        ("stderr", no_candidate_text), ("stdout", exit11), ("calls.log", splice_offer_from("np15-u6-one-failsx")), ("tree.diff", splice_offer_tree_from("np15-u6-one-failsx", False))]),
    "np23-n1-order": dict(pin="0.2.0", cmds=[("tool install acme/two --roc installed", "tool install acme/two")]),
    "np13-u5-registry-failed": dict(cmds=[("tool install acme/v --roc installed", "tool install acme/v")], edits=[("stderr", declined), ("calls.log", reask("channel"))]),
    "np19-x-no-consent": dict(pin=PIN, edits=[("stderr", stop_text), ("calls.log", splice_offer_from("np4a-u4-cancel")), ("tree.diff", splice_offer_tree_from("np4a-u4-cancel"))]),
    "np20-project-no-consent": dict(pin=PIN, edits=[("stderr", lambda t: project_tail(stop_text(t))), ("calls.log", splice_offer_from("np4a-u4-cancel")), ("tree.diff", splice_offer_tree_from("np4a-u4-cancel"))]),
    "np21-offline-works": dict(cmds=[("tool install acme/two --roc installed --offline", "tool install acme/two --offline")]),
    "np22-offline-stop": dict(pin=CAND, cmds=[("tool install acme/dl --roc installed --offline", "tool install acme/dl --offline")]),
    "np9-x": dict(),
    "np10-project-tool": dict(),
    "np11-update-known": dict(),
    "np12-git": dict(edits=[("calls.log", git_check_dir)]),
    "np8-registry": dict(cmds=[("tool install acme/y --roc installed", "tool install acme/y"), ("tool install acme/v --roc installed", "tool install acme/v")], edits=[
        ("stderr", declined), ("calls.log", reask("registry"))]),
}

if __name__ == "__main__":
    for n in (sys.argv[1:] or CASES):
        derive(n, **CASES[n])
        print("derived", n)
    if not sys.argv[1:]:
        keep_today("np6-u7-pinned", [("stderr", stderr_pinned)])
        keep_today("np6b-u7-pinned-registry", [("stderr", stderr_pinned)])
