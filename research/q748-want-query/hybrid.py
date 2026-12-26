#!/usr/bin/env python3
# Slice 347 (Design Q748): build expect/calls.log of a want case from two runs of the L2 app:
# `proto` (the want written as `install <name>@<range>`, the path of `tln add`) for the registry runs,
# `today` (the code of be07062df) for the `--registry direct` and `--offline` runs. A stop run of
# `direct`/`--offline` is cut before the first `random` line after its index read (the stop comes before any header read).
# Usage: hybrid.py <commands> <today calls.log> <proto calls.log> <out> [stop run numbers, 1-based ...]
import sys
def runs(path):
    out, cur = [], None
    for line in open(path).read().splitlines():
        if line == "args":
            cur = []; out.append(cur)
        cur.append(line)
    return out
cmds = [c for c in open(sys.argv[1]).read().splitlines() if c.strip()]
today, proto = runs(sys.argv[2]), runs(sys.argv[3])
stops = {int(x) for x in sys.argv[5:]}
assert len(today) == len(proto) == len(cmds), (len(today), len(proto), len(cmds))
res = []
for i, c in enumerate(cmds, 1):
    local = "--registry direct" in c or "--offline" in c
    seg = today[i-1] if local else proto[i-1]
    if local and i in stops:
        idx = [k for k, l in enumerate(seg) if l.startswith("http_get https://api.github.com/repos/") and "releases" in l or "/index/registry/" in l and l.startswith("read_files")]
        last = idx[-1]
        cut = next(k for k in range(last, len(seg)) if seg[k] == "random")
        seg = seg[:cut]
    res.extend(seg)
open(sys.argv[4], "w").write("\n".join(res) + "\n")
