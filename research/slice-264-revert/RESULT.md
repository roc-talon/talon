# Slice 264 mutation check (test agent, 2026-12-01)

Script: `mutate.sh` (mirror under `.tmp/slice-264-mut`, deleted by a trap; the real `cli/` and `tests/` are never written). Each build and run is capped (16G, no swap, 600 s, heavy lock). Tests: L2 `registry/pf` (pf1 to pf9) and `probe/pf10`; L0 `l0-2.roc` (UnitsTest) for the mutants in `Units.roc`.

Base: L2 10 passed, 0 failed; L0 108 passed.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | the fetch step removed from `PickLoop` | killed: pf1 to pf9 except pf10 (9 of 10 fail) |
| M2 | the fetch lists all nodes (no `Units.absent` filter) | killed: pf1 to pf9 (9 fail; pf5 guard among them) |
| M3 | the fetch also covers the pairs that the budget cut | SURVIVED (pf6 does not pin it); after the gap case pf11: killed (pf11) |
| M4 | `unbundler: Choose(.. none: Stop)` instead of `Program(run.program)` | killed: pf1, pf2, pf6, pf7, pf8 |
| M5 | `offline` not passed to `Fetch.packages!` in `ProbeFetch` | SURVIVED (pf3 fails earlier, in the index step, so the fetch never sees the flag); after the gap case pf12: killed (pf12) |
| M6 | a failed fetch is ignored | killed: pf4 |
| M7 | no re-fetch of a missing package dir | killed: pf7, pf8 |
| M8 | re-fetch also for a missing program (all unstarted nodes count as absent) | killed: pf9 |
| M9 | the package dir is fetched again after the second failure | killed: pf7 |
| M10 | a missing program gives `Internal`, no path | killed: pf9 |
| M11 (own) | a second failure after the one re-fetch is ignored | killed: pf7 |
| M12 (own) | `Units.did_not_start` kind `Internal`, not `Environment` | killed: pf7, pf9, pf10 (L0 passes: no L0 test pins the kind) |
| M13 (own) | `Units.absent` inverted | killed: all of pf1 to pf10, and L0 (1 failed) |
| M14 (own) | `Units.absent` counts a file with the hash name as a package | killed: L0 only (no L2 world has a file with a hash name) |

Result: 14 mutants, 12 killed, 2 survived (M3, M5). After the gap cases: 14 of 14 killed (see the end).

## Survivors and the test that would kill them

| Mutant | Why it lives | Gap test |
| --- | --- | --- |
| M3 | pf6 has exit 12 in round 2, and the cut node is not in an entry list of the same round that the fetch sees with an absent dir and a URL. The fetch of a cut node leaves no line in the expected log. | L2: one round with 2 pairs, `probe.max` 1, both dirs absent. Expected: one `curl` and one `unbundle` (for the pair that runs), none for the cut pair. Or an L0/L2 case where the round's `calls.log` must not name the URL of the cut pair. |
| M5 | The only `--offline` case (pf3) fails in the index step (`read_admitted!`, slice 263) before `ProbeFetch.fetch!`. | L2: `--offline`, a node that the index step accepts (dir present when the index reads it) but that is absent when the round lists `<pkgs>` (the fake `vanish` code, as pf7), or a closure node that no index step reads. Expected: exit 15 `is not in the package cache and --offline is set`, no `curl` job. Note: if the code agent shows that no state reaches the fetch offline, M5 is equivalent and the field can go. |

Gap tests are not written here (TW18 split). Log files of the run: `.tmp/m264-a.log` to `.tmp/m264-d.log`.

## Gap cases (test agent, 2026-12-01) and the rerun of M3 and M5

| Case | Kills | World |
| --- | --- | --- |
| `registry/pf11-two-pairs-budget-cut-one-fetch` | M3 | `registry/al4-shared-order` (`upgrade roc --dry-run`, one round of 3 pairs) with `probe.max = 1` and the dirs of all 3 pairs absent. Exit 12; one `curl` and one `unbundle` (parser, the pair that runs); none for pf and json. |
| `registry/pf12-offline-dir-vanishes-no-refetch` | M5 | `--offline` (the world of pf3, json with no dependency). The dir is there for the index step, the 1st unit probe does not start (`vanish`), and the one re-fetch of Q644 C goes through `Fetch.packages!` with the flag: exit 15 `is not in the package cache and --offline is set`, no `curl`. With the flag lost, the re-fetch downloads. |

The first plan for M5 (an absent node when the round lists `<pkgs>`) cannot be reached offline: every node of a round was read by the index step or by `Gather.get!`, which need its dir. The re-fetch after a failed start is the one place where an offline run reaches `Fetch.packages!` with an absent dir, and pf12 uses it. So M5 is not equivalent.

Rerun (only M3 and M5, `mutate.sh M3 M5`, log `.tmp/m264-e.log`): M3 killed (pf11: 1 failed of 12), M5 killed (pf12: 1 failed of 12). Final: 14 mutants, 14 killed.
