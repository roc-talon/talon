# Slice 269d2 mutation check

Script: `mutate.sh` (one mutant at a time, on a copy in `.tmp/mut-269d2/`, deleted at the end; capped 16G heavy slot, 600 s, JOBS=4, TEST_TIMEOUT=300). Logs: `run1.log` (base and M1 to M15), `gap.log`.
Order: L0 `l0-5 l0-8 l0-21`, then one L2 build and the groups `registry/rd3 norank/ setup/ init/it4 proxy/ fetch/` (M1 to M3, M10 only without `proxy/ fetch/`). A kill is a failing test or case that the base copy does not fail.
Base (unchanged copy): L0 pass (the one `l0-8` line with "error" is a `dbg` print, in the base set); L2 55 pass, 0 fail. No timeout, no kill at the cap.
15 mutants (5 more than the 8 to 10 asked: all are named in the 8.8 table).

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Toolchain.newest_auto`: a tie keeps the EARLIER id (no `rev`) | SURVIVED. Gap `gap/NewestTieGapTest.roc` |
| M2 | `Toolchain.start_note`: the note also for a release pick | killed, L0 `l0-21` (StartpickTest) |
| M3 | `NoRankPure.pick`: with facts, the last id that suits (not the newest) | killed, L0 `l0-5` (2 failed) |
| M4 | `RocInstall.latest!`: registry list with fall back (`fall: True`) | killed, L2 `registry/rd36-setup-default-down` |
| M5 | `latest!`: built-in default down is the unread note, exit 0 | killed, L2 `registry/rd36-setup-default-down` |
| M6 | `latest!`: a set registry down is exit 15, not the note | killed, L2 `registry/rd33-setup-registry-down`, `setup/st7-talon-bad`, `setup/st8-first-default` |
| M7 | `latest!`: a yanked id can be chosen | SURVIVED. Gap `gap/cases/registry/gap-m7-setup-yanked` |
| M8 | `RocInstall.log_check!`: no log check (shared) | killed, L2 `norank/nr3-release-first`, `registry/rd30`, `rd35`, `rd3-leaf-other-group` |
| M9 | `offer_line!`: `@latest` with a registry list does not hold the default | killed, L2 `registry/rd30-latest-line-registry` |
| M10 | `Registry.no_flag_text`: text unchanged (names `--registry`) | killed, L2 `registry/rd36-setup-default-down` |
| M11 | `NoRank.offer!`: a yanked id is not skipped | killed, L2 `norank/nr3-release-first` |
| M12 | `NoRank.offer!`: `direct` reads the nightlies list only | killed, L2 `norank/nr1-order nr2-exclude nr3`, `init/it4-nocompiler`, `fetch/fe-flow fe-flows fe-none`, `proxy/px1-flow px5-no-rank` |
| M13 | `NoRank.offer!`: no log check of the pick | killed, L2 `norank/nr3-release-first` |
| M14 | `NoRank.ensure!`: `list: Direct` (does not pass `downloads.list`) | killed, L2 `norank/nr3-release-first` |
| M15 | `latest!`: `direct` reads the nightlies list only (setup) | killed, L2 `registry/rd34-setup-direct-release`, `setup/st8-first-default`, `setup/st11-exclude` |

Note: each kill by L2 is by one or two cases only for M4, M5, M10 (rd36), M11, M13, M14 (nr3). One case is a thin guard: a change in that case alone loses the check.

Equivalent mutants: none.

## Survivors and gap tests

| Mutant | Why it lives | Gap test | Unchanged | Mutant |
| --- | --- | --- | --- | --- |
| M1 | No row gives 2 ids that `Pin.newest` finds equal (the 2 tag forms of one nightly, `Pin.same_id`) to `newest_auto`, so the "later id wins" rule (8.8) is not tested | `gap/NewestTieGapTest.roc` + `gap/l0-gap.roc` (2 rows: `[long, num]` gives `num`, `[num, long]` gives `long`) | pass | fail (2 failure lines) |
| M7 | No L2 case of `setup` has a yanked id in the registry list (rd31 has `"yanked":[]`; nr3 run 2 tests the yank for `NoRank.offer!` only) | `gap/cases/registry/gap-m7-setup-yanked`: rd31 with `"yanked":["0.1.1"]`; `default-roc = "0.1.0"`, stdout `default compiler: 0.1.0`, exit 0. Expected files baked on the unchanged copy and read: no `/home/` or `/tmp/` path, no baked failure | pass (1 passed) | fail (0 passed, 1 failed) |

`mutate.sh gap` repeats both (`BAKE=1` bakes the expected files of the case first).
