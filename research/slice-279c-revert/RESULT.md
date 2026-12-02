# Slice 279c mutation check

Scripts: `mutate.sh` (log `run.log`), `gap.sh` (log `gap.log`). Mutants are made in a copy (`.tmp/mut-279c`, `.tmp/mut-279c-gap`; deleted by a trap). The shared `cli/` and `tests/` were not written. Each roc run: 16G cap, no swap, 600 s, heavy lock. No cap was hit.
Base (unchanged copy of the working tree, which has the 269b changes too; none was mutated): L0 RefTest, LookupTest, InitTest, PublishTest, IndexTest pass; L2 `pc10 pc11 pc12 pc13 pc14 pc15 pc16` (9 cases with pc10b, pc10c) pass.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Ref.roc` `form_of`: `[_, _, _] if scope != Scope.Roc` becomes `[_, _, _]` (3 parts are `Full` in scope Roc too) | killed by L0 (RefTest or LookupTest, 1 expect) |
| M2 | `ToolFlow.roc` `release_list!`: no `Index.of_name` (the list of the repo is not cut to the own candidates) | SURVIVED L2 pc11, pc12, pc14, pc15 (no L0 module covers it). Gap G2 |
| M3 | `Init.roc` `github_list!`: no `Index.of_name` | SURVIVED InitTest, L2 pc13, pc16. Gap G3 |
| M4 | `ToolFlow.roc` `default_branch!`: asks the API for `repos/owner/repo/<shown>` (not `owner/repo`) | SURVIVED L2 pc11, pc12, pc14, pc15 (the call runs only when the list is empty). Gap G4 |
| M5 | `Init.roc` `is_full_name`: no `Ident.github_repo` rule (a `.` in the owner is accepted) | killed by L0 InitTest (2 expects) |
| M6 | `Publish.roc` `with_published`: `published` is the first member of `details` (prepend) | killed by L0 PublishTest (1) |
| M7 | `Publish.roc` `with_published`: an empty list adds `published: []` | killed by L0 PublishTest (1) |

Result: 7 mutants. Killed: M1, M5, M6, M7 (all by L0). Survived: M2, M3, M4. L3 and the full suite were not run. Not mutated (no time left in the 5 to 7): `Index.of_name` (`len() == 3`), `Ref` for host paths, `PublishFlow` `args.json` guard, `start_url!` `github_repo`.

Why M2 and M3 survive: the 279c cases (pc11, pc12, pc13) have one package in the repo, so the filter changes nothing. pc14 to pc16 use the registry mode, which does not call `release_list!` or `github_list!` with the filter (the registry list is cut by `ClosureIndex.candidates`). No L0 test calls `Index.of_name`.
Why M4 survives: `default_branch!` runs only for a repo with no candidate of the name. No 279c case has one.

## Gap tests (case dirs in `gap/`; `gap.sh` checks them)

`gap.sh`: unchanged copy "3 passed, 0 failed"; M2 "1 passed, 2 failed" (gapM2 and gapM4); M3 "2 passed, 1 failed" (gapM3); M4 "2 passed, 1 failed" (gapM4). The expected files were baked with `UPDATE=1` on the unchanged copy and read: no `/home/` or `/tmp` path, no baked failure. Add the dirs to `tests/commands/cases/`.

| Mutant | Case dir (copy of) | Change | Rules |
| --- | --- | --- | --- |
| M2 | `gap/gapM2-tool-two-packages` (`tool/pc11-tool-prefixed`) | the page of `acme/qux` has a newer release 3.0.0 with the package `other-<E>`. `tool install acme/qux/engine` still takes `engine` 2.0.0. Only `expect/tree.diff` differs from pc11 (the cached page, line 30) | R-SC8, R-SC3, Q279-5 |
| M3 | `gap/gapM3-platform-two-packages` (`init/pc13-platform-prefixed`) | the page of `acme/mpf` has a newer release 0.2.0 with the package `other-<E>`. `init --platform acme/mpf/engine` still starts at 0.1.0. All expect files equal pc13 | R-IN1, R-SC8, Q279-5 |
| M4 | `gap/gapM4-tool-no-such-package` (`tool/pc11-tool-prefixed`) | same page as G2, command `tool install acme/qux/nope`: no candidate of that name, exit 2, and the call `http_get https://api.github.com/repos/acme/qux` (the repo, not `acme/qux/nope`). The answer of that URL is absent from the fixture (the dir `repos/acme/qux/` holds the release list), so the branch is unknown: the text is `has no release, and its default branch is not known` | R-SC3, R-T10 |

Optional cheaper L0 test (not made): `Index.of_name` with candidates of 2 names, for a 3-part name (keeps the own name only) and a 2-part name (list as it is).
