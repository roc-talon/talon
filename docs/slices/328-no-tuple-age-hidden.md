# Slice 328: a `no_tuple` failure names the releases that `min-release-age` hid (Design Q733)

Status: code. Tests by the test agent, approved by the human. Code agent: this file.

## 1. User decisions (Design Q733 (15))

| # | Decision |
| --- | --- |
| a | A compiler fits when the rerun with the age off finds a tuple, also with `--no-check` |
| b | In `upgrade`, a nightly that is not installed is not in the domain of a movable nightly: no line names it |
| c | `install` uses `tln install owner/repo@<v>` |
| d | The limit of the 3 newest and `and <N> more hidden by min-release-age` applies to compilers too |

## 2. Scope

| Item | Rules |
| --- | --- |
| After a `no_tuple` failure of the solver, the search runs again with only the age filter off (same ranges, held values, snapshot, yanks, facts). The lines of case 1 (`fits`) and case 2 (`It is not checked.`) | R-C17, R-C18 |
| The empty-domain text splits `too new` into `<a> hidden by min-release-age, <k> after the snapshot`. `, <N> yanked` goes after the inner brackets | R-C19, R-C6 |
| The fix block (`  fix: `, `       or `), with `owner/repo` for a new entry and the alias for an entry that exists, `tln roc use <id>, then run the command again` for a compiler | R-C20 |
| `--json`: `error.details` has `hidden_by_age`, `min_release_age`, `fix` | R-C21, R-J5 |
| `tln roc use <exact id>` of a young installed compiler: the R-C7 compiler note | R-U1, R-C7 |
| `--dry-run` that sent ingests: `dry run: the registry was told about ...` (stdout after the dry-run line; stderr after an error; `data.notes` with `--json`) | R-LF4, R-DT5, R-AD35 |

## 3. Code

| File | Change |
| --- | --- |
| `cli/lib/NoTupleAge.roc` (new) | `explain` (packages and compilers), `explain_compilers` (the compiler slot alone). Pure |
| `cli/lib/Pick.roc` | `hidden` (the releases that the age alone hid, per open slot). `first_failure` splits the count (R-C19). `with_yanked` works with the inner brackets |
| `cli/lib/Age.roc` | `age_text`, `setting_text` (the `<n>` and `<m>` of R-C7) |
| `cli/lib/PickLoop.roc` | `step_of` (the step input of a search), `known_facts!` (facts from the closure answer and the package cache, no download) |
| `cli/lib/PickFlow.roc` | `age_hidden!` after `with_yanked_count` and `with_close_versions`, on the search that failed last. The told ingests go into the request |
| `cli/lib/RocInstall.roc`, `ResolveSelect.roc` | `range_aged`: the hidden compilers of `[toolchain] roc` for a resolving command (`aged`) |
| `cli/lib/RocUse.roc` | `exact_note!`: the note for a young installed exact id (one read of its `.talon.json`) |
| `cli/lib/Fail.roc`, `Out.roc` | `ingested`, `told`, `told_text`, `with_ingested`. `Out.fail` prints the told line after the error; `error.details.notes` has it |
| `cli/lib/FullName.roc`, `UnknownValues.roc` | `read_told!`, `settle!` give the accepted ingests (200, 201) |
| `cli/lib/InstallFlow.roc`, `Install.roc`, `Update.roc`, `Upgrade.roc`, `ResolveBase.roc` | `Done.told`, `Request.told`, `Request.typed` (`add` or `install` for the fix line). The told line after `dry run: nothing was written` |

## 4. Flow of the rerun

```mermaid
flowchart TD
  A[search fails: no tuple works] --> B{Pick.hidden: a release that the age alone hid?}
  B -- no --> Z[failure as it is]
  B -- yes --> C[Oracle.step with min_age 0]
  C -- Need --> D[known_facts!: closure answer, package cache] --> C
  C -- Done --> E[case 1: fits, old enough at]
  C -- Fail or no new fact --> F[case 2: It is not checked]
  E --> G[lines, fix block, details]
  F --> G
```

## 5. Open points

| # | Point |
| --- | --- |
| 1 | The rerun reads the facts that Talon has (closure answer, package cache) with no probe. A probe verdict (ladder) is not in the rerun, so `fits` can be wrong for a tuple that a probe would refuse. Only solver failures (`no tuple works: ...`) get the lines |
| 2 | The free nightly of `upgrade` (compiler slot in the oracle loop) gives no compiler lines. Only `[toolchain] roc` with no installed compiler in range (`ResolveSelect.ranged!`) does |
| 3 | The told text for 2 or more names is not in the design. Proposal: `acme/a 1.0.0, 0.9.0, acme/b 2.0.0` |
| 4 | Tool commands that ingest in a dry run (`tln tool install --dry-run`) print no told line |
