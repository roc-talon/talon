#!/usr/bin/env bash
# TEST CHECK ONLY (slice 269b test agent): runs tests/unit/ReleasesTest.roc against a COPY of cli/lib with proto.roc.txt pasted in, to find errors of the test.
# Usage (repo root, in a capped scope): research/slice-269b/test-check/run.sh
set -eu
. scripts/env.sh
C=$PWD/.tmp/slice-269b/check
rm -rf "$C"; mkdir -p "$C/cli" "$C/tests/unit" "$C/packages"
cp -a cli/lib "$C/cli/lib"; cp -a packages/. "$C/packages/"; cp -a tests/fixtures "$C/tests/fixtures"
cp tests/unit/ReleasesTest.roc tests/unit/l0-10.roc "$C/tests/unit/"
N=$C/cli/lib/Nightlies.roc
# the block of `Nightlies :: [].{` ends at the first line that is exactly `}`
python3 -I - "$N" research/slice-269b/test-check/proto.roc.txt research/slice-269b/test-check/helpers.roc.txt <<'PY'
import sys
n, proto, helpers = sys.argv[1:4]
s = open(n).read()
s = s.replace("import Text\n", "import Text\nimport PinOrder\n", 1)
i = s.index("\n}\n")
s = s[:i] + "\n" + open(proto).read() + s[i:] + open(helpers).read()
open(n, "w").write(s)
PY
"$ROC" test "$C/tests/unit/l0-10.roc" --no-cache
