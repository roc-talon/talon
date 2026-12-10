#!/usr/bin/env bash
# Makes fake GitHub routes for acme/forkpin: releases of a default app (no platform) whose header pins the reify fork tag.
# Usage: mk-fake-tool.sh <routes dir> <roc> <pin> <version>@<published>...
set -e
out=$1 roc=$2 pin=$3; shift 3
repo=acme/forkpin
mkdir -p "$out/api/repos/$repo"
list=
for spec in "$@"; do
  v=${spec%%@*} pub=${spec#*@}
  src=$out/../src/$v; rm -rf "$src"; mkdir -p "$src" "$out/../bundles"
  printf 'app [main!] { roc: "%s" }\n\n# %s %s\nmain! = |_args| {\n\techo!("forkpin %s\\n")\n\tOk({})\n}\n' "$pin" "$repo" "$v" "$v" > "$src/main.roc"
  hash=$(cd "$src" && "$roc" bundle main.roc --output-dir "$out/../bundles" | sed -n 's/^Created: .*\/\(.*\)\.tar\.zst$/\1/p')
  mkdir -p "$out/dl/$repo/releases/download/$v"
  cp "$out/../bundles/$hash.tar.zst" "$out/dl/$repo/releases/download/$v/"
  item="{\"tag_name\":\"$v\",\"draft\":false,\"prerelease\":false,\"published_at\":\"$pub\",\"assets\":[{\"name\":\"$hash.tar.zst\",\"size\":1000,\"browser_download_url\":\"https://github.com/$repo/releases/download/$v/$hash.tar.zst\"}]}"
  list=${list:+$list,}$item
  echo "$v $hash"
done
printf '[%s]\n' "$list" > "$out/api/repos/$repo/releases?per_page=100"
