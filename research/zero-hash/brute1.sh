#!/usr/bin/env bash
# Run roc bundle on a small package with a varying comment until the BLAKE3 starts with a zero byte.
# Usage: brute1.sh ROC WORKDIR MAX_TRIES MAX_SECONDS
# Writes WORKDIR/log.txt: try, name, name length. Keeps the first hit as WORKDIR/hit/<name>.tar.zst.
set -u
roc=$1; wd=$2; max=$3; secs=$4
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$wd/pkg" "$wd/hit"; cd "$wd/pkg" || exit 1
printf 'Hello := [].{\n\thi : Str\n\thi = "hi"\n}\n' > Hello.roc
end=$(( $(date +%s) + secs ))
for ((i = 1; i <= max; i++)); do
  [ "$(date +%s)" -ge "$end" ] && { echo "time limit at try $i"; exit 3; }
  printf 'package [Hello] {}\n# try %d\n' "$i" > main.roc
  rm -f ./*.tar.zst
  name=$("$roc" bundle main.roc Hello.roc 2>&1 | sed -n 's/^Created: //p')
  [ -n "$name" ] || { echo "bundle failed at try $i"; exit 2; }
  hex=$(node "$here/b3.mjs" "$name" | cut -d' ' -f2)
  echo "$i $name ${#name} ${hex:0:4}" >> "$wd/log.txt"
  if [ "${hex:0:2}" = 00 ]; then cp "$name" "$wd/hit/"; cp main.roc Hello.roc "$wd/hit/"; echo "hit at try $i: $name hex $hex"; exit 0; fi
done
echo "no hit in $max tries"; exit 1
