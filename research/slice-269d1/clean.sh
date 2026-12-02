#!/usr/bin/env bash
# Slice 269d1: after UPDATE=1 under a work root that is not /tmp/talon-l2, take the machine paths out of the baked expect files (as anc_filter of tests/lib.sh does at compare time).
# Usage: research/slice-269d1/clean.sh <case dir> ...
for d in "$@"; do
    f=$d/expect/calls.log
    [ -f "$f" ] || continue
    sed -i -E -e '\#^list_dirs /(home|tmp)(/|$)#d' -e 's# /home/[^ ]*/talon\.toml##g' "$f"
done
