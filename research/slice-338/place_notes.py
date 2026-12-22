#!/usr/bin/env python3
# Slice 338 helper (test agent): reads the stderr of a prototype run, where the hidden-newer note was printed with the marker
# "@@338 " at the time of the pick, and writes the stderr that the design wants: the note right after the download line of
# that pick, no note when the pick was not downloaded (a refusal), and no false R-SO24 case 3 note right after the download line.
# Usage: place_notes.py <actual stderr> > <new stderr>
import re, sys
lines = open(sys.argv[1]).read().split("\n")
out = []
pending = None  # (note text, index in out where the marker stood)
i = 0
def flush_drop():
    global pending
    pending = None
for line in lines:
    if line.startswith("@@338 "):
        if pending is not None:
            # a second pick before a download line: the first pick was not downloaded, or was drawn (no line)
            out.insert(pending[1], pending[0]); 
        pending = (line[len("@@338 "):], len(out))
        continue
    m = re.match(r"^downloading (\S+) \(.*\), the default compiler$", line)
    if m and pending is not None:
        out.append(line)
        out.append(pending[0])
        pending = None
        continue
    if pending is not None and (line.startswith("tln: error") ):
        pending = None  # refused: no download, no note
    out.append(line)
if pending is not None:
    out.insert(pending[1], pending[0])
# part 1: drop the false note right after a download line of the same id (and after an inserted hidden note)
res = []
for idx, line in enumerate(out):
    m = re.match(r"^note: default-roc is not set, so (\S+), the newest installed compiler", line)
    if m:
        prev = [l for l in res[-2:]]
        hit = any(re.match(r"^downloading %s \(.*\), the default compiler$" % re.escape(m.group(1)), p) for p in prev)
        if hit:
            continue
    res.append(line)
sys.stdout.write("\n".join(res))
