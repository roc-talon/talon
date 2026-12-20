#!/bin/bash
# The largest groups of the lambda-set solver, with their source lines (lambda-groups.py). No finished build is necessary: stop it after about 150 s.
# Usage: ROC_DEBUG=<Debug build of roc, with symbols> lambda-groups.sh <source dir with worker/ and packages/> <log>
# Run it in a capped scope. The log gets one line for each group with 8 or more occurrences.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
log=$(realpath -m "$2")
cd "$1/worker"
timeout "${LIMIT:-170}" gdb -q -batch -ex "set \$out = \"$log\"" -x "$here/lambda-groups.py" --args "$ROC_DEBUG" build --target=wasm32 --no-cache --opt=speed --output="$log.wasm" main.roc > "$log.out" 2>&1 || true
sort -k5 -n -r "$log" | head -20
