# Slice 279b mutation check (test agent)

Script: `mutate.sh` (log `run.log`). Mutants are made in a copy (`.tmp/mut-279b`, rsync without .tmp, .git, node_modules, .work, cloudflare-workers, research, conformance, .claude, docs; deleted by a trap). The shared `cli/` and `tests/` were not written. Each roc run: 16G cap, no swap, 600 s, heavy lock. No cap was hit.
Order: the L0 modules that cover the mutant (a mini driver), then, if they pass, the L2 cases that cover it. Base: L0 (13 modules) pass, L2 12 cases pass (pf1 to pf9, pf7b, ht2, ad35-ingest). A kill by L0 was checked for "0 compiler errors", so it is a failed expect, not a compile error. (M7 and M8 were first compile warnings "unused variable" in my mutant, exit 2, not kills. Fixed in the script.)

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Ident.of_url`: `hash` keeps the prefix (cache dir `packages/<H>`, unbundle name, Gc keep set) | killed by L0 (5 expects: IdentTest, IndexTest, FetchTest, GcTest) |
| M2 | `Ident.shown`: `roc-` dropped also when nothing is left | killed by L0 (1) |
| M3 | `Ident.of_url`: the name of a prefixed URL is the bare `owner/repo` | killed by L0 (3) |
| M4 | `Index.read_assets`: 2 assets of one prefix give a candidate from the first (no P4) | killed by IndexTest (2) |
| M5 | `Index.must_encode`: `%` is a plain character (no P7 for a `%` name) | SURVIVED L0 (IndexTest) and L2 pf2. Gap test below |
| M6 | `Index.newest_admitted`: no bare-first rule in a tie | killed by L0 (1: AddTest, IndexTest or PickTest) |
| M7 | `FullName.closure_item`: no bare-group rule in a tie (log_index decides) | FullnameTest passes; killed by L2 `registry/pf7b-add-bare-registry` |
| M8 | `ClosureIndex.candidates`: a 3-part name keeps all rows of the repo | ClosureindexTest, ClosureTest, FullnameTest pass; killed by L2 `registry/pf8-offline-prefixed` |
| M9 | `AuditResolve`: a 3-part name has no pages (old rule) | killed by L2 `update/pf9-audit-prefixed` (no L0 module covers it) |
| M10 | `Publish.assets`: P9 needs 3 assets of one prefix, not 2 | killed by PublishTest (1) |
| M11 | `PublishFlow`: the token is read again for each package | killed by L2 `publish/pf6-multi-package` (PublishTest passes) |
| M12 | `Closure.made_up`: no trailing `x` (the made-up name ends in `0`: no hash) | SURVIVED L0 (ClosureTest) and L2 ht2. Gap test below |

Result: 12 mutants. Killed by L0: M1, M2, M3, M4, M6, M10 (6). Killed by L2 only: M7, M8, M9, M11 (4). Survived: M5, M12 (2). L3 and the full suite were not run.

Notes:
- M7 and M8 pass their L0 modules. The L2 cases cover them (registry mode with one case each). A cheaper L0 test is optional: a `FullName.closure_item` row set with a prefixed group first, equal `published_at` and a lower/higher `log_index` (M7); a `ClosureIndex.candidates` call for `acme/lib/engine` with rows of 2 prefixes (M8). The existing L0 tests do not reach those branches.
- M12: the guard test at `tests/unit/ClosureTest.roc:416` says it is red without the `x`. It is not: it checks the rows, and the walk visits the path file without the Mvs URL. The lost URL shows only in Mvs (R-C2).

## Gap tests (files here; green on the unchanged copy, red on the mutant; checked by `gap.sh`)

`gap.sh`: unchanged copy "All (30) tests passed"; M5 "29 passed, 1 failed"; M12 "29 passed, 1 failed". The tests are appended to a copy; the shared tests are not edited.

| Mutant | File | Where to add | Rule |
| --- | --- | --- | --- |
| M5 | `gap-M5.roc.txt` | end of `tests/unit/IndexTest.roc` (uses `page`, `release`, `view`, `h8`) | Q279-9: a name with `%` is no package asset, P7, no candidate |
| M12 | `gap-M12.roc.txt` | end of `tests/unit/ClosureTest.roc` (uses `file`, `dep`, `node`, `u`) | R-H7, R-C2, N3: a path file `../lib/fun` (made-up name ends in `0`) needs `lex 1.1.0` while the header pins `lex 1.0.0`: `VersionConflict` |
