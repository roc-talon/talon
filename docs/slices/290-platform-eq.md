# 290 `--platform=<ref>` on install and add

Phase: P2. Status: done, 2026-12-04. Design: Q678 (finding N14 of the naming audit), Q687 (rulings on the test questions). The slice number and the Q ids come from TalonRegistry.

## 1. Scope

| Input | Result | Rules |
| --- | --- | --- |
| `tln install --platform=<ref>`, `tln add --platform=<ref>` | The same as `--platform <ref>`. The value is the platform ref and is the first name; other names are ordinary entries. | R-AD29, R-FL12, Q678, Q687 |
| `--platform` with no `=` | As before: no value, it marks the operand. | R-AD29 |
| `--platform=` (empty) on install or add | Exit 2: `flag '--platform' needs a value` | Q687 |
| `--platform` twice, in any mix of forms | Exit 2: `flag '--platform' is given more than once` | R-FL15 |
| `--platform=<ref>` on remove, update, verify, list | Exit 2: `flag '--platform' is not for '<cmd>'` (before: the misleading "takes no value") | R-FL12, Q687 |
| `init --platform`, `init --platform=<ref>`, `init --platform=` | Unchanged; the empty name is refused by the init name check. | R-IN1, Q687 |

Help text: unchanged (the design does not change the synopsis).

## 2. Tests

| Test | File | Rules |
| --- | --- | --- |
| L0 | `tests/unit/ArgsTest.roc` (`l0-5`): accepted forms, commands that do not allow the flag, init rows | R-AD29, R-FL12, R-IN1 |
| L0 | `tests/unit/OptsTest.roc` (`l0-6`): same `Opts` for both forms, names order, empty value, repeat, `--frozen` | R-AD29, R-FL12, R-FL13, R-FL15 |
| L0 | `tests/unit/InitTest.roc` (`l0-3`): `init --platform=` | R-IN1 |
| L2 new | `add/q678-platform-eq`: the space and `=` forms side by side give the same output | R-AD29 |

## 3. Verify

- Mutation check: 7 of 8 killed at first; the 2 survivors (ref order in `names`, an empty value on init) got gap tests that pass on the code and fail under the mutants.
- Close run with slice 287 (see its file).
