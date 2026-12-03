import lib.Fetch

UnbundlerHeldGapTest :: [].{}

# Gap of mutant M5 (`Fetch.unbundler`: the held compiler is not the selected one). Slice 269c3, B12, Q269c3-2 (a), R-FE4 R-SO24 RQ1 (a) RQ2 (a) Q648.
# `selected` is not installed and 2 lines are installed: the newest installed in the LINE OF `selected` first, else releases first.
# The rows of `NewestLineTest` always give `selected: ""`, and the row of `FetchTest` "the selected compiler is not installed" has nightlies only, so no row asks the line of `selected`.
rel_old = "0.1.0"

rel_new = "0.1.2"

nightly_old = "nightly-2026-10-14-38a3029"

nightly_new = "nightly-2026-10-18-5349569"

installed = [rel_old, rel_new, nightly_old, nightly_new]

pick = |selected| Fetch.unbundler({ selected, installed, path: Err(NoCompiler) })

# A nightly that is not installed: the newest nightly (its line first), not the release.
expect pick("nightly-2026-10-20-aaaaaaa") == Ok(nightly_new)
# A release that is not installed: the newest release.
expect pick("0.1.9") == Ok(rel_new)
# Nothing selected, or a build of no line: releases first (RQ1 (a)).
expect pick("") == Ok(rel_new)
expect pick("link-mine") == Ok(rel_new)
# Only nightlies and one release, selected a nightly: still the nightly line.
expect Fetch.unbundler({ selected: "nightly-2026-10-20-aaaaaaa", installed: [rel_old, nightly_old], path: Err(NoCompiler) }) == Ok(nightly_old)
# The selected compiler is installed: row 1.
expect pick(nightly_old) == Ok(nightly_old)
