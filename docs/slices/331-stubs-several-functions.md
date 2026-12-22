# 331 Stubs for several function values (R-SM2)

Phase: P2. Status: tests approved by the user (2026-12-22); round 2 adds the Q736-3 rows; code not started

Design Q736 (decided by the user, 2026-12-21, from Q734 item E): R-SM2 lifts the one-value limit when ALL values of the `requires` clause of the platform are function types. A real roc checks the generated stub in L3. Any other clause with 2 or more values keeps exit 2 as today.

## Rules

Resolution R-SM2 (the stub app), CLI R-IN8 (`tln init --platform`), R-EC2 (exit 2). Design Q736, Q598 (no smoke app), Q734 (4) item E.

Design changes of this slice:

| File | Row | Change |
| --- | --- | --- |
| `DESIGN.md` | Q736 (new, after Q741) | The decision, its scope (one generator for `init` and the smoke build) and a pointer to this file |
| `DESIGN-RESOLUTION.md` | R-SM2 table | The row "A clause with 2 or more entries" is now 2 rows: each entry a function type gives a lambda for each entry; one entry that is not a function type (any other type, also a record type) keeps "no smoke build, no stub" |
| `DESIGN-RESOLUTION.md` | R-SM2 text | The body layout: one block `Alias : {}` for each alias, then one block `name = <stub>` for each entry, in source order, one empty line between blocks; an alias that 2 entries name has one block and one list item, at its first place (Q736-3) |
| `DESIGN-CLI.md` | R-IN8 | The pointer to the R-SM2 rows names the new row |

Note: the brief named "DESIGN-CLI.md R-SM2". R-SM2 is in `DESIGN-RESOLUTION.md` (section "Smoke build"); `DESIGN-CLI.md` has R-IN8, which points to it.

## What the code does now

`InitStub.app_text` (`cli/lib/InitStub.roc`) is the one generator. `Smoke.app_text` calls it and replaces the crash text. `entries_app` takes one entry only (`[part]`); 2 or more entries give the exit 2 message `its requires clause has <n> values (<text>), and R-SM2 gives a stub for one value only (R-IN8)`. `app_of` already joins the aliases first, then the name.

## Proposed output (TW24)

The app for 2 or more entries, each a function type. Example (the platform of the L2 and L3 cases):

```roc
requires {
	[Model : model] for init! : () => model,
	update! : Str, U64 => {},
	render! : Str => Str,
}
```

gives

```roc
app [Model, init!, update!, render!] {
	pf: platform "<url>",
}

Model : {}

init! = || crash "write the app"

update! = |_, _| crash "write the app"

render! = |_| crash "write the app"
```

| Item | Proposal | Source |
| --- | --- | --- |
| App list | The aliases of all entries, in source order, then the names of all entries, in source order | R-SM2 text ("aliases first, then the names, in the order of the source") |
| Body | One block `Alias : {}` for each alias, then one block `<name> = <lambda>` for each entry, in source order; one empty line between blocks; a new line at the end. An alias that 2 entries name: one block and one list item, at its first place | The layout of one entry (`app_of`), repeated; Q736-3 (user) |
| Lambda | The function row of R-SM2 (one `_` for each argument, `()` has none) | R-SM2 |
| Smoke build | The same app with `crash "talon smoke test"` | R-SM2, `Smoke.app_text` |
| `roc:` pin | Added by the resolve, as for one entry (R-IN4) | R-IN4 |

The refusal (exit 2, kind `usage`, nothing written) for 2 or more entries where one entry is not a function type. It names the first such entry in source order and the text of its type (white space as one space, as the message of "no stub for a type"):

```text
tln: error[usage]: cannot make the stub app for <name>: its requires clause has <n> values, and the value <value> has the type <type>. With 2 or more values, R-SM2 gives a stub only when each value is a function (R-IN8). Nothing was written.
```

Example: `requires { main! : () => {}, name : Str }` gives `... its requires clause has 2 values, and the value name has the type Str. With 2 or more values, ...`.

The message of one entry with a type that has no stub, and the message of no clause, do not change.

## Tests

| Layer | Case | Checks | Rules |
| --- | --- | --- | --- |
| L0 | `tests/unit/InitTest.roc` (driver `l0-3`), the R-IN8 R-SM2 expect: the 3 old rows of answer Q6 now give a stub for each entry (2 entries, an alias entry with a plain entry, 3 entries on lines); 1 new row of a mix (exit 2, the new message) | The changed rule | R-IN8, R-SM2, R-EC2 |
| L0 | `tests/unit/InitTest.roc`, new slice 331 expect (14 rows) | Round 2 (Q736-3): one alias on 2 entries (`Model`), and an alias set that shares `Msg` (`[Model, Msg]` and `[Msg, Out]`): one block and one list item at the first place. Round 1: 2 functions (new form, last comma, `->` and `=>`); 3 functions with an alias (the L2/L3 platform); aliases on 2 entries (one with 2 aliases); the old 2-group form with a tuple, a record and a call in the arguments; a comment between entries. Exit 2: a mix where the non-function is second, first, the first of 2, a multi-line tag union; a record of functions with a function; an alias record with a function; `{}` with a function | R-IN8, R-SM2, R-EC2 |
| L0 | `tests/unit/SmokeTest.roc` (driver `l0-5`), the R-SM2 expect: the old row "a clause with 2 entries" now gives a smoke app; new rows: 3 functions and an alias; a mix (no smoke); a record of functions with a function (no smoke) | R-SM2 for the smoke build | R-SM2 |
| L2 | `tests/commands/cases/init/q736-stub-functions` (new; the world of `init/pc13-platform-prefixed`, only the platform header changed to 3 function entries) | `main.roc` in `tree.diff` has the stub of each entry; calls, stdout and the CI file as pc13 | R-IN8, R-SM2, R-IN1, R-IN2, R-TG1 |
| L2 | `tests/commands/cases/probe/sm7-no-smoke-app` (hand edit of `given/`: the platform header `helper! : Str => {}` is now `helper : Str`; `rules` updated) | The case keeps its meaning (no smoke app for a mix); its expected files do not change | R-SM2, R-PB10 |
| L3 | `tests/scenarios/init/q736-stub-functions-real-roc` (new; from `init/it1-platform-version`) | `tln init --platform acme/multi` with the real Fx, the fake release server and a fake compiler; then the REAL roc (`$TALON_TEST_REAL_ROC`, the pinned roc, as `compilers/px11-fetch-user-unbundler`) checks `main.roc` without the `roc:` line, with a copy of the platform in a roc cache outside `home/`. No `real-roc` tag: it runs in the fast set, and the network stays off | R-IN8, R-SM2, R-IN2, R-IN7 |

Research for the L3 platform (roc 0.1.0, `.work/nightlies/0.1.0/roc`, network off): the platform header of the case (3 function entries, one with `[Model : model] for`, `provides` record form, no `targets`) passes `roc check`; the stub app of the proposal passes `roc check` (also with the platform from a `github.com` URL in `ROC_CACHE_DIR/packages/<hash>/`); a stub with a wrong argument count fails (`type mismatch`: "The platform requires update! to have a specific type"); a `roc:` pin of another version gives a warning and exit 2, so the case removes that line.

## Red results (2026-12-22)

| Run | Result |
| --- | --- |
| L0 `l0-3` | 142 passed, 2 failed: `InitTest.roc:144` (the 3 changed Q6 rows and the mix row) and `InitTest.roc:214` (the new slice 331 expect, all 12 rows): each gives today's `its requires clause has <n> values (...)` message |
| L0 `l0-5` | 200 passed, 3 failed: `SmokeTest.roc:232` (the 2 function rows give `no smoke`; the 2 mix rows pass). The 2 other fails are `IndexTest.roc:55` and `:418`, from the slice 330 work in progress (not this slice) |
| L2 | `init/q736-stub-functions` fails: exit 2 with `its requires clause has 3 values (...)`, no `main.roc`. `probe/sm7-no-smoke-app` (hand edit), `init/it2-platform`, `init/it3-platform-moved`, `init/pc13-platform-prefixed`, `probe/sm1*`, `share/sh70*` pass |
| L3 | `init/q736-stub-functions-real-roc` fails: `init: exit 2` with the same message, no `main.roc`. `init/it1-platform-version` passes. Step 2 (the real roc check of the generated file) is not reached before the code; the same file passed the real roc by hand (research above). The `tree.diff` of the case is predicted from `it1-platform-version` (one compiler, so only its `.last-use`) |

## Out of scope

- A clause with 2 or more values where a value is a record (also a record of functions) or any other type: exit 2 as today (only the message changes, Q736-2).
- `tests/tools/mk-probe-smoke.sh` line 144 still writes the old sm7 header (`helper! : Str => {}`). This slice may not edit `tests/tools/`. A run of that generator would make sm7 a 2-function clause, which now gives a smoke app. Change its `sed` to `helper : Str` (lead or human).

## Questions (answered by the user, 2026-12-22)

| # | Question | Answer |
| --- | --- | --- |
| Q736-1 | R-SM2 is one generator for `tln init --platform` and the smoke build. Does the lift apply to both (`tln probe --smoke`, the R-SM3 smoke builds and the bot build such platforms now)? | Yes, both. Tested: `SmokeTest` rows |
| Q736-2 | Is a record type (a record of functions) a "function" value when the clause has 2 or more values? | No: exit 2. One value with a record type stays a stub. Tested |
| Q736-3 | Two entries that name the same alias: one block `Alias : {}` and one list item, or two? | One, at its first place. Tested (round 2, 2 L0 rows) |
| Q736-4 | The refusal text and which value it names (TW24) | Accepted as proposed: the first value in source order that is not a function type, with the text of its type |

### Real roc 0.1.0 and the forms (round 2, network off, `.work/nightlies/0.1.0/roc check`)

| Platform `requires` | Result |
| --- | --- |
| `[Model : model] for init! ..., update! ..., render! ...` (the L2/L3 form) | Passes; the stub app passes |
| `render! ..., [Model : model] for init! ...` (the `for` entry last) | Passes |
| `[Model : model] for init! ..., render! ..., [Msg : msg] for step! ...` (2 `for` entries, not next to each other) | Passes; the stub app (`Model : {}`, `Msg : {}`, 3 lambdas) passes |
| `[Model : model, Msg : msg] for step! ..., render! ...` (2 aliases in one entry) | Passes |
| `[Model : model] for init! ..., [Msg : msg] for step! ...` (2 `for` entries next to each other) | Refused: `unexpected type syntax` at the second `[` (a parser limit of roc 0.1.0) |
| `[Model : model] for init! ..., render! ..., [Model : model] for update! ...` (the same alias twice, Q736-3) | Refused: `type alias Model is being redeclared` |

So the Q736-3 form never passes roc 0.1.0 as a platform. The rows fix only the text that Talon writes (one block, no duplicate definition in the app). Talon does not refuse the form itself (no rule asks for it).

## Disputes (from the code agent)

| # | Dispute | Result |
| --- | --- | --- |
| D1 | The L3 case `init/q736-stub-functions-real-roc` stopped with exit 15: its nightly list has 10-14, 10-12 and 10-11, only 10-11 was installed, so R-IN10 downloaded 10-12 (the network is off) and the stub was never written. A fixture fault of the test agent | Accepted. Fixed as in `init/it1-platform-version` (option A): a fake n12 toolchain that fails the check of the platform dir, so R-IN10 (2) picks n11 and downloads nothing; `expect/roc.log` (`version`, the fake roc on PATH); the n12 `.last-use` block in `expect/tree.diff`; the first comment of `cmd`. No other expected file changed |

## Red results, round 2 (2026-12-22)

| Run | Result |
| --- | --- |
| L0 `l0-3` | 142 passed, 2 failed (`InitTest.roc:144` and `:214`): 18 rows give today's `its requires clause has <n> values (...)` message, the 2 new Q736-3 rows among them. No other test changed. |

## Verify results (2026-12-22)

Code: `cli/lib/InitStub.roc`, `cli/lib/Smoke.roc` (with the slice 330 code in the same tree). After the fix of D1, the capped close run `scripts/test.sh check fmt l0 l2 l3`:

| Step | Result | Seconds | Budget |
| --- | --- | --- | --- |
| check | pass | 0.6 | 10 |
| fmt | pass | 0.6 | 5 |
| l0 | pass | 16.8 | 10 (WARN) |
| l2 | pass, 1233 cases | 48.8 | 30 (WARN) |
| l3 | pass, 156 cases, 29 skipped | 19.3 | 60 |

`init/q736-stub-functions-real-roc` passes with its step 2: the real roc 0.1.0 checks the generated `main.roc` (`roc check: exit 0`). The 2 WARN lines are time budgets only (TW26).
