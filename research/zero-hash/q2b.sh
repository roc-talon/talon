#!/usr/bin/env bash
# Extra header cases (two names of one hash, other URL ids) and roc unbundle cases, for one roc.
# Usage: q2b.sh ROC OUTDIR
set -u
roc=$1; out=$2; here=$(cd "$(dirname "$0")" && pwd); Z=$here/../../.tmp/zero-hash
read s1 s2 c < "$Z/srv/names.txt"
U=http://127.0.0.1:18765/0.0.1
n=100
one() { n=$((n + 1)); echo "== case $n: $*"; "$here/q2check.sh" "$roc" "$out/c$n" "$@" | sed 's/^/   /'; }
one $U/$s1.tar.zst $U/engine-1$s1.tar.zst
one $U/engine-$s1.tar.zst $U/x9-1$s1.tar.zst
one $U/$s2.tar.zst $U/v9-11$s2.tar.zst
one $U/$c.tar.zst $U/$c.tar.zst
# roc unbundle: each file name in its own fresh dir
H1=$(ls "$Z"/brute1-n1127/hit/*.tar.zst); H2=$(ls "$Z"/raw2/*.tar.zst); C=$(ls "$Z"/raw0/*.tar.zst)
export HOME=$out/uh XDG_CACHE_HOME=$out/uh/.cache XDG_CONFIG_HOME=$out/uh/.config XDG_DATA_HOME=$out/uh/.local/share TMPDIR=$out/uh/tmp
mkdir -p "$TMPDIR"
for spec in "H1 $s1" "H1 1$s1" "H1 11$s1" "H2 $s2" "H2 1$s2" "H2 11$s2" "H2 111$s2" "H2 1111$s2" "C $c" "C engine-$c" "C 1$c" "H1 engine-$s1"; do
  set -- $spec; src=${!1}; name=$2; n=$((n + 1)); d=$out/u$n; rm -rf "$d"; mkdir -p "$d"; cp "$src" "$d/$name.tar.zst"
  echo "== unbundle $n: $name.tar.zst (${#name} chars)"; (cd "$d" && timeout 60 "$roc" unbundle "$name.tar.zst" 2>&1 | head -4 | sed 's/^/   /'; echo "   rc=${PIPESTATUS[0]}"; echo "   dirs: $(find . -mindepth 1 -maxdepth 1 -type d -printf '%f ')")
done
