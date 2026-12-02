# Slice 269d1 mutation check

Script: `mutate.sh` (one mutant at a time, on a copy in `.tmp/mut-269d1/`, capped 16G heavy slot, 600 s). Logs: `base.log`, `run1.log`, `run2.log` (M11 re-run after a compile-error mutant).
Base: L0 `l0-18`, `l0-17` pass (YankrowsTest fixed, 11 of 11). L2 `registry/ roc/`: 304 pass, 1 fail: `roc/sf31-list-twin` (277, not 269d1). L2 for a mutant is `registry/rd` (rd1 to rd9, rd20 to rd25), and `registry/ roc/` for M1, M4, M5.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `compiler_group`: a release goes to `roc-lang/nightlies` | killed, L0 l0-18 (3 fail) |
| M2 | `time_check`: `>` becomes `>=` (an equal time is bad) | killed, L0 l0-17 |
| M3 | `LogCheck.prove!`: the time of the row is never found | L0 pass; killed by L2 rd9 |
| M4 | `row_form`: no D-ID limit | killed, L0 l0-18 |
| M5 | `from_rows`: no release without a host row | killed, L0 l0-18 |
| M6 | `is_yanked`: tag text only (no `same_nightly`) | killed, L0 l0-17 |
| M7 | `not_yanked`: `contains` of the id, no `same_nightly` | killed, L0 l0-17 |
| M8 | `all_yanked`: exit kind Integrity (16), not NoTuple (10) | killed, L0 l0-17 |
| M9 | `release_asset`: no `.zip` for Windows | killed, L0 l0-17 (2 fail) |
| M10 | `asset_check`: a nightly is checked too | killed, L0 l0-17 |
| M11 | `list!`: a page with no member gives no set (the kept set is lost) | L0 pass; killed by L2 rd25 |
| M12 | `list!`: the file is not written when only the set changed | L0 pass; killed by L2 rd22 |
| M13 | `offer_line!`: automatic choices do not skip yanked ids | L0 pass; killed by L2 rd20, rd22, rd23, rd24, rd25 |
| M14 | `offer_line!`: the named-yanked warning is also given for an `@` pick | SURVIVED, probably equivalent |
| M15 | `offer_line!`: `asset_check` after the log call | L0 pass; killed by L2 rd8 |

Note: the first M11 (`_ => Err(Missing)`) did not compile (type); it was replaced by an `if` form (run2).

## Survivor

M14: the guard `!pick_text.starts_with("@")` of the warning. An `@` pick (`@latest`, `@<base>`) gets its id from `domain.auto`, which M13's filter has already cleared of yanked ids, so the warning cannot fire for an `@` pick. Equivalent while that filter exists (M13 is killed). No gap test. Not mutated: `!auto_twin` in the same line (the twin id is never in the yank set in any fixture); it is not covered by a test that this check found, so it is a candidate for review only.

Not mutated: the order "leaf time after the proof, before any write" (M3 covers the time check itself; rd9 holds the no-write tree). Gap tests: none.
