#!/usr/bin/env bash
# Slice 264b, second finding: time of `roc check main.roc` of the init app on an EMPTY package cache (the baseline of tln init).
# usage: research/slice-265/cold-check-time.sh <run-name>   (run <run-name> must have a toolchain: run repro.sh first)
. "$(dirname "$0")/env.sh" "$1"
C=$B/cold; mkdir -p "$C/work" "$C/xdg"; cp "$B/work/hello/main.roc" "$C/work/"
cd "$C/work" && XDG_CACHE_HOME=$C/xdg flock "$R/.tmp/heavy.lock" systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 120 "$B/cache/roc/toolchains/nightly-2026-11-27-f79ae91/roc" check main.roc
