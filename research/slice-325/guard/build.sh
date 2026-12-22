#!/usr/bin/env bash
# build.sh: the native probe from a copy of site/ -> .tmp/s325-guard/native/probe. Run it in a capped scope (machine rules).
set -euo pipefail
T=$(cd "$(dirname "$0")/../../.." && pwd); D=$T/.tmp/s325-guard/native; export TMPDIR=$T/.tmp/tmp
mkdir -p "$D/site"
rsync -a --delete --exclude .boink --exclude .wrangler --exclude node_modules --exclude dist --exclude out --exclude .roc-cfw --exclude '*.wasm' "$T/site/" "$D/site/"
rsync -a "$T/packages" "$D/"
cp "$T"/research/slice-325/guard/{probe,Guard}.roc "$D/site/"
"$T/.work/nightlies/nightly-2026-12-16-0107675/roc" build --opt="${OPT:-size}" --output="$D/probe" "$D/site/probe.roc"
