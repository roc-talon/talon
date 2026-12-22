# Slice 339: GNU shim race on macOS

## Problem

| Item | Fact |
|---|---|
| Seen on | macOS CI run 51005272305, `selftest "pass cases"`, case runner/fake-roc |
| Error | `$WORK/bin/roc: line 26: .../.work/gnu/cat: No such file or directory` |
| Cause | On macOS, `tests/run.sh` set `GNU_SHIM=$WORK/gnu` and called `make_gnu_shim`. `make_gnu_shim` (tests/lib.sh) does `rm -rf` on the dir, then links the GNU tools again. |
| Trigger | Two runs of `tests/run.sh` with the same `$WORK` overlap (the l3 step and selftest, or two selftest rows). One run deletes the links that a case of the other run uses. |

## Fix

| Item | Change |
|---|---|
| Dir | Each run of `tests/run.sh` uses `$WORK/gnu.$$`. |
| Cleanup | The run sets `trap 'rm -rf "$GNU_SHIM"' EXIT` in the same branch, so the dir goes away at exit. |
| Linux | No change. `GNU_SHIM` stays empty and no trap is set. |
| Other files | No change. `tests/lib.sh` and the scripts do not read `$WORK/gnu`. The `--case` children get `GNU_SHIM` from the environment and exit before the shim code. |

## Verify

| Check | Result |
|---|---|
| `bash -n tests/run.sh` | pass |
| Darwin branch with a fake `uname` and a fake gnubin dir (in `.tmp`) | the dir is `work/gnu.<pid>`, it has the links, and it is gone after exit |
| `scripts/test.sh selftest l2 l3` (capped) | selftest, l2, l3 pass; only the TW20 time-budget warnings show |
