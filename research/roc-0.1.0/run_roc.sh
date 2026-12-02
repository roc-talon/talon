#!/usr/bin/env bash
# Runs a downloaded roc binary with a clean environment. All state goes under .tmp/roc-0.1.0/home.
# Usage: research/roc-0.1.0/run_roc.sh <roc-binary> <args...>   (run from the repo root)
set -u
R=$PWD/.tmp/roc-0.1.0/home
bin=$1; shift
mkdir -p "$R"/{cache,config,data,state,xdg,tmp}
exec env -i PATH=/usr/bin:/bin HOME="$R" XDG_CACHE_HOME="$R/cache" XDG_CONFIG_HOME="$R/config" \
  XDG_DATA_HOME="$R/data" XDG_STATE_HOME="$R/state" XDG_RUNTIME_DIR="$R/xdg" TMPDIR="$R/tmp" \
  ROC_CACHE_DIR="$R/cache/roc" "$bin" "$@"
