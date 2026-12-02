# Slice 269c1 mutation check

Script: `mutate.sh` (one mutant at a time, on a copy in `.tmp/mut-269c1/`, capped 16G heavy slot, 600 s). Logs: `base.log`, `run1.log`, `run2.log`, `run3.log`.
Base: L0 `l0-13`, `l0-1`, `l0-3` pass. L2 `roc/ channels/ update/`: one fail, `update/sf27-update-twin` (277b2, red on purpose, not 269c1). Every L2 result below has that one fail.
`roc/rc12` was left out of the copy for the L2 runs (re-baked by another agent). Run3 (`RC12=1`) put it back, for M9 only.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `line_step`: a release default is not a base | killed, L0 l0-13 (SelectionLineTest) |
| M2 | `line_step`: `times` not given to `Pin.order` | killed, L0 l0-13 |
| M3 | `line_note`: a note also within a line (Stable, Stable) | killed, L0 l0-13 |
| M4 | `update_name`: `stable` not accepted | L0 pass; killed by L2 rc9 |
| M5 | `step_from`: counts all ids, not the line of the base | killed, L0 l0-13 |
| M6 | `offer_line!`: `stable` does not keep only releases | L0 pass; killed by L2 rc9 |
| M7 | `offer_line!`: a step with a release base does not read the release list | L0 pass; killed by L2 rc7 |
| M8 | `update_fetch!`: the check is not made (always install) | L0 pass; killed by L2 rc2, rc3, rc4 |
| M9 | `update_fetch!`: the check gets no `times` | L0 pass; L2 rc1 to rc11 pass; killed by rc12 only (RC12=1 run) |
| M10 | `moved_default!`: the word does not keep the default across lines | L0 pass; killed by L2 rc9 |

Survivors: none. No gap test.
Note: M9 is held only by rc12 (same-day nightlies by time). Do not drop or loosen rc12 when it is re-baked. rc11 does not catch it.
