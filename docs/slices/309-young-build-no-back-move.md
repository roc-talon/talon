# 309 A young build never moves a default or a pin back

Phase: P2. Status: tests (red, waiting for the human review), 2026-12-10. Design: R-RU2, R-CH15, R-CH8, R-C7, Q612, Q718 (no design change). Rules: R-RU1, R-RU2, R-CH15, R-CH8, R-C7, R-NS3, R-CH14, R-PH8, R-RP1.

Reason: the default was `nightly-reify-2026-12-08-2ceefc5`. `tln roc update reify-nightly` printed `nightly-reify-2026-11-30-dcc7c46 is the newest` and moved the default back to 11-30. min-release-age (R-C7) hides the 12-08 build (published that day), so the newest admitted build is 11-30, older than the default.

## 1. Rule

| Item | Rule |
|---|---|
| R-CH8, R-C7 | A young build is hidden from the choice of the newest. It does not make an older build newer. |
| R-RU2 | The default moves only to a newer compiler, also in a user channel. Default 12-08, newest admitted 11-30: the default stays, nothing is installed, config.toml is not written. |
| R-CH15 | `tln upgrade roc` (`=` pin, header pin) and the compiler part of bare `upgrade` (Q718) never move a pin to a build older than the pin. |

## 2. Tests (L3, written by hand, then baked once with UPDATE=1 in the new dirs and edited)

| Case | Rules | Checks | State |
|---|---|---|---|
| `tests/scenarios/compilers/up309-update-young-default` | R-RU2 R-RU1 R-CH15 R-CH8 R-C7 | User channel. `roc update` (no name), `roc update reify-nightly`, `--json`: default stays N, config.toml has no change, tree.diff empty | red: the default moves to 11-30 (config written), old text |
| `tests/scenarios/compilers/up309-update-young-default-official` | R-RU2 R-RU1 R-C7 R-NS3 | Official channel, same shape. `roc update`, `roc update nightly` | red on the text only: the code already keeps the default (prints `<default> is the newest`) |
| `tests/scenarios/compilers/up309-upgrade-young-pin` | R-CH15 R-RP1 R-CH8 R-C7 R-PH8 R-CH14 | `upgrade roc` with a header pin and with an `=` pin (the key moves to the header as in R-CH14, the id stays N), bare `upgrade`, `upgrade --dry-run`, all with pin N newer than the newest admitted A | red on the text only: no back-move today (`N is the newest`) |

| L0 | `tests/unit/ManageupdateTest.roc` (driver `l0-1.roc`), 28 rows for the pure functions of `cli/lib/ManageUpdate.roc` | R-RU2 R-CH15 R-CH8 R-C7 | `hidden_newer`, `newest_of`, `young_line`, `young_pin`: user channel and official, stale list, equal build, age 2d, 1d, 0, 5d, `min-release-age-exclude` | green (written after the code) |

`min-release-age-exclude` (R-C15, R-RU1): a matching pattern lifts the age for the source, so the young build is the newest admitted build. `hidden_newer` needs no exclude argument: the caller passes that build as `newest`, and no row is after it. This is right by R-CH8: a build is hidden from the newest only when the age applies.

## 3. Output (TW24 proposal)

| Command | Line |
|---|---|
| `roc update` | `<default> is the default and is newer than <newest admitted>, the newest build that is old enough (min-release-age 2d). It stays the default.` |
| `upgrade roc`, bare `upgrade` | `<pin> is newer than <newest admitted>, the newest build that is old enough (min-release-age 2d). The pin stays.` |
| `roc update --json` | `data` as today: `id` and `previous` are the default, `installed` false, `changed` false. The line goes to stderr. |

The line `<default> is the newest` stays for a stale list (no build hidden by age): `rc4-update-nightly-never-back`.

## 3b. Code choices (recorded)

| Choice | Rule |
|---|---|
| A user-channel default that is newer than the pick on a stale list (no build hidden by age) also stays, with `<default> is the newest` | R-RU2 |
| The clock is read only when needed (when the default or pin is newer than the pick) | R-C7 |

## 4. Questions (TW17)

None for the code path. For the human: is the stale-list text (rc4) to stay `is the newest`, as this slice assumes?
