#!/usr/bin/env python3
# Slice 338 helper (test agent): applies to an expected stderr only the note changes of a placed stderr (place_notes.py output).
# Other differences (work dir paths that the runner normalizes) keep the expected text. Usage: merge_notes.py <expected> <placed> > <new>
import difflib, sys
E = open(sys.argv[1]).read().split("\n")
A = open(sys.argv[2]).read().split("\n")
hidden = lambda l: l.startswith("note: ") and "hidden by min-release-age" in l and "It is not used yet." in l
false = lambda l: l.startswith("note: default-roc is not set, so ")
out = []
for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, E, A, autojunk=False).get_opcodes():
    e, a = E[i1:i2], A[j1:j2]
    if op == "equal":
        out += e
    elif op == "insert" and all(hidden(l) for l in a):
        out += a
    elif op == "delete" and all(false(l) for l in e):
        pass
    elif op == "replace" and all(false(l) for l in e) and all(hidden(l) for l in a):
        out += a
    else:
        out += e
sys.stdout.write("\n".join(out))
