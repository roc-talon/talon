#!/usr/bin/env bash
# Slice 325 survey: download the raw README of each repository of the registry (public reads only).
# Usage: research/slice-325/fetch-readmes.sh <out dir>
# Writes <out dir>/repos.txt and <out dir>/readmes/<owner>__<repo>.md (default branch).
set -euo pipefail
out=${1:?out dir}
mkdir -p "$out/readmes"
curl -s https://registry.roc-talon.org/v1/repos \
	| python3 -I -c "import json,sys; print('\n'.join(r['name'] for r in json.load(sys.stdin)['repos']))" > "$out/repos.txt"
while read -r name; do
	f="$out/readmes/${name/\//__}.md"
	[ -s "$f" ] && continue
	gh api "repos/$name/readme" -H "Accept: application/vnd.github.raw" > "$f" 2>/dev/null || { echo "no readme: $name"; rm -f "$f"; }
done < "$out/repos.txt"
ls "$out/readmes" | wc -l
