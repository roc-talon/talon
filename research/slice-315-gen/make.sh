#!/usr/bin/env bash
# Slice 315: make the L2 cases tool/np*: fixtures (gen_l2.py), the baked analogs (today's code, pinned apps), the one case that today's code bakes itself (np6), and the expected files (derive_l2.py).
# Run from the repo root, inside a capped scope (the harness builds the L2 test app). The expected files are read by hand after this (TW21).
set -eu
cd "$(dirname "$0")/../.."
python3 research/slice-315-gen/gen_l2.py
CASES=$PWD/.tmp/analog/tool UPDATE=1 tests/commands/run.sh > .tmp/analog-bake.log 2>&1 || { cat .tmp/analog-bake.log; exit 1; }
UPDATE=1 tests/commands/run.sh tool/np6-u7-pinned tool/np6b-u7-pinned-registry tool/np0-guard-pin > .tmp/np6-bake.log 2>&1 || { cat .tmp/np6-bake.log; exit 1; }
python3 research/slice-315-gen/derive_l2.py
python3 research/slice-315-gen/gen_update.py
