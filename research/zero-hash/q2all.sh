#!/usr/bin/env bash
# All header-URL cases of question 2 and 4 for one roc. The server on 127.0.0.1:18765 serves .tmp/zero-hash/srv.
# Usage: q2all.sh ROC OUTDIR
set -u
roc=$1; out=$2; here=$(cd "$(dirname "$0")" && pwd)
read s1 s2 c < "$here/../../.tmp/zero-hash/srv/names.txt"
U=http://127.0.0.1:18765/0.0.1
n=0
one() { n=$((n + 1)); echo "== case $n: $*"; "$here/q2check.sh" "$roc" "$out/c$n" "$@" | sed 's/^/   /'; }
seq2() { n=$((n + 1)); echo "== case $n (two runs, one cache): $1 THEN $2"; "$here/q2check.sh" "$roc" "$out/c$n" "$1" | sed 's/^/   1: /'; KEEP=1 "$here/q2check.sh" "$roc" "$out/c$n" "$2" | sed 's/^/   2: /'; }
# zero-byte names
one $U/$s1.tar.zst
one $U/1$s1.tar.zst
one $U/11$s1.tar.zst
one $U/$s2.tar.zst
one $U/1$s2.tar.zst
one $U/11$s2.tar.zst
one $U/111$s2.tar.zst
one $U/2$s1.tar.zst
one $U/z$s1.tar.zst
one $U/$s1.tar.zst $U/1$s1.tar.zst
seq2 $U/$s1.tar.zst $U/1$s1.tar.zst
seq2 $U/1$s1.tar.zst $U/$s1.tar.zst
# prefixes, normal hash
for w in engine- roc_x_ a.b. - roc-blueprint-core- v9- x9- zz; do one $U/$w$c.tar.zst; done
one $U/$c.tar.zst $U/engine-$c.tar.zst
seq2 $U/engine-$c.tar.zst $U/roc_x_$c.tar.zst
# prefix plus zero-byte hash
one $U/engine-$s1.tar.zst
one $U/engine-1$s1.tar.zst
one $U/v9-$s1.tar.zst
one $U/x9-1$s1.tar.zst
# no .tar.zst on the URL (the file is not there: shows only the parse)
one $U/$c
