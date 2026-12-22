#!/usr/bin/env python3
# Slice 338 part 2 helper (test agent, Q742 scope of 2026-12-22): reads the stderr of a prototype run where
#   "@@338R note: ..." is the hidden note at the pick of `RocInstall.offer_line!` (`@latest`),
#   "@@338D" marks the end of the download in `roc update` (RocManage.update_fetch!, Take + Download),
#   "@@338K" marks a `roc update` with no download (Kept, Present),
#   "@@338S note: ..." is the hidden note of `RocInstall.latest!` (`tln setup`, step 13b).
# Writes the stderr the design wants: an R note goes to the place of the next D of the same run; an R followed by K
# (or by nothing: another command) is dropped; an S note stays in place. Usage: place_update_notes.py <stderr> > <new>
import sys
out, pending = [], None
for line in open(sys.argv[1]).read().split("\n"):
    if line.startswith("@@338R "):
        pending = line[len("@@338R "):]
        continue
    if line == "@@338D":
        if pending is not None:
            out.append(pending)
        pending = None
        continue
    if line == "@@338K":
        pending = None
        continue
    if line.startswith("@@338S "):
        out.append(line[len("@@338S "):])
        continue
    out.append(line)
sys.stdout.write("\n".join(out))
