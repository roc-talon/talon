#!/usr/bin/env bash
# roc check of a package whose header names one or more URL deps; prints the result and the cache dirs made.
# Usage: q2check.sh ROC WORKDIR URL [URL...]   (fresh HOME and caches under WORKDIR; deps are named d1, d2, ...)
set -u
roc=$1; wd=$2; shift 2
[ -n "${KEEP:-}" ] || rm -rf "$wd"; rm -rf "$wd/app"; mkdir -p "$wd/home/.cache" "$wd/home/.config" "$wd/home/.local/share" "$wd/tmp" "$wd/app"
export HOME=$wd/home XDG_CACHE_HOME=$wd/home/.cache XDG_CONFIG_HOME=$wd/home/.config XDG_DATA_HOME=$wd/home/.local/share TMPDIR=$wd/tmp
deps=""; imports=""; i=0
for u in "$@"; do i=$((i + 1)); deps="$deps${deps:+, }d$i: \"$u\""; imports="${imports}import d$i.Hello as H$i\n"; done
printf 'package [X] { %s }\n' "$deps" > "$wd/app/main.roc"
printf "${imports}X := [].{\n\tx : Str\n\tx = H1.hi\n}\n" > "$wd/app/X.roc"
cd "$wd/app"
out=$(timeout 120 "$roc" check main.roc 2>&1); rc=$?
echo "rc=$rc"; echo "$out" | grep -v '^\s*$' | head -15
echo "cache dirs:"; ls -1 "$XDG_CACHE_HOME/roc/packages" 2>/dev/null | sed 's/^/  /'
