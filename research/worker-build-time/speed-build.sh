#!/bin/bash
# The time of each compiler phase in an optimized build of the Worker, and the load of the machine.
# Usage: ROC_WORKER=<roc> speed-build.sh <source dir with worker/ and packages/> <out.wasm>
# Run it in a capped scope. A copy of an old commit: git archive <commit> worker packages | tar -x -C <dir>
set -eu
out=$(realpath -m "$2")
cd "$1/worker"
/usr/bin/time -f "wall %e s, user %U s, sys %S s, rss %M KB" "$ROC_WORKER" build --target=wasm32 --no-cache --opt=speed --timings --output="$out" main.roc > "$out.log" 2>&1 || { tail -20 "$out.log"; exit 1; }
grep -E 'Shared Lambda-Set Solving|LLVM Optimize|^wall' "$out.log"
uptime
