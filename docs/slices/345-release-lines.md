# 345 Release lines: `owner/repo` finds the bare package when a prefixed package was released last (Design Q746)

Phase: P1. Status: the code is done and all the tests of the slice are green (2026-12-24, section 10). The user approved the tests of stage 1 and stage 1b, and answered Q746-0 to Q746-8 (section 8), on 2026-12-24. Next: the review of the lead. Nothing is committed.

Source: `.tmp/talon-proposal-release-lines.md`. It extends Q279-4 (Q664 (3)) and keeps Q734. The design texts of section 7 are in `DESIGN-CLI.md` and `DESIGN.md`.

## 1. The problem (reproduced)

`Karakatiza666/threaded-cli` (GitHub, read 2026-12-24) has `threaded-cli-0.1.0` (2026-12-23 16:53, the bare platform) and, later, `websocket-0.1.0` and `websocket-0.1.1` (a prefixed package). `tln add owner/repo`, `tln install owner/repo` and `tln init --platform owner/repo` look at the newest release of the whole repository, so each stops with exit 2 and names only the `websocket` package. `@0.1.0` does not help: both have it. The 5 red L2 cases of section 4 show it on the code of `25551e6a8`.

## 2. The rule

A **release line** is the releases of one repository with one tag form: the URL form up to and including its last `/`. The compare is that of `Ident.same_form`: the letter case of the owner and of the repository does not count (R-ID2, slice 317).

| Step | For a new entry `owner/repo` |
| --- | --- |
| 1 | Keep the candidates that the selector admits, as today |
| 2 | In each line, take the newest release (largest `published_at`; in a tie a bare package before a prefixed one, then as today: the first of the list in `direct`, the larger `log_index` with a registry) |
| 3 | Of these, take the newest one that is bare |
| 4 | None is bare: the newest of all, and the stop of R-DI6 (exit 2), as today |

`owner/repo/<shown>` does not change: its candidates all have one prefix. With one line the result is that of today.

Three more rules (section 8):

| # | Rule |
| --- | --- |
| Q746-2 | `direct`: when the header of the chosen bare candidate is an app, the bare app is left out and steps 1 to 4 run again. When no admitted candidate is left (or only apps are), the result is that of today |
| Q746-5 | `init` decides the stop of step 4 on the candidates that `min-release-age` (or `@<version>`) admits, as `add` does. It does not look at the tag of the highest version |
| Q746-3 | `add`, `install <names>` and `init` print the note of R-DI6 |

The note of R-DI6 in these commands:

| Point | Rule | From |
| --- | --- | --- |
| Text | `<name> also has releases in other URL forms: <form>, <form>` (byte order) | `Index.new_entry`, as the tool commands |
| Plain output | `note: <text>` on stdout, with the other notes. `add`: before the notes of the same name. `init`: after the changes, before the note of R-C16. The place is a proposal (TW24) | Resolution R-C16; `InstallFlow.finish!`, `Init.after_first!` |
| `--quiet` | Not printed | R-FL4 |
| `--json` | An entry of `data.notes`, no prefix; the human lines go to stderr | R-J2, R-OUT4, R-C16 |
| Counts as another form | Each other URL form of the candidates of the name, also a prefixed package of the same release | R-DI6 (literal), `Index.new_entry` |
| Does not count | A form with only pre-releases (Q281-14), only yanked rows or only withdrawn rows; an app that Q746-2 left out | `Index.new_entry`; `ToolFlow` and `ClosureIndex.candidates` drop these rows; Q746-2 |
| The selector of `add` | Does not limit the forms | `Index.new_entry` |
| No new entry (the name is in the header) or a stop | No note | R-DI6 "For a new entry" |
| `owner/repo/<shown>` | Only the candidates of that name | R-DI6 |
| Registry | The rows of the R-AP1 answer that `add` and `init` read already. **No new request.** The closure answer is not enough: it has only the asked group | R-AD35, R-AP17 |

The tool commands do not change: they print the note on stderr, also with `--quiet`.

## 3. Scope

In: `tln add`, `tln install <names>`, `tln init --platform` (with a registry and in `direct`), and the follow of a successor (`FullName.closure_item` in `SuccessorFlow`). Out: `tln tool install`, `tln tool update` and `tln x` (Q746-1).

Not covered by the note: a plain `tln install` that resolves a name of `[dependencies]` (R-DI6 names `tln add` only, and the user named `add` and `init`).

Rules: R-DI6, R-AD35 (step 5), R-C16, R-FL4, R-J2, R-OUT4, R-IN1, R-IN8, R-IN9, R-ID2, R-ID3, R-AD25, R-AD33, R-PU28, R-UP3, R-EC2.

## 4. Tests

| Layer | Test | Checks | Now |
| --- | --- | --- | --- |
| L0 | `IndexTest` line 536 (`l0-5`), 9 rows: `newest_admitted`, `new_entry`, `only_prefixed` | A newer prefixed line, both list orders; `=0.1.0` and `^0.1` in both lines; bare and prefixed in the main release; a pre-release; 2 bare lines; a line that moved beside a bare line; the selector before the lines | Red |
| L0 | `IndexTest`, the next `expect`, 9 rows | One line that moved to a prefix stops; 2 letter cases are one line; both lines prefixed; a version only in the prefixed line; only a pre-release in the bare line; ties of prefixed lines; the bare line is newest; nothing admitted | Green guard |
| L0 | `FullnameTest` line 215 (`l0-1`), 8 rows: `closure_item` | No selector, `latest`, a version, a series; 2 bare lines; an old raw row (Q735 V5); a yanked row; a withdrawn row | Red |
| L0 | `FullnameTest`, the next `expect`, 8 rows | The guards of `IndexTest` for rows; the bare line yanked or withdrawn; a tie by `log_index` | Green guard |
| L0 | `InitTest` line 478 (`l0-3`), 2 rows: `start`, `named`, `only_prefixed` | The bare platform, with and without a version | Red |
| L0 | `InitTest`, the next `expect`, 3 rows | The stops that stay | Green guard |
| L0 | `ToolTest`, the last `expect` (`l0-1`) | `ToolInstall.pick` stays as today (depends on Q746-1) | Green guard |
| L2 | `add/q746-two-lines` (`direct`) | `add`, `add @0.1.0`, `install`, `add --platform`; `add` of a platform gives the text of R-AD33. Runs 1 to 4 print the note | Red |
| L2 | `registry/q746-add-two-lines` | The group in the closure body: `add`, `add @0.1.0`, `install`. The note, with no new request | Red |
| L2 | `init/q746-init-two-lines` (`direct`), `registry/q746-init-two-lines` | `init --platform`, with and without `@<version>`: `main.roc` has the bare platform. The note | Red |
| L2 | `registry/q746-follow-two-lines` | `update json` follows a successor that has 2 lines | Red |
| L2 | `add/q746-stops-stay` (`direct`), `registry/q746-stops-stay` | Exit 2: a version only in the prefixed line, a line that moved (roc-graph-layout), 2 prefixed lines | Green guard |
| L2 | `registry/q746-partial-answer` | Exit 2 when the closure answer has an old bare row but not the newer row of its line (finding F1) | Green guard |

Stage 1b (all L2; `rules` of each case has the red reason):

| Test | Decision | Checks | Now |
| --- | --- | --- | --- |
| `add/q746-bare-app` | Q746-2 | App and prefixed line: exit 2 with the right name (one archive read, Q746-7). App and bare package line: the package, also with `@0.1.0`, and no note. An older app line that is not read is named in the note | Red |
| `add/q746-app-only` | Q746-2 | Only an app: exit 10 as today | Green guard |
| `init/q746-init-bare-app` | Q746-2 | App and platform line: the platform, also with `@0.1.0`. App and prefixed line: exit 2 | Red |
| `init/q746-init-app-only` | Q746-2 | Only an app: the text of R-IN8 as today | Green guard |
| `init/q746-init-newest-stops`, `registry/q746-init-newest-stops` | Q746-5 | The example of F8: exit 2, `acme/mpf 0.9.1 has only prefixed packages: acme/mpf/engine` | Red |
| `init/q746-init-one-line` | Q746-5, Q746-3 | One URL form with a bare platform: starts at the highest version, no stop, no note | Green guard |
| `add/q746-note` | Q746-3 | `--quiet`, `--json`, 2 names, a package of the same release, a second `add` of the same name (no note) | Red |
| `add/q746-no-note` | Q746-3 | One form; a form with only a pre-release; `owner/repo/<shown>` | Green guard |
| `init/q746-init-note` | Q746-3 | `--quiet`, `--json` | Red |
| `init/q746-init-note-all` | Q746-3 | Depends on Q746-8 | Red |
| `registry/q746-note-rows` | Q746-3 | Yanked, withdrawn and pre-release rows are not named; `--json`; no new request | Red |
| `registry/q746-no-note` | Q746-3 | Only such rows: no note | Green guard |

Existing cases that change, 1 new line each in `expect/stdout` (line 2) and no other line:

| Case | The new line |
| --- | --- |
| `add/pf2-bare-of-several` | `note: lukewilliamboswell/roc-signals also has releases in other URL forms: github.com/lukewilliamboswell/roc-signals/releases/download/{v}/engine-, github.com/lukewilliamboswell/roc-signals/releases/download/{v}/signals-` |
| `registry/ad35-add-two-groups` | `note: acme/known also has releases in other URL forms: github.com/acme/known/releases/download/{v}/` |
| `registry/pf7b-add-bare-registry` | `note: acme/known also has releases in other URL forms: github.com/acme/known/releases/download/{v}/engine-` |

No L3 case changes. Found with a prototype: all of L2, and the L3 dirs `add`, `init`, `registry`, `refs`, `install`, `update`, `compilers`, `tools`, `ptools`, `json`. The skipped L3 cases with the tag `worker` were read: each repository that they add has one URL form.

The expected files of the red L2 cases come from a throwaway prototype of the rule in `.tmp/` (not kept, not in the tree), written with `UPDATE=1` and read. The other expected files come from the code of today.

## 5. Red results (2026-12-24, the code of `25551e6a8`)

| Run | Result |
| --- | --- |
| `l0-5`, `l0-1`, `l0-3` | 1 fail each, 0 compile errors: the 3 red `expect`s. Each row gives the prefixed `ws-` group, or its stop text |
| L2: the 8 new cases, the 5 cases that the proposal names, and 10 near them | 18 pass, 5 fail: the 5 red cases. `add` in `direct` and `init`: exit 2 `... has only prefixed packages ...`. `add` with a registry: the body asks for `.../ws-{v}/ws-`. The follow: the same, then exit 2 |
| The prototype | The same 3 L0 drivers pass. L2 `q746`, `add/`, `registry/`, `init/`, `tool/`: 494 pass, 0 fail. So the tests can all pass together, and no case of these areas changes |

Not run: the full L2 suite, L3, `scripts/test.sh`.

Stage 1b (2026-12-24):

| Run | Code of today | Prototype |
| --- | --- | --- |
| `l0-5`, `l0-1`, `l0-3` | 204, 286, 145 pass, 1 fail each (the same 3) | 205, 287, 146 pass, 0 fail |
| All of L2 | 1243 pass, 16 fail: 13 `q746` cases and the 3 existing cases above | 1259 pass, 0 fail |
| L3, the dirs named in section 4 | Not run | 97 pass, 0 fail, 26 skipped |

Not run in stage 1b: the other L3 dirs, the L3 tags `worker` and `net`, `scripts/test.sh`.

## 6. Findings on the proposal

| # | Claim or gap | Finding | Proof |
| --- | --- | --- | --- |
| F1 | "`new_entry`, `only_prefixed` follow with no change of their own" | False with a registry. `PickIndex.prepare!` applies the rule a second time, to the closure answer, which has the asked group and also the rows of the header hashes and their deps (R-AP17). An old bare row whose newer row is not in the answer looks like a bare line: `add` then writes the outdated package with exit 0. The code must use the group that step 5 chose for the candidates of a new name | Run: the prototype without this fix fails `registry/q746-partial-answer`, and with it passes |
| F2 | `tln tool install` and `tln x` are not covered | They change silently: `ToolInstall.pick` (`cli/lib/ToolInstall.roc:166`) uses `Index.new_entry`. `ToolFlow`, `ToolUpdateFlow`, `ToolsPlan`, `ToolsStep`, `XFlow`, `XTake`, `XCache` and `TalonUpdate` name this function | Run: the sketch fails the `ToolTest` guard |
| F3 | The sketch of `newest_admitted` | It sorts the lines by text (`Text.sorted_unique`), so "the first one wins a tie" of R-DI6 breaks between 2 lines. Keep the order of the list | Run: an `IndexTest` `expect` of today fails with the sketch |
| F4 | The line as plain text | `Acme/Threads` and `acme/threads` become 2 lines, and an old bare package wins. Use `Ident.same_form` | Run: the 2 letter case rows fail with the sketch |
| F5 | "The R-DI6 note makes this visible", "with the R-DI6 note in `direct`" | False. `add` and `init` never print the note: only the tool commands use `entry.note` (`ToolInstall.pick`); `PickIndex` and `Init` drop it. With a registry `add` asks for one group only. So R-DI6 ("Talon prints a note") is not met today either | Read, and Run: `add/q746-two-lines` has no note |
| F6 | `tln add Karakatiza666/threaded-cli` gives "Platform 0.1.0" | It needs `--platform`. Without it the result is exit 2, `'...' is a platform. Use tln add --platform ...` (R-AD33), which is now correct advice | Run: run 5 of `add/q746-two-lines` |
| F7 | A bare APP in its own line (Q723, Q724) | `direct` does not know the kind before the pick: the bare app wins and `add` ends with exit 10, `no tuple works: threads has no release of the kind package`. Today exit 2 names the right package. With a registry an app is in `apps`, never in `releases`, so the stop of today stays: the 2 modes differ | Run on the prototype in `direct`; Read for the registry |
| F8 | "`Init` needs no change of its own" | True for 2 lines. But an old gap stays: `Init.start` takes the highest VERSION of the form, and `Init.only_prefixed` looks only at the tag of that release. One line, 1.0.0 (old) bare and `engine-`, 0.9.1 (new) only `engine-`: `init` takes `engine-` 1.0.0 with no word, `add` stops | Run: a throwaway L0 test on the code of today |
| F9 | `min-release-age` | `init` hides young releases before the rule, `add` applies the age in the pick. A bare release of 1 day beside an old `ws-` line: `init` stops and names only `ws`, `add` finds the bare package. R-IN1 says "the newest candidate that `min-release-age` allows", so this is the design of today | Run: as F8 |
| F10 | Callers that the proposal does not list | `PickIndex.slots_of` (`cli/lib/PickIndex.roc:153`): the names of `[dependencies]` use `new_entry` with no stop, so they change too | Read |
| F11 | "For registry rows, use `Ident.stable_form` first" | Needed only to know if a row is bare, as today. The line ends at the last `/`, so a raw prefix does not change it | Run: the Q735 row of `FullnameTest` |
| F12 | The table of tag forms for `threaded-cli` | The repository also has `{v}` with pre-release versions only (`0.30.0-net.1`, `0.32.0-boink.1`). They are never admitted, so the result stays. A later final release `{v}` with a bare file would be a second bare line, and the newest bare one wins | Read (GitHub) |

Outcome (the user, 2026-12-24): F5 is fixed in this slice (Q746-3), F7 by Q746-2, F8 by Q746-5. F9 stays (Q746-6).

Findings of stage 1b for the code:

| # | Finding |
| --- | --- |
| F13 | `Init.only_prefixed` compares by the tag of `chosen`, and `InitTest` (slice 330) checks that. Keep the function for `@<version>`; the start with no version needs `Index.only_prefixed` on the visible candidates |
| F14 | `init` knows that a candidate is an app only after `platform_header!`, so the new choice comes after that read. `roc-lang/basic-cli` (the default) reads no header: no change |
| F15 | In `direct` the note can name the form of an app that Talon did not read (run 4 of `add/q746-bare-app`). With a registry it cannot: an app is not in `releases`. To avoid it, Talon would have to download archives only for a note |
| F16 | `Index.new_entry` compares forms with `==`. Two letter cases of one repository in a registry answer would give a note for the same form. R-ID2 says that they are one group, so the note should use `Ident.same_form`. No test (read, not run) |

Cases that need nothing: a tag with a `/` has no full name (`Ident.form_name`), so it is as today. Another host has no index in `direct` (R-DI11). `@<sha>` and `@<ref>` are source builds (`FullName.way`).

## 7. Design texts (accepted rules, applied to the design files with the code)

**R-DI6**, replace the sentences from "For a new entry (`tln add`)" to "(Design R-ID3, Q664, Q279-4)":

> For a new entry (`tln add`), Talon uses the URL form (the group without the series, Design 4.1) that the release lines give (Design Q746). A release line is the candidates of the repository with one tag form: the URL form up to its last `/` (compared as R-ID2 compares a group: no letter case of the owner and the repository). Of the candidates that the selector admits (Design Q665, Q281-6), Talon takes the newest one of each line by `published_at`; when it is a tie in one release, the bare package. Then it takes the newest bare one of these. When none is bare, it takes the newest one of all: `tln add owner/repo` stops with exit 2 and lists the shown names of that release (Design R-ID3, Q664, Q279-4). When 2 lines have the same time, the first one of the list wins in `direct`, and the larger `log_index` with a registry. `owner/repo/<shown>` has only the candidates of its own name. In `direct`, Talon knows that a candidate is an app only when it reads its header. When the chosen bare candidate is an app, Talon leaves out its URL form and chooses again, as a registry does, where an app is not a release of a package (Q746-2, Q746-7). When no other candidate is left, the result does not change.

**R-DI6**, replace "When the repo has candidates in another URL form, Talon prints a note.":

> When the repo has candidates in another URL form, Talon prints a note for the new entry: `<name> also has releases in other URL forms: <form>, <form>`, the forms in byte order. `tln add`, `tln install <names>` and `tln init` print it with their other notes (Resolution R-C16): a `note:` line on stdout, not with `--quiet`, and with `--json` an entry of `data.notes`. The tool commands print it on stderr. Each other form counts, also a prefixed package of the same release, and no selector and no age limits it for `add` and `init` (Q746-8). A form with only pre-releases (Q281-14), only yanked releases or only withdrawn releases does not count. With a registry the forms come from the R-AP1 answer, so there is no other request (Design Q746).

**R-AD35 step 5**, replace the first sentence:

> The group is the one that the release lines of R-DI6 give (Design Q746), for the rows of the R-AP1 answer that the selector keeps and that are not yanked and not withdrawn: the newest row of each line (largest `published_at`; in a tie a bare one, then the largest `log_index`), then the newest bare one of these, else the newest one of all. The candidates of the new name are the releases of this group in the closure answer: Talon does not apply the release lines again to that answer, because it can have only a part of a line (R-AP17).

**R-IN1**, replace "when the release that `init` starts at (the newest candidate that `min-release-age` allows, or the release that `@<version>` names) has no bare package and only prefixed packages":

> when the release lines of R-DI6 (Design Q746) give no bare package, for the candidates that `min-release-age` allows, or for the candidates with the version that `@<version>` names. `init` stops on the newest admitted candidate, not on the release with the highest version (Q746-5). `init` prints the note of R-DI6 for the release that it starts at

**DESIGN.md**, a new row:

> | Q746 | `owner/repo` of a repository that releases a bare package and a prefixed package on their own schedules (threaded-cli, `threaded-cli-{v}` and `websocket-{v}`): the newest release has only the prefixed package. Does `tln add` stop? | Decided by the user, 2026-12-24 (slice 345, `docs/slices/345-release-lines.md`): no. The newest release of each tag form (a release line) counts, a bare package first (CLI R-DI6, R-AD35 step 5, R-IN1). One line that moved from a bare to a prefixed file (roc-graph-layout) still stops. This extends Q664 (3) and Q279-4, and does not change Q734. `tln tool install`, `tln tool update` and `tln x` do not use the lines (Q746-1). In `direct` a bare app is left out (Q746-2). `add`, `install <names>` and `init` print the note of R-DI6 (Q746-3). A package that changes its tag form and its prefix in one release gives the old bare package: accepted (Q746-4). `init` stops on the newest admitted candidate, as `add` does (Q746-5). `init` hides young releases before the lines, `add` does not: kept (Q746-6). After one bare app is found in `direct`, its whole URL form is left out (Q746-7). The note of `init` looks at all candidates (Q746-8). |

## 8. Questions (TW17)

Answered by the user, 2026-12-24:

| # | Question | Answer |
| --- | --- | --- |
| Q746-0 | Is the rule of section 2 accepted for the commands of section 3? | Yes, with F1, F3 and F4 |
| Q746-1 | Do `tln tool install`, `tln tool update` and `tln x` follow the lines? | No, not in this slice. They try each candidate until one is an app (R-T10). `ToolInstall.pick` keeps its choice of today |
| Q746-2 | A bare app in its own line, in `direct` (F7): what does `add` do? | When the header of the chosen bare candidate is an app, leave out the bare apps and choose again. The result is then that of a registry |
| Q746-3 | R-DI6 says that Talon prints a note for other URL forms, and `add` and `init` do not (F5). Print it? | **Yes, in this slice** (the recommendation was no) |
| Q746-4 | The known limit: a package changes its tag form AND its prefix in one release, so `owner/repo` gives the old bare package. Accept? | Yes: rare, and an operator yank fixes it with a registry (Q734 (2)). It stays wrong in `direct` |
| Q746-5 | The gap of `Init.start` with one line (F8): fix it here? | Yes: decide the stop on the admitted candidates, as `add` does |
| Q746-6 | `init` hides young releases before the lines, `add` does not (F9). Keep? | Yes, keep R-IN1 as it is |

Stage 1b, answered by the user, 2026-12-24, as recommended:

| # | Question | Recommendation | Tests that depend on it |
| --- | --- | --- | --- |
| Q746-7 | Q746-2 leaves out "the bare apps". Each header needs a download in `direct`. After one bare app is found, does Talon leave out its whole URL form, or read the older releases of that form one by one? | The whole URL form: one download for each app line. The difference to a registry is only a form that had packages first and an app later | `add/q746-bare-app` run 1 (the older app has no answer in the fixture) |
| Q746-8 | Which candidates does the note of `init` look at? `Init.start` and `Init.named` give `Index.new_entry` only the candidates that `min-release-age` or `@<version>` keeps; `add` gives it all | All candidates of the repository, as `add` and as the literal R-DI6. So `init` and `add` print the same note for one repository | `init/q746-init-note-all` |

## 9. Out of scope

The registry, its API, the group keys and the package names. A marker for the main package in the repository.

## 10. Results (the code, 2026-12-24)

| Part | Where |
| --- | --- |
| The release lines | `Index.of_lines`; `Index.newest_admitted` (candidates) and `FullName.closure_item` (rows) use it |
| The note | `Index.forms_note`. `add`, `install <names>`: `ResolveBase.FreshRow.note`, `InstallPlan.fresh_step`. `init`: `Init.choose`, `Init.after_first!` |
| F1, the group of step 5 | `FullName.closure_form`, `ResolveBase.Fresh.group`, `PickIndex.choose!` |
| Q746-1, the tool commands | `Index.tool_entry`, used by `ToolInstall.pick` |
| Q746-2, Q746-7, the bare app | `PickIndex.choose!`, `Init.first_release!`, `Index.without_form` |
| Q746-5, the stop of `init` | `Init.start_stop` |

| Run | Result |
| --- | --- |
| `l0-5`, `l0-1`, `l0-3` | 205, 287, 146 pass, 0 fail |
| All of L2 | 1259 pass, 0 fail |
| `scripts/test.sh check fmt l0` | Pass (l0 is over its time budget: 19 s, budget 10 s) |
| `scripts/test.sh l3` | 156 pass, 0 fail, 29 skipped |

Mutants. Each one breaks one behaviour in a copy of the code.

| # | Mutant | Tests that ran | Result |
| --- | --- | --- | --- |
| M1 | F1: the release lines are applied again to the closure answer | L2 `q746` | Caught: `registry/q746-partial-answer` |
| M2 | F3: in a tie of 2 lines the last one wins | `l0-5`, `l0-1`, `l0-3` | Caught: `l0-5` |
| M3 | F4: the line is compared as text | The same 3 | Caught: `l0-5`, `l0-1` |
| M4 | F2: `ToolInstall.pick` uses the release lines | The 2 drivers with `ToolTest` | Caught: `l0-1` |
| M5 | Q746-7: only one release of a bare app is left out, not its URL form | L2 `q746` | Caught: `add/q746-bare-app`, `add/q746-app-only` |
| M6 | Q746-2: `init` does not leave out a bare app | L2 `q746` | Caught: `init/q746-init-bare-app` |
| M7 | The note counts yanked rows | L2 `q746` | Caught: `registry/q746-note-rows`, `registry/q746-no-note` |
| M8 | Q746-5: the stop looks at the tag of the highest version | L2 `q746` | Caught: `init/q746-init-newest-stops`, `registry/q746-init-newest-stops` |
| M9 | Q746-8: the note of `init` looks only at the candidates of the version | L2 `q746` | Caught: `init/q746-init-note-all` |
| M10 | Q746-5: `Init.start_stop` looks at all candidates, also at those that `min-release-age` hides | All of L2 | Survived; now caught: `init/q746-init-young-bare` |
| M11 | F3: a new newest release of a line takes the place of the old one in the list, so a tie of 2 lines can go to the wrong one | `l0-5`, `l0-1`, `l0-3`, all of L2 | Survived; now caught: `l0-5` (a row of `IndexTest`) |

The tests for M10 and M11 were written after the close of the slice (2026-12-25). M10: a bare release of 1 day and an older `ws-` line (F9), where `init` must stop. M11: an old release of line A, then a release of line B, then a release of line A with the same time as that of B.
