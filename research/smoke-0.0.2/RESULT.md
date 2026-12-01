# Smoke test of the README quick start, tln 0.0.2 (HEAD a855e4c1)

Setup: debug tln built with roc nightly-2026-11-13-03dce41 (capped), at .tmp/smoke-0.0.2/bin/tln.
Isolated HOME/XDG/ROC_CACHE_DIR under .tmp/smoke-0.0.2/run1 (ROC_CACHE_DIR set apart from XDG cache) and run2 (ROC_CACHE_DIR unset). No roc and no gh on PATH, no GitHub token, stdin /dev/null. Install script emulated: binary copied to $XDG_DATA_HOME/talon/bin, then `tln setup` (works, makes the hard links tln and roc in ~/.local/bin). Registry: built-in.
Full transcripts: run dirs under .tmp/smoke-0.0.2/ (run1/work/hello, run2/work/hello).

| Step | Result | Exit |
| --- | --- | --- |
| 1 `tln --version` | PASS, `tln 0.0.2` | 0 |
| 2 `tln init` (run1) | PASS, downloads compiler (~2 min), output as README except path and "downloading" line | 0 |
| 2 `tln init` (run2, cold) | FAIL once: `tln: error[internal]: the baseline check hangs on nightly-2026-11-27-f79ae91 (no result in 30 s). That is a compiler fault. Fix it, or pass --no-check.` Second run passed. | 1, then 0 |
| 3 `tln add lukewilliamboswell/roc-parser` (cold) | FAIL, both runs, 3+ repeats | 18 |
| 3 same, warm cache (repeat) | FAIL, identical | 18 |
| 3 same with `--offline` | FAIL: `error[network]: lukewilliamboswell/roc-parser 7.0.0 is not in the package cache and --offline is set (...)` (correct for a cold cache) | 15 |
| 3 `tln add ... --no-probe` | PASS (work-around): adds `parser:` line, `resolved at log:429, 2 probes` | 0 |
| 3 `tln list` after that | PASS, matches README rows | 0 |
| 3 `tln add` again (warm) and with `--offline` | PASS: `parser: lukewilliamboswell/roc-parser 7.0.0 is in the header` / `Run tln update parser to move it.` | 0 |
| 4 `roc build main.roc`, `./main` | PASS, `Hello, World!` | 0 |
| 4 `roc main.roc` | FLAKY: twice `warning: inotify_init1 failed: .MFILE` / `Error: failed to start filesystem watching for source inputs.` exit 1; passed once. Host inotify instances limit is 128 (probably used up by other host programs); likely environment, not tln. | 1 / 0 |
| 4 `roc version` | PASS, `Roc compiler version nightly-2026-11-27-f79ae91` | 0 |
| 5 `tln outdated` | PASS (text differs, see below) | 0 |
| 5 `tln update` | PASS, `nothing to change` | 0 |

## Bug

`tln add lukewilliamboswell/roc-parser` on a fresh cache (default and custom ROC_CACHE_DIR):

    tln: error[environment]: the unit check of roc-lang/unicode 4.3.3 on nightly-2026-11-27-f79ae91 did not start: <cache>/roc/packages/AJfFMmhvmbgn7THAF1E1sofC3dZaVWPFmVV7GH8Bc7k7 does not exist. Run the command again.

Exit 18. Running again does not help (same result every time). After the run the packages dir has parser (6ZUw...), basic-cli (7brg...) and a stray `6ZUw...<hex>.tmp` dir, but not unicode (AJfF..., a dependency of parser). So the slice 264 fix (fetch absent closure dirs before a unit probe) seems to miss the transitive dep roc-lang/unicode (via parser). The URL itself answers 302. The error text "Run the command again" is wrong advice here.
Work-around: `--no-probe`.

## README mismatches

1. `tln add` output (README): `check: passed`, `build: skipped (recorded pass)`, `~/hello/main.roc`, `+ parser ...`, `resolved at log:429, 3 probes`. Real: exit 18 error (no output). With `--no-probe`: same lines, but `2 probes`.
2. Paths print absolute, not `~/hello/main.roc` (the test dir is not under HOME, so not a real mismatch).
3. `tln init` prints `downloading nightly-2026-11-27-f79ae91 (92.4 MB)` first when the compiler is missing; README example omits it (README text says it downloads).
4. `tln outdated`: README shows `all packages are up to date` under the path line; real output matches (path absolute).
5. `tln init` on a cold cache can fail with the 30 s "baseline check hangs" error (exit 1); README does not mention it.
6. README says `tln setup` is run by the install script; it needs `$XDG_DATA_HOME/talon/bin/tln` first (error `... is missing. Install Talon with its install script.`), so it cannot be run from a build outside the install script (no README mismatch).

# Second run (d387aa1b, slice 265)

Same rules. Debug tln rebuilt (.tmp/smoke-0.0.2/bin2/tln). Fresh homes run3 (separate ROC_CACHE_DIR) and run4 (default). Script: .tmp/smoke-0.0.2/go.sh; logs run3.log, run4.log.

| Step | run3 | run4 |
| --- | --- | --- |
| `tln --version` | PASS | PASS |
| `tln init` (cold, compiler download) | PASS, 16 s, no 30 s baseline timeout | PASS, 15 s |
| `tln add lukewilliamboswell/roc-parser` (cold packages) | PASS, 3 s, `3 probes` | PASS, 2 s, `3 probes` |
| `tln list` | PASS, 4 rows as README | PASS |
| `roc build main.roc`, `./main` | PASS | PASS |
| `roc version`, `roc main.roc` | PASS (no inotify error this time) | PASS |
| `tln add` again (warm), and `--offline` | PASS both: "is in the header" | PASS both |
| `tln outdated`, `tln update` | PASS | PASS |

Earlier bugs: exit 18 on `tln add` is fixed; the baseline timeout did not appear in 2 cold runs; `--no-probe` shows no more need; `3 probes` now matches the README.

Remaining mismatches (README vs real):
1. `tln init` prints `downloading nightly-2026-11-27-f79ae91 (92.4 MB)` as the first line; the README example does not show it.
2. Paths are absolute, not `~/hello/main.roc` (test dir is outside HOME; not a real mismatch).
3. Warm `tln add` of an existing package prints "is in the header / Run tln update parser to move it." (README shows only the first add; no mismatch).
4. `roc main.roc` inotify EMFILE seen in run2 did not repeat.
