# Real reify build: own pin and tln commands (2026-12-10)

| Item | Value |
|---|---|
| Build | `nightly-reify-2026-12-08-2ceefc5`: CI artifact 16426910068 of Karakatiza666/roc-reify-nightlies run 48580730160, linux x86_64, from fork commit `2ceefc55a` |
| Newest published reify release | `nightly-reify-2026-11-30-dcc7c46` (it cannot read its own pin) |
| tln | built from `99505de7` (reports 0.0.4) |
| Isolation | HOME, XDG dirs and caches under `.tmp/reify-e2e/`; scripts `env.sh`, `m.sh`, `shim-path-roc.sh` in this dir |

## Results

| Check | Result |
|---|---|
| `roc check` / `build` / run with its own tag in the app header | pass |
| Older reify tag in the header | warns `roc version mismatch`, exit 2 (fork design) |
| Other channel or official nightly tag | no warning (fork design) |
| Bad channel name | refused, exit 1 |
| `roc fmt` | moves an older same-channel pin, keeps other channels |
| `roc bundle` / `unbundle` of a fork-pinned package | pass |
| `tln roc use` on app, default app, package (R-PH8) | pass: tag in the header, or the `[toolchain] roc` key and a table for a package |
| `tln upgrade roc`, no pin or pinned | pass: `nothing to change` / `... is the newest` |
| `tln roc use reify-nightly` | downloads 11-30, which cannot read its own pin, exit 11 (fork fault, tln is correct) |
| Proxy `roc check` / `run` / `build` / `fmt` in a pinned app | pass, the PATH fork build ran |
| basic-cli 0.28.1 app: `roc use` + `verify` | pass |
| `list`, `verify`, `probe`, `add`, `remove`, `install`, `update`, `outdated`, `why`, `path`, `patch`, `audit`, `run`, `cache gc/list/clean` (dry runs), package `verify` / `probe` | work, only the fork build was used |
| `roc install` / `roc default` by tag; fork pin with official roc on PATH | blocked: needs the release |
| `tool install` / `update` / `rebuild`, `x` | blocked: no GitHub app with a fork pin, no release |
| `publish` | not run (refused by the permission check); R-PUB4 item 13 expects exit 2 |
| bare `tln upgrade` | **fails (Talon bug 1)** |

## Bug 1: bare `tln upgrade` with a user-channel pin

| Item | Detail |
|---|---|
| Commands | `tln upgrade`, `tln upgrade semver roc`, `tln upgrade --dry-run` |
| Where | app with the header pin; app with no pin and the fork on PATH; package with `[toolchain] roc = "=nightly-reify-..."` |
| Expected | the compiler part acts as `upgrade roc` (R-CH15, R-PH8, Q709 Q3) and the packages move |
| Actual | exit 10, `error[no_tuple]: no compiler release is in [toolchain] roc (*)`. With official 0.1.0 on PATH: `nothing to change` |
| Cause | `cli/lib/Upgrade.roc` `run!` takes the user-pin path only when `opts.names == ["roc"]` |

## Notes (as designed)

- With the 11-30 build, `tln verify` says `build: passed` although `roc build` exits 1: the baseline has the same error (R-BL5).
- `roc use --json` with nothing to write gives `"check":"passed"` with `probes: 0`.
