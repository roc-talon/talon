# 311 `--allow-downloads` answers the unpack download of `tool install` and `x`

Phase: P2. Status: code (green except 2 help baselines), 2026-12-11. Design: Q719. Rules: R-FL12, R-NI5, R-NI8, R-DL5, R-FE4, R-T30.

## 1. Scope

| Command | `--allow-downloads` | Answers |
| --- | --- | --- |
| `tool install`, `x` | now allowed | the unpack download of a bundle (R-FE4, R-NI5). NOT the pin download (R-NI8) |
| `tool update`, `tool rebuild` | allowed before (Q679) | the unpack download now too |
| Project-tool paths (`ToolsPlan.build_env`, `add --tool`, `install` with project tools) | no change | the flag answers both (the user kept "answers both") |

The pin prompt keeps `--roc pinned`, `--roc installed`, `TALON_AUTO_INSTALL=yes` and `--yes`.

## 2. Tests

| Layer | Case | State |
| --- | --- | --- |
| L0 | `ArgsTest.roc` (expect near line 165), `FlagtableTest.roc` | green |
| L2 | `tool/q719-ti-allow-unpack`, `q719-ti-unpack-then-pin`, `q719-ti-pin-unanswered`, `q719-tu-unpack`, `q719-tr-unpack`; `x/q719-x-allow-unpack`, `q719-x-unpack-then-pin` | green |

## 3. Code change

| File | Change |
| --- | --- |
| `cli/lib/Args.roc` | `--allow-downloads` is allowed for `tool install` and `x` |
| `cli/lib/ToolFlow.roc` | `downloads_of` reads `--allow-downloads` from `args.options` (`allow: Ok(Yes)`), as `Init.downloads_of`. Comment updated. ToolCompiler, ToolCompilerFlow and `Consent.tool_want` are not changed |

## 4. Open point

`Help` builds the flag list from `Args.allowed`. The help of `tool install` and `x` now lists `--allow-downloads` (same text as other commands). The baselines `help/hp1-command-help` and `help/sy14-synonym-help` do not have the lines: they need a human decision and an update by the test agent (TW18).
