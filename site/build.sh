#!/bin/sh
# build.sh [css|client|server]: the CSS and the shell, the client, the Worker, in this order. No argument: all of them.
# Env: ROC (the compiler), BOINK (the boink binary), CFW (the unpacked roc-cloudflare-workers bundle, for js/),
# OPT (size or dev), CAP (a command prefix: one capped scope for each step).
set -e
cd "$(dirname "$0")"
here=$PWD
OPT=${OPT:-size}
part=${1:-all}
# The two `[ $? -eq 2 ]` below: roc exits with 2 when there are only warnings. They come from boink 0.0.5: its packages pin
# the 12-16 nightly, and its code for a template has an unused variable and a constant condition. The platform gives none.

# 1 The CSS and the shell. The names have the hash of the content, so they are served as immutable.
if [ "$part" = all ] || [ "$part" = css ] || [ "$part" = client ]; then
	mkdir -p out
	$CAP "$here/node_modules/.bin/tailwindcss" --cwd "$here" -i "$here/styles/site.css" -o "$here/out/site.css" --minify
	rm -f www/site.*
	css="site.$(sha256sum out/site.css | cut -c1-8).css"
	js="site.$(sha256sum shell/site.js | cut -c1-8).js"
	cp out/site.css "www/$css"
	cp shell/site.js "www/$js"
	sed "s#@CSS@#$css#; s#@JS@#$js#" shell/index.html > www/index.html
fi
# 2 The client: boink writes dist/ (index.html and _boink/ with hashed names).
if [ "$part" = all ] || [ "$part" = client ]; then
	rm -rf dist # boink 0.0.5 leaves the files of older builds there
	$CAP "$BOINK" build "--roc=$ROC" "--opt=$OPT" "$here/app.roc" || [ $? -eq 2 ]
fi
# 3 The Worker: server.roc embeds dist/index.html, so it is built after the client.
if [ "$part" = all ] || [ "$part" = server ]; then
	$CAP "$BOINK" build "--roc=$ROC" --target=wasm32 "--opt=$OPT" "--output=$here/app.wasm" "$here/server.roc" || [ $? -eq 2 ]
	# 4 The shim and the entry file.
	rm -rf .roc-cfw && cp -r "$CFW/js" .roc-cfw
	$CAP node "$here/.roc-cfw/cli.mjs" sync --wasm "$here/app.wasm" --entry "$here/worker.js" --config "$here/wrangler.toml" --file "$here/server.roc"
fi
