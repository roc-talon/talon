# Isolated env for the reify own-pin e2e check. Source it. No real HOME, no tokens.
T=/home/george/dev/Karakatiza666/talon
E=$T/.tmp/reify-e2e
REIFY=$T/.tmp/reify-artifact/roc_nightly-reify-linux_x86_64-2026-12-08-2ceefc5/roc
TLN=$E/bin/tln
unset GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN GITHUB_ENTERPRISE_TOKEN TALON_REGISTRY TALON_NIGHTLY TALON_SAFE_ROC TALON_AUTO_INSTALL TALON_INTERACTIVE TALON_PROXY TALON_BIN_DIR TALON_SHARE_ASKED
export HOME=$E/home
export XDG_CACHE_HOME=$E/xdg-cache
export XDG_CONFIG_HOME=$E/xdg-config
export XDG_DATA_HOME=$E/xdg-data
export XDG_STATE_HOME=$E/xdg-state
export ROC_CACHE_DIR=$E/xdg-cache/roc
export TMPDIR=$E/tmp
export GIT_CONFIG_GLOBAL=$E/home/.gitconfig
export PATH=$E/pathbin:/usr/bin:/bin
mkdir -p "$HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$TMPDIR" "$E/pathbin"
[ -e "$E/pathbin/roc" ] || ln -s "$REIFY" "$E/pathbin/roc"
touch "$GIT_CONFIG_GLOBAL"
# cap: run <cmd...>
cap() { flock "$T/.tmp/heavy.lock" systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$@"; }
# r <label> <cmd...>: run capped, print the command, exit code and output
r() { local l=$1; shift; echo "### $l: $*"; cap "$@" > "$E/out.$$" 2>&1; local c=$?; cat "$E/out.$$"; echo "### exit=$c"; echo; }
