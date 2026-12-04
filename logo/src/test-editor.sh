#!/usr/bin/env bash
# Headless Chrome check of logo/editor.html: normal screenshot, ?test screenshot,
# and the ?test DOM (self-test log). Capped scope, no /tmp.
set -euo pipefail
ROOT=/home/george/dev/Karakatiza666/talon
OUT=$ROOT/.tmp/editor-test
mkdir -p "$OUT" "$ROOT/.tmp/tmp"
export TMPDIR=$ROOT/.tmp/tmp
chrome() {
  systemd-run --user --scope --quiet -p MemoryMax=6G -p MemorySwapMax=0 \
    timeout 120 google-chrome --headless=new --disable-gpu --hide-scrollbars \
    --allow-file-access-from-files --user-data-dir="$ROOT/.tmp/chrome-concept" "$@" 2>/dev/null
}
chrome --window-size=1300,900 --screenshot="$OUT/editor.png" "file://$ROOT/logo/editor.html" >/dev/null
chrome --window-size=1300,900 --screenshot="$OUT/editor-test.png" "file://$ROOT/logo/editor.html?test" >/dev/null
chrome --dump-dom "file://$ROOT/logo/editor.html?test" > "$OUT/editor-test.html"
python3 - "$OUT/editor-test.html" <<'PY'
import sys, re, html
s = open(sys.argv[1]).read()
m = re.search(r'<div id="test">(.*?)</div>', s, re.S)
print(html.unescape(m.group(1)) if m else 'no test output')
print(re.search(r'<title>(.*?)</title>', s).group(1))
PY
