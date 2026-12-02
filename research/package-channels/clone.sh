#!/bin/sh
# Blobless bare clones (git protocol, no API quota) of the surveyed repositories.  clone.sh owner/repo...
cd "$(dirname "$0")/../.." || exit 1
for r in "$@"; do d=.tmp/package-channels/git/$(echo "$r" | tr / _)
 [ -d "$d" ] || GIT_TERMINAL_PROMPT=0 git -c core.hooksPath=/dev/null clone -q --bare --filter=blob:limit=200k "https://github.com/$r" "$d" || echo "FAIL $r"
done
