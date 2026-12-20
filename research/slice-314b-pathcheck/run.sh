#!/usr/bin/env bash
# Slice 314b, the separate check: the released tln (default: ~/.local/bin/tln, v0.0.5) installs a tool whose bundle has a path entry and a roc: pin.
# Runs the one case of scenarios/ with the L3 runner (fake HTTP, real `roc unbundle`, a fake compiler that runs the real `roc check` in the unpacked package dir).
# Usage: research/slice-314b-pathcheck/run.sh   (from the repo root; ROC = the pinned roc of the case, nightly-2026-10-14-38a3029)
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
cd "$ROOT"
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p "$TMPDIR"
export ROC=${ROC:-$ROOT/.work/nightlies/nightly-2026-10-14-38a3029/roc}
export TLN=${TLN:-$HOME/.local/bin/tln}
export BWRAP=${BWRAP:-0} SCENARIOS=$ROOT/research/slice-314b-pathcheck/scenarios
exec tests/run.sh "$@"
