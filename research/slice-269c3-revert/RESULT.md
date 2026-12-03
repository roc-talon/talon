# Slice 269c3 mutation check

Script: `mutate.sh` (one mutant at a time, on a copy in `.tmp/mut-269c3/`, deleted at the end; capped 16G heavy slot, 600 s). Logs: `base.log`, `run1-first.log` (M1 to M12; M2 did not compile), `run2.log` (M1, M2, M6, M7 again, M2 changed), `gap.log`.
Order: L0 `l0-20 l0-6 l0-8`, then one L2 build and the groups `proxy/ setup/ consent/ outdated/`. A kill is a failing test or case that the base copy does not fail.
Out of the copy: `registry/rd30..rd36`, `norank/nr3`, `consent/dl3-rank4`, `proxy/px2-install`. Base (unchanged copy): l0-20 and l0-6 pass; l0-8 has 1 failed (row 665, 269d2); L2 43 pass, 4 fail (`proxy/px1-flow`, `proxy/px5-no-rank`, `setup/st11-exclude`, `setup/st8-first-default`: the old roc-lang/roc list read). `ToolchainTest.roc:592` was already fixed in the fresh copy.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `needs_times`: the 2 tag forms of one nightly are 2 compilers (no `!same_id`) | killed, L0 `NewestLineTest:158` (expect 5) |
| M2 | `needs_times`: 2 nightlies of different days (`!=`, not `==`) | killed, L0 `NewestLineTest:158`. First try `<=` did not compile |
| M3 | `newest_needs_times`: every rank, not only `Newest` | killed, L2 `proxy/pd1-record-newer pd2-record-garbage px3-patch px4-patch-early tg4-proxy` |
| M4 | `Launch.newest_times!`: reads always | killed, L2 `setup/rc31-newest-same-day`, `setup/st7-talon-bad` |
| M5 | `Fetch.unbundler`: the held compiler is not `selected` | SURVIVED (L0, L2). Gap: `gap/UnbundlerHeldGapTest.roc` |
| M6 | `Toolchain.range_pick`: `held` not used | killed, L0 `NewestLineTest:90` (expect 3) |
| M7 | `Outdated.range_of`: `held` not used | killed, L0 `NewestLineTest:130` (expect 4) |
| M8 | `OutdatedFlow`: H of the last shown member with a pin, not the first | SURVIVED (L0, L2). Gap: `gap/cases/outdated/gap-m8-first-pin` |
| M9 | `OutdatedFlow`: a release H in `direct` mode does not read the release list only | killed, L2 `outdated/rc34-outdated-release-line` |
| M10 | `RocInstall.range_id!`: `*` in `direct` mode reads the nightly list only | killed, L2 `consent/rc33-range-star-two-lines` |
| M11 | `RocInstall.offer_line!`: `lines` does not stop the named offer by tag | killed, L2 `consent/rc33-range-star-two-lines` |
| M12 | `ResolveBase.with_lines`: not only a `*` range | killed, L2 `consent/dl4-rank4-exclude` |

Equivalent mutants: none. Not mutated (no distinct behaviour left in the tests): `ResolveSelect.ranged!` and `Proxy.ranged!` `held` (default-roc) pass-through.

## Survivors and gap tests

| Mutant | Why it lives | Gap test | Unchanged | Mutant |
| --- | --- | --- | --- | --- |
| M5 | Every row of `NewestLineTest` and `FetchTest` has `selected: ""` or nightlies only, so no row asks the line of an uninstalled `selected` (Q269c3-2 (a)) | `gap/UnbundlerHeldGapTest.roc` + `gap/l0-gap.roc` (6 rows: selected nightly or release not installed, `""`, a build, row 1) | pass | fail (2 failure lines) |
| M8 | rc34 has one member, so first and last pin are the same | `gap/cases/outdated/gap-m8-first-pin`: workspace, member a pin `0.1.0`, member b a nightly pin. H is the first: the column is `0.1.0 .. 0.1.1` for both, only the `roc-lang/roc` list is read. Expected files read: exit 0, stdout as above, calls.log has no `roc-lang/nightlies` read | pass | fail (0 of 1 passed) |

`mutate.sh gap` repeats both (`BAKE=1` bakes the expected files of the case first).
