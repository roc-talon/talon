# 307 Plain form of a canonical path on Windows

Phase: P2. Status: tests (red, waiting for the human review), 2026-12-10. Design: Q717. Rules: R-PX6, R-LY10, R-PD9 (also R-LY5, R-CR1).

Reason: on Windows, `Path.canonicalize` gives the verbatim form `\\?\D:\...`. Talon gave that form to roc in `XDG_CACHE_HOME` and `ROC_CACHE_DIR`. roc then computes a relative platform dir that does not resolve, and `tln tool install` stops with "missing files directory" (exit 11, roc-boink run 48545178569).

## 1. The rule (Design Q717)

| Input | Result |
|---|---|
| `\\?\D:\a\b` | `D:\a\b` |
| `\\?\UNC\srv\sh\x` | `\\srv\sh\x` |
| `\\.\pipe\x` (device path) | not changed |
| a plain path, a POSIX path | not changed |

| Where | What |
|---|---|
| Each result of `Fx.canonical!` (`RealFiles.canonical!`) and the path of the `tln` file (`Env.exe_path!`, `RealFiles` line 175) | Plain form. So no canonical path in Talon has the prefix. |
| A user value with the prefix (`XDG_CACHE_HOME=\\?\D:\c`) | Same strip, before the lexical steps. The R-LY10 absolute check runs on the text after the strip. |
| Path longer than 260 characters | No special case. |
| An old R-PD9 record of 0.0.4 with the `\\?\` form | Not changed, not matched. It stays a separate record until GC removes it as old. |

## 2. Names that the code agent makes

| Item | Expected |
|---|---|
| `Text.plain : Str -> Str` in `cli/lib/Text.roc` | Pure text function: the plain form of a path (table 1). No file system call. Tests: `tests/unit/TextplainTest.roc`. |
| `Roots.from_env_on(Windows, env)` (`windows_roots`) | Calls `Text.plain` on the value of each root variable (`XDG_CACHE_HOME`, `LOCALAPPDATA`, `APPDATA`, `HOME`, `ROC_CACHE_DIR`) before `windows_absolute` and before the `\` at the end is dropped. |
| `RealFiles.canonical!` and the exe path of `RealFiles` | Call `Text.plain` on each result. |

Not stubbed: the test agent writes no production code in this slice (the brief). So the L0 driver `l0-1` does not compile until `Text.plain` exists. That is the red of `TextplainTest`.

## 3. Tests

| Layer | Case | Rules | Checks | State |
|---|---|---|---|---|
| L0 | `tests/unit/TextplainTest.roc` (driver `l0-1.roc`, 1 expect, 27 rows) | R-PX6 Q717 | 27 rows: drive path, lower case drive, drive root, drive only, UNC path, UNC share only, device path, plain drive path, plain UNC, `C:/...` with `/`, POSIX, relative, empty text, a `\\?\` in the middle stays, the function twice, UNC in lower and mixed case, and the texts that stay (prefix alone, UNC alone, empty server, Volume, GLOBALROOT, `//?/D:/a`, `UNCX`) | red: `lib.Text.plain does not exist` (compile error of the driver `l0-1`) |
| L0 | `tests/unit/RootsTest.roc`, last expect (driver `l0-8.roc`) | R-LY10 R-PX6 R-LY5 R-CR1 Q717 | `Roots.from_env_on(Windows, ...)`: `XDG_CACHE_HOME` with drive prefix, with UNC prefix, with prefix and `\` at the end, with prefix and lower case drive, prefix and not absolute after the strip (`\\?\x\y`: the next variable applies); `ROC_CACHE_DIR` with the 2 prefixes; `LOCALAPPDATA` and `APPDATA` with the prefix; a device path in `XDG_CACHE_HOME` (guard, green) | red: the roots keep the prefix (`\\?\D:\c\roc`); the not-absolute row also |
| L0 | `tests/unit/ProjectsTest.roc`, expect before "R-TF3" (driver `l0-1.roc`) | R-PD9 R-PX6 Q717 | A `projects.json` with the record `\\?\D:\p\main.roc` (JSON text `\\\\?\\D:\\p\\main.roc`): the plain path `D:\p\main.roc` is a new entry, the old record keeps its path and time; the next run sets the time of the plain entry only | green now (guard), run alone: 4 of 4 expects pass |
| L2 | `tests/commands/cases/tool/px307-verbatim-cache-env` | R-PX6 R-LY10 R-LY5 R-CR1 | Run 1 of `tool/dx2-source-windows` (`tool update talon --from-source`, fake Windows) with `XDG_CACHE_HOME=\\?\C:/u1/AppData/Local` and `ROC_CACHE_DIR=\\?\C:/u1/AppData/Local\roc`. The expected files are the ones of dx2 run 1 (same `calls.log`, tree and stderr; stdout has the new command line): the cache root is `C:/u1/AppData/Local\roc`, the `canonical` call and the build probe env (`XDG_CACHE_HOME=C:/u1/AppData/Local ROC_CACHE_DIR=C:/u1/AppData/Local\roc`) have no prefix | red: every path has `\\?\` (`list_dirs \\?\C:/u1/...`), the build stops (exit 2, no compiler at the wrong dir) |

Red output (2026-12-10, `scripts/env.sh` roc 0.1.0, capped): `roc test tests/unit/l0-1.roc` gives `lib.Text.plain does not exist` for each row. `roc test tests/unit/l0-8.roc` gives 1 failed expect (RootsTest, the new one); the `bad` list shows `Ok(("\\\\?\\D:\\c\\roc", ...))` against `Ok(("D:\\c\\roc", ...))`. `tests/commands/run.sh px307`: FAIL, the diff of `calls.log` and stdout as above.

## 4. What the tests cannot show (decision D3)

The L2 fake `canonical!` (`tests/commands/FakeFiles.roc`) gives the path as it is. A canonical result with the prefix cannot come from it, for this reason: Q717 puts the strip in the real `Fx` (`RealFiles.canonical!`, the exe path). The `Fx` contract is then "a canonical path never has the prefix", and a fake that gives the prefix would break the contract. So these parts of the brief have no L2 case:

| Part | Status |
|---|---|
| The child env gets the plain `XDG_CACHE_HOME` and `ROC_CACHE_DIR` from a verbatim `canonical!` result | not testable in L2. The user-value case above covers the same child env (the user value is stripped in `Roots`) |
| The `--file` project dir as cwd is plain | not testable in L2 (same reason). Windows CI only |
| The exe path | `Env.exe_path!` is only in the real `Fx` |
| The strip in `RealFiles.canonical!` | `Text.plain` is tested in L0. The call in `RealFiles` is a check on `windows-latest` (`tln tool install` of the roc-boink run) |

## 5. Decisions of the user (2026-12-10, Design Q717)

| # | Decision | Test |
|---|---|---|
| D1 | `Text.plain` changes only `\\?\X:...` (a drive letter of any case) to `X:...`, and `\\?\UNC\server\...` (`UNC` in any case, a server that is not empty) to `\\server\...`. Each other text is the same: `\\?\` alone, `\\?\UNC\` alone, `\\?\Volume{guid}\x`, `\\?\GLOBALROOT\x`, `\\.\pipe\x`, `//?/D:/a`, plain and POSIX paths | `TextplainTest` (27 rows) |
| D2 | The strip is for Windows only. `Text.plain` has no host argument (`Str -> Str`). Only Windows code calls it: the Windows roots, and `RealFiles` on a Windows host | `RootsTest`, last expect: Linux and macOS keep a `\\?\` value of `ROC_CACHE_DIR` (green guard) |
| D3 | The strip stays in the real `Fx` (`RealFiles.canonical!`, the exe path). The fake `canonical!` never gives the prefix, so L2 cannot show a verbatim canonical result: the cwd of `--file`, the link check and the exe path are a Windows CI check. The user-value L2 case covers the child env. This gap is accepted (section 4) | none |
| D4 | No `Launch.clean_text` test and no second strip: `Roots` strips first | none |

## 6. Output (TW24)

No new output text. A path in a message has the plain form because each canonical path has it.

## 7. For the code agent

1. `Text.plain` (table 2). `roc fmt` the file.
2. `Roots.windows_roots`: apply it to the value of each root variable first.
3. `RealFiles.canonical!` and the exe path: apply it to each result.
4. Do not edit the tests. Run `scripts/test.sh l0` and `tests/commands/run.sh px307`. When the L2 case passes, its `expect/` files must not change.
5. Old records: no code. `ProjectsTest` is a guard.
