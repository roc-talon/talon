# 300 The roc proxy and an installed user-channel compiler

Phase: P2. Status: done, 2026-12-09. Type: bug fix. Rules: R-CH5, R-CH13, R-SO9.

## 1. Bug

| Item | Text |
| --- | --- |
| Symptom | The roc proxy said an installed user-channel compiler "is not installed" (exit 13). |
| When | The id came from `default-roc`, from `roc +<id>`, or from `ROC_TOOLCHAIN`. |
| Cause | `Proxy.roc` used `Launch.toolchains!`, which has no user builds, unless the project pin was a user id. |
| Fix | `Proxy.roc` always uses `Launch.toolchains_all!`. |

Ranks 4 and 6 still cannot pick a user build (`Pin.admits`, `Pin.selectable`).

## 2. Tests

| Scenario | Check |
| --- | --- |
| `compilers/px8-user-id-installed` | the installed user build runs |
| `compilers/px9-user-id-channel-removed` | the build runs when its channel is removed |
| `compilers/px10-user-id-not-installed` | control: a user id that is not installed still gives exit 13 |

## 3. Follow-up (not checked)

These files use `Launch.toolchains!` and may have the same fault:

| File | Line |
| --- | --- |
| `cli/lib/ProbeFlow.roc` | 79, 336 |
| `cli/lib/Fetch.roc` | 345 |
| `cli/lib/ToolBuild.roc` | 223 |

## 4. Verify

- Close run, 2026-12-09 (capped): check, fmt, selftest, l0, l2, l3 pass; `install/test.sh` 124 passed; TW20 budget warnings only.
