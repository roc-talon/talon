#!/usr/bin/env bash
# Slice 325 (Design Q731 (2)): copy the Markdown parser of Boink's plugin into a vendored package.
#
# Usage: research/slice-325/vendor-boink-markdown.sh <out dir> [tag]
#   <out dir>  for the site: site/vendor/boink-markdown (the code slice moves this script to scripts/)
#   tag        a tag of Karakatiza666/roc-boink, default 0.0.6
#
# It copies the 6 parser files of plugins/markdown UNCHANGED (public reads with `gh api`), the
# licence of Boink, and writes SOURCE.md: the repository, the tag, the commit, and the sha256 of
# each copied file. It never writes main.roc or the modules that Talon adds (Md.roc, Tree.roc,
# Autolink.roc): those are Talon files in the same directory, kept by this script.
# Check mode: `CHECK=1 ... <out dir> [tag]` exits 1 when a copied file differs from the tag.
set -euo pipefail
out=${1:?out dir}
tag=${2:-0.0.6}
repo=Karakatiza666/roc-boink
files=(Block.roc Entity.roc Hole.roc Inline.roc Out.roc Tag.roc)

commit=$(gh api "repos/$repo/commits/$tag" --jq .sha)
mkdir -p "$out"
tmp=$(mktemp -d "${TMPDIR:?set TMPDIR to <repo>/.tmp/tmp}/vendor.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

get() { gh api "repos/$repo/contents/$1?ref=$commit" -H "Accept: application/vnd.github.raw" > "$2"; }

for f in "${files[@]}"; do get "plugins/markdown/$f" "$tmp/$f"; done
get LICENSE "$tmp/LICENSE"

if [ "${CHECK:-}" = 1 ]; then
	bad=0
	for f in "${files[@]}" LICENSE; do cmp -s "$tmp/$f" "$out/$f" || { echo "differs from $tag: $f"; bad=1; }; done
	exit $bad
fi

for f in "${files[@]}" LICENSE; do cp "$tmp/$f" "$out/$f"; done
{
	echo "# Vendored: the Markdown parser of Boink"
	echo
	echo "| Item | Value |"
	echo "| --- | --- |"
	echo "| Source | https://github.com/$repo, \`plugins/markdown\` |"
	echo "| Tag | $tag |"
	echo "| Commit | $commit |"
	echo "| Licence | UPL-1.0 (\`LICENSE\`). \`Entity.roc\` holds the table of named character references of the WHATWG HTML Standard, CC BY 4.0, Copyright WHATWG (Apple, Google, Mozilla, Microsoft), https://creativecommons.org/licenses/by/4.0/ (changed in form; see the comment in the file) |"
	echo "| Why | Design Q731 (2): the site uses this copy until a Boink release has the package \`boink-markdown\` |"
	echo
	echo "Copied files (unchanged, do not edit; run the script again for a new tag):"
	echo
	echo "| File | sha256 |"
	echo "| --- | --- |"
	for f in "${files[@]}" LICENSE; do echo "| $f | $(sha256sum "$out/$f" | cut -d' ' -f1) |"; done
	echo
	echo "Talon files in this directory (not from Boink): main.roc, Md.roc, Tree.roc, Autolink.roc, tests/."
} > "$out/SOURCE.md"
echo "vendored $repo@$tag ($commit) into $out"
