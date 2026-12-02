# Slice 269c2 mutation check

Script: `mutate.sh` (one mutant at a time, on a copy in `.tmp/mut-269c2/`, deleted at the end; capped 16G heavy slot, 600 s). Logs: `base.log`, `run1.log` (M1 to M19), `run2.log` (re-run of M3, M4, M5, M11, M16 after the first mutants did not compile), `gap.log`, `gap11.log`.
Order: L0 l0-3 l0-4 l0-5 l0-16, then one L2 build with `upgrade/ probe/ tool/ install/` (covers rc20 to rc26), L3 `verify/vf1-verify` for M4 and M5.
The 3 cases that another agent re-bakes (`upgrade/ur1-roc`, `gaps/g1-slice009`, `resolve/rs-failures`) are not in the copy.
Base: L0 pass; L2 3 fails that are not 269c2 (`install/sf34-pick-twin`, `probe/sf33-share-twin`, `probe/sf35-local-note`: 277 twins, red on purpose); L3 vf1 pass. Every L2 result below has those 3 fails.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Pin.same_line`: an id of no line is in a line with itself | SURVIVED (L0, L2). Gap: `gap/LineGapTest.roc` |
| M2 | `Pin.two_lines`: `or` for `and` | killed, L0 l0-3 |
| M3 | `Pin.decide`: 2 lines are no own conflict (old text, exit) | killed, L0 l0-4 (PinTest) |
| M4 | `outside_failure`: switch off in config still names `upgrade roc` | killed, L0 l0-4; also L3 vf1-verify |
| M5 | `outside_failure`: the other-line text is never used | killed, L0 l0-4. L3 vf1 does NOT catch it (passes) |
| M6 | `NightlyPlan.in_line` Own: no line filter (`pick_in`) | killed, L0 l0-3 |
| M7 | `optional_in`: not in the line of H | killed, L0 l0-3 |
| M8 | `switch_line`: `Toml` gives `Stays` | killed, L0 l0-16 (LineSwitchTest) |
| M9 | `switch_line`: `Env` gives `Releases` | killed, L0 l0-16 |
| M10 | `unify`: 2 lines are unified | killed, L0 l0-3 |
| M11 | `NightlyFlow.plan!`: H of no line reads a list | SURVIVED (L0, L2). Gap: `gap/cases/upgrade/gap-m11-user-build-no-list` |
| M12 | `plan!`: a release H does not read the release list | L0 pass; killed by L2 `upgrade/rc20-upgrade-release-stays` |
| M13 | `plan!`: `Stays` reads the list (no early return) | L0 pass; killed by L2 `upgrade/rc26-upgrade-switch-config` |
| M14 | `ClosureRequest.staying`: rows of the other line stay | killed, L0 l0-16 (LineWindowTest) |
| M15 | `open_release`: no open window for a release H | killed, L0 l0-16 |
| M16 | `candidates_for`: the pin line is not first | killed, L0 l0-16 (LineToolTest) |
| M17 | `candidates_for`: no pin gives the nightlies first | killed, L0 l0-5 (ToolCompilerTest) |
| M18 | `ProbeSearch`: a release pin reads the nightly list | L0 pass; killed by L2 `probe/rc24-probe-range-release` |
| M19 | `ProbeFlow.ranged!`: the pin is not given to the search | L0 pass; killed by L2 `probe/rc24-probe-range-release` |

First run of M3, M5, M11, M16 gave exit 2 (compile error: unused code), so they were redone as run2 with a mutation that compiles. Not a kill.

## Survivors and gap tests

| Mutant | Why it lives | Gap test | Unchanged | Mutant |
| --- | --- | --- | --- | --- |
| M1 | NightlyplanTest "Q269c2-4 (a)" gives the same result with or without the rule: no listed id equals H. Pin.same_line itself has no row | `gap/LineGapTest.roc` + `gap/l0-gap.roc` (8 rows: no-line ids are in no line, also with themselves; 4 guards). Add to a driver as a module | pass | fail (4 of 8 rows) |
| M11 | Without the early return the list is read, but `pick_in` Own keeps no id, so stdout, exit and the result are the same; only the Fx calls differ. No L2 case holds a no-line H | `gap/cases/upgrade/gap-m11-user-build-no-list` (copy of rc26 with `ROC_TOOLCHAIN=link-mine`, no pin, switch on: `nothing to change`, exit 0, calls.log has no list read). A header pin `link-mine` is rejected at load (exit 19), so the env is the way to hold it | pass | fail (exit 10, list read, 25 more tree lines) |

`mutate.sh gap` and `mutate.sh gap11` repeat both checks (`BAKE=1` bakes the expected files of the case on the unchanged copy first). The expected files of gap-m11 were read: exit 0, stdout `nothing to change`, no stderr, calls.log without `http_get`.
Equivalent mutants: none.
Notes: M5 is held by L0 only (vf1-verify has no other-line row). M13, M12, M18, M19 are held by L2 only (one case each: rc26, rc20, rc24, rc24); do not loosen them.
