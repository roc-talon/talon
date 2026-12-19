# 270 The compat bot: nightlies past `-safe`, releases, smoke

Phase: P2. Status: scope, 2026-12-02. 2026-12-19: Q720 narrows it (B1 to B6, parts of B7 and B8): tests approved and GREEN (L0 `BotTest`, L2 `bot/b8`, `b9`, `b10`, `b27`, `b40` to `b48`). Done: B1 to B4, B5 (the skip on 422), B7, and the text part of B8 (the run sweeps the newest stable release, then the newest nightly; a failed list does not stop the other, exit 15 at the end). Open: B6 (the hash check of the install against the PUT answer) and the 1-day rule of B5. `Bot.tags` is removed; the `List` step of `Bot.failure` stays (the test types use it). Evidence: `research/roc-0.1.0/AUDIT.md` section 4 and F22, `RELEASE.md` section 8. Labels (NOW, RQn, ID): `269a-release-lines-and-ids.md`. Needs the Worker of slices 267 and 268 for B3 to B6.

## 1. Rules

R-MX18 items 2 to 8, R-MX4, R-MX11, R-MX13, R-CT2, R-AP39, R-AP57, R-PU7, R-SM; Q567, Q648, Q649, D-DONE, D-LINE.

## 2. Parts and behaviours

| Part | # | Behaviour | Rule | Start | Size |
| --- | --- | --- | --- | --- | --- |
| 270a | B1 | With no operand, the bot takes the newest 7 tags that read as a nightly. A `-safe` tag, a draft or another tag takes no place. Today `per_page=7` (`bot/lib/BotFlow.roc`, `listed!`) holds 3 nightlies, so a stop of 4 days loses nightlies for ever | R-MX18 item 2 | NOW. How: BQ1 | S |
| 270a | B2 | A list with fewer than 7 nightlies is not an error. None is, as today | R-MX18 | NOW | S |
| 270b | B3 | Operand `0.1.0`: `PUT`, work list, sweep, post, as a nightly. An operand with a prerelease, `-safe` or over the limits of D-ID: exit 2 before any request | R-MX18 item 2 | ID | M |
| 270b | B4 | With no operand: also the newest releases of `roc-lang/roc` (not draft, not prerelease, tag `X.Y.Z`). The releases go first: they are the automatic default (Q649) | R-MX18, Q649 | ID; BQ2 | M |
| 270b | B5 | A 422 of D-DONE (not complete, or a nightly younger than 60 min) is the skip of today (`warning: skipping <tag>`), and the next run takes it. A release that stays incomplete for more than 1 day is a problem of the run | D-DONE | ID; BQ3 | S |
| 270b | B6 | The bot installs the release with the hash of its own PUT answer, and runs `roc version`: the id must be equal. The unit probes are as for a nightly. The mismatch warning of a pin (exit 2) is `Pass` (269a guard) | R-RC1, R-MX11 | after 269b1 | S |
| 270c | B7 | The smoke sweep and the hint audit (R-MX13) take a release. `Bot.audit_groups` groups by tag; no order is needed | R-MX13, R-SM | ID; BQ4 | S |
| 270c | B8 | CSV and report text: the column `tags` counts both. Text `nightly` becomes `compiler` where it names a tag | R-OUT2 | TW24 | S |

## 3. Tests (red first)

| Layer | Case | Checks |
| --- | --- | --- |
| L0 | `BotTest.tags`: the live first page (7 `-safe`, 7 plain mixed): 7 plain, oldest first; fewer; a release list with RC1, RC2, a Rust tag | B1, B4 |
| L0 | `BotTest`: operand forms | B3 |
| L2 | `bot/b40-safe-tags`: a first page that is half `-safe`: 7 nightlies are swept. Red now: 3 | B1 |
| L2 | `bot/b41-release-operand`, `b42-release-in-list`, `b43-release-422`, `b44-release-install-version` | B3 to B6 |
| L2 | `bot/b45-release-list-fails`: the nightlies are still swept, exit not 0 at the end | B4 |
| L2 | `bot/b46-audit-release` | B7 |
| L3 | `mk-bot.sh` case of the list with 2 pages | B1 |

## 4. Old tests that change

| Test | Old assertion | Why |
| --- | --- | --- |
| `BotTest` (`tags`) | Nightlies only, no `-safe` row | B1 |
| `tests/tools/mk-bot.sh` and each L2 `bot/*` case with the URL `per_page=7` | The exact URL | B1 |
| L2 `bot/b7-no-release`, `b9-list-fails` | Texts name the list of nightlies | B4, B8 |
| `bot` operand case `'0.1.0' is not a nightly tag` | Refused | B3 |

## 5. Mutation targets

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | `per_page=7` again | b40 |
| M2 | The first 7 entries, then the filter | b40 |
| M3 | A prerelease is taken | `BotTest` |
| M4 | A failed release list stops the nightlies | b45 |
| M5 | 422 is a stop of the run | b43 |

## 6. Size, start, questions

270a S (40). 270b M (200). 270c S (60). 270a can start now, also before v0.0.2: it is a live defect. 270b and 270c wait for the Worker.

| Id | Question | Options | Recommendation |
| --- | --- | --- | --- |
| BQ1 | How to get 7 nightlies | (a) `per_page=30`, one request. (b) pages until 7 are found, at most 5. (c) (a) and then (b) | (a): 1 request holds 15 nights today; with a third variant 10 |
| BQ2 | How many releases with no operand | (a) the newest 1. (b) the newest 3. (c) all that have no sweep | (b): 0.1.1 is near, and a sweep that exists is cheap |
| BQ3 | A release that D-DONE refuses for long | (a) a problem of the run after 1 day. (b) a warning only | (a): no one sees a warning |
| BQ4 | The smoke sweep on a release: each target, or the host only, as for a nightly | (a) as a nightly. (b) later | (a) |

v0.0.1 users: no effect. The bot is not in `tln`.
