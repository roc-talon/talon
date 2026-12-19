#!/bin/sh
# build.sh: the CSS, the client, the Worker, in this order. Env: ROC (the compiler), BOINK (the boink binary), CFW (the unpacked
# roc-cloudflare-workers bundle, for js/), OPT (size or dev), CAP (a command prefix, one capped scope for each step).
set -e
cd "$(dirname "$0")"
OPT=${OPT:-size}
here=$PWD
# 1 CSS: the sources in, www/site.<hash>.css out. The name has the hash of the content.
mkdir -p out
$CAP "$here/node_modules/.bin/tailwindcss" --cwd "$here" -i "$here/styles/site.css" -o "$here/out/site.css" --minify
rm -rf dist # boink 0.0.5 leaves the files of older builds there
rm -f www/site.*.css
cp out/site.css "www/site.$(sha256sum out/site.css | cut -c1-8).css"
# 2 The client: boink writes dist/ (index.html with a <link> for each www/*.css, _boink/ with hashed names).
$CAP "$BOINK" build "--roc=$ROC" "--opt=$OPT" "$here/app.roc"
# 3 The Worker: server.roc embeds dist/index.html, so it is built after the client. roc exits with 2 when there are only warnings.
$CAP "$BOINK" build "--roc=$ROC" --target=wasm32 "--opt=$OPT" "--output=$here/app.wasm" "$here/server.roc" || [ $? -eq 2 ]
# 4 The shim and the entry file.
rm -rf .roc-cfw && cp -r "$CFW/js" .roc-cfw
$CAP node "$here/.roc-cfw/cli.mjs" sync --wasm "$here/app.wasm" --entry "$here/worker.js" --config "$here/wrangler.toml" --file "$here/server.roc"
