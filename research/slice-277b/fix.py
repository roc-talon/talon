#!/usr/bin/env python3
"""Slice 277b: turns the baked expect/ files of the `stand` cases into the final expected files (see README.txt).
Usage: fix.py <cases root>   (the root that gen_cases.py wrote in `stand` mode and tests/commands/run.sh baked)"""
import os, re, sys

root = sys.argv[1]
S = "2026-10-14-38a302a"
T = "2026-10-14-38a3029-safe"
X = "nightly-2026-10-14-38a3029"
TWIN = X + "-safe"


def path(case, f):
    return os.path.join(root, case, "expect", f)


def read(case, f):
    p = path(case, f)
    return open(p).read() if os.path.exists(p) else ""


def write(case, f, text):
    with open(path(case, f), "w") as h:
        h.write(text)


def swap(text, old, new, count=1):
    assert old in text, "missing: %r" % old
    return text.replace(old, new, count)


CASES = ["proxy/sf11-setting-maps", "proxy/sf12-no-twin", "proxy/sf13-twin-download", "proxy/sf14-twin-default", "proxy/sf15-local-and-path", "roc/sf16-update-safe"]
for case in CASES:
    for f in os.listdir(os.path.join(root, case, "expect")):
        text = read(case, f).replace(S, T)
        if f == "calls.log":
            # the walk up from the work dir stops at the repository root on a work dir under .tmp/ (the runner leaves these lines out of both files)
            text = "".join(l for l in text.splitlines(True) if not l.startswith("list_dirs /home/"))
        write(case, f, text)

# sf12 (hand): exit 10 and the text of A16/Q277-3 for run 1 (the baked run 1 is the stop of the code of today for an id that the list does not have: exit 2)
c = "proxy/sf12-no-twin"
write(c, "stdout", swap(read(c, "stdout"), "exit 2\n", "exit 10\n"))
write(c, "stderr", "tln: error[no_tuple]: %s has no -safe build for linux_x86_64, and safe-roc = true (config.toml). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0.\n" % X)

# sf13: the refusal of a mapped twin names the source and `mapped by safe-roc` (SafeRoc.missing)
c = "proxy/sf13-twin-download"
write(c, "stderr", read(c, "stderr").replace("(the roc: entry of the header) is not installed", "(the roc: entry of the header, mapped by safe-roc) is not installed"))

# sf14: default-roc is the PLAIN id; the setting key is a key (it is a comment in the stand case)
c = "proxy/sf14-twin-default"
t = read(c, "tree.diff")
t = swap(t, "# safe-roc = true", "safe-roc = true")
t = swap(t, 'default-roc = "%s"' % TWIN, 'default-roc = "%s"' % X)
write(c, "tree.diff", t)

# sf16: the installed item is the twin, the default is the plain id
c = "roc/sf16-update-safe"
t = read(c, "tree.diff")
t = swap(t, "# safe-roc = true", "safe-roc = true")
t = swap(t, 'default-roc = "%s"' % TWIN, 'default-roc = "%s"' % X)
write(c, "tree.diff", t)
write(c, "stdout", swap(read(c, "stdout"), "moved from nightly-2026-10-09-258ab27 to %s" % TWIN, "moved from nightly-2026-10-09-258ab27 to %s" % X))

# sf15 (hand): run 2, the roc on PATH is X, only X-safe is installed in home2. The baked run (the code of today) runs the PATH file. The final run writes the .last-use of the twin and runs the twin.
c = "proxy/sf15-local-and-path"
log = read(c, "calls.log")
old = ("write_atomic $HOME2/.cache/roc/talon/path-roc.json\n"
       "canonical $HOME2/.cache $HOME2/.cache/roc\n"
       "exec $WORK/bin/roc check p2/main.roc\n")
new = ("write_atomic $HOME2/.cache/roc/talon/path-roc.json\n"
       "write_atomic $HOME2/.cache/roc/toolchains/%s/.last-use\n"
       "canonical $HOME2/.cache $HOME2/.cache/roc\n"
       "exec $HOME2/.cache/roc/toolchains/%s/roc check p2/main.roc\n") % (TWIN, TWIN)
write(c, "calls.log", swap(log, old, new))
