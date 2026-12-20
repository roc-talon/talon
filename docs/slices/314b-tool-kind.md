# Slice 314b: the kind of a release, and `tool install owner/repo` with a prefixed app

Status: the code and the tests are done and reviewed (2026-12-20). The registry part is deployed (2026-12-20); the `tln` part goes out with the next `tln` release. Source: `docs/slices/314-apps-as-tools.md` sections 2, 3, 5, 7, 9; Design Q723 (accepted 2026-12-19). Rule ids K1 to K20 are new in this file. The answers to the questions (section 10) are merged into the rules.

## 1. Scope

| Part | Content |
| --- | --- |
| Registry | Each release of the R-AP1 answer has an optional member `kind`: `package`, `platform` or `app`. A member that is missing, `null` or an unknown text means "not known". An old reader ignores the member (R-AP44). No migration |
| `tln` | `tln tool install owner/repo` and `tln x owner/repo` choose the app from the kind of the rows, by one pure function (`ToolKind.choose`). Section 3 of slice 314 is the table |
| Not in this slice | `tln add --tool`, the `[tools]` step and `tool update` (section 7: they read the GitHub list only, so they have no kind: Question Q-K6). The `app:` label (314c). `direct` mode (no change) |

## 2. Rules

| Id | Rule | Design |
| --- | --- | --- |
| K1 | The wire form of a release reads `kind` `app`, `package` or `platform` as `Ok(App)`, `Ok(Package)`, `Ok(Platform)` | R-AP1, R-AP49 |
| K2 | A missing member, `null`, `""`, `robot` and `App` (the text is case-sensitive) are `Err(None)` (not known). Never an error | R-AP51, Q723 |
| K3 | A known kind is written as its text. A kind that is not known is left out of the text (proposal P1). The text reads back to the same row | R-AP49 |
| K4 | A reader of the old record (no `kind`) ignores the member and reads the other members as before | R-AP44 |
| K5 | In one answer each release is read alone: one with `kind` and one without are both valid | R-AP44 |
| K6 | The Worker gives the kind of the artifact of each release in R-AP1 (`artifacts.kind`: app 0, package 1, platform 2) | R-AP1, R-IK7 |
| K7 | One pure function `ToolKind.choose` decides from the rows. Its result is one of `Today`, `Bare`, `Prefixed(full name)`, `Several(names)`, `NoApp` | Q723 (2) |
| K8 | A bare app (a live app row with no file prefix) always wins the name `owner/repo`, also when an app with a prefix is newer. The candidates are the rows of the bare name only | slice 314 s3 row 1 |
| K9 | No bare app and the apps have one prefix: the flow goes on as if the user typed `owner/repo/<shown>`, after one line on stderr with the full name (P2) | slice 314 s3 row 2, Q314-2 |
| K10 | No bare app and the apps have 2 or more prefixes: exit code 2 (kind `usage`), the full names, each once, in byte order (P3). No bundle is downloaded | slice 314 s3 row 3 |
| K11 | The kinds are known and no row is a live app: the failure of today (`ToolInstall.no_candidate`), exit code 2, with NO download of a bundle | slice 314 s3 row 4 |
| K12 | The kind of no row is known (an older or other registry), or there is no row: the flow of today. Also (Q-K4): with no live bare app, one row of unknown kind makes the result `Today`, also when other rows are known apps. The choice is made only from complete facts | slice 314 s5, Q-K4 |
| K13 | Only an app row that is not yanked counts as an app. A yanked bare app does not count, and the line of K9 shows the full name (Q-K8) | slice 314 s3, Q-K8 |
| K14 | A typed `owner/repo/<shown>` is the flow of today, whatever the rows say | slice 314 s3 last row |
| K15 | A version selector (`@2.0.0`) and `--json` do not change K9. The choice is by name and not by version (Q-K5): the pick then reports a version that the chosen name does not have (`acme/qux/engine has no release 1.0.0`). With `--json` the line goes to stderr, stdout is the envelope of the install of the full name (`data.name` is the full name) | R-J1, R-J2 |
| K16 | The kind is only a hint. `tln` reads the header of the bundle before the build (R-T10): a row that says `app` for a bundle that is a platform or a package is refused as today. After K9 the text `has no release with an app bundle. ... --git <name>@<tag>` has the repository `owner/repo` (Q-K7: `--git` takes a repository) | slice 314 s5, R-T10, Q-K7 |
| K17 | `direct` mode does not change: it has no kind, and `tool install owner/repo` takes the candidates of the GitHub list as today | slice 314 s5 |
| K18 | `tln x owner/repo` takes the same choice as `tool install` (K8 to K12) | R-X1 |
| K20 | A row with `withdrawn` set does not count as an app (Q-K6): a withdrawn bare app, a withdrawn prefixed app and a withdrawn only app (`NoApp`) | Q-K6, R-AP49 |
| K19 | After K9 the entry of `tools.json` has the full name (`acme/qux/engine`) and the key and binary name `engine` (the last segment) | slice 314 s3, R-T28, R-ST15 |

## 3. Tests

| Case | Rules | Layer | File |
| --- | --- | --- | --- |
| Wire: 3 kinds read | K1 | W0 | `packages/records/tests/WireTest.roc` (expect 1 of the new block) |
| Wire: missing, null, unknown text | K2 | W0 | the same file (2nd) |
| Wire: write, left out, round trip | K3 | W0 | the same file (3rd) |
| Wire: old reader | K4 | W0 | the same file (4th) |
| Wire: a mix of rows | K5 | W0 | the same file (5th) |
| Worker: `release_of_row` with the kind column; the body of a list | K6 | W0 | `worker/tests/unit/ReadsTest.roc` (3 expects at the end) |
| Worker: R-AP1 and R-AP2 give `kind` of each release | K6 | W2 | `worker/tests/cases/reads/k1-ap1-kind` |
| `choose`: bare app, bare app beside a newer prefixed app, bare app beside other kinds, bare app beside a row of unknown kind | K7, K8 | L0 | `tests/unit/ToolkindTest.roc` (4 expects) |
| `choose`: one prefix (bare platform, bare package, no bare row, `roc-` prefix, many versions, a prefix with a package only) | K9 | L0 | the same file (6 expects) |
| `choose`: unknown kind with no live bare app is `Today`; with a live bare app it is `Bare` | K12, K8 (Q-K4) | L0 | the same file (4 expects) |
| `choose`: withdrawn bare app, withdrawn prefixed app, withdrawn only app | K20 | L0 | the same file (4 expects) |
| `choose`: 2 and 3 prefixes, byte order, each name once | K10 | L0 | the same file (2 expects) |
| `choose`: packages and platforms only | K11 | L0 | the same file (2 expects) |
| `choose`: no kind known, no row | K12 | L0 | the same file (2 expects) |
| `choose`: yanked app rows | K13 | L0 | the same file (4 expects) |
| `choose`: typed prefixed name | K14 | L0 | the same file (2 expects) |
| `line`, `several_failure` | K9, K10 | L0 | the same file (2 expects) |
| One prefix: the line, the install, `tools.json` | K9, K19 | L2 | `tests/commands/cases/registry/k1-one-prefix` |
| Two prefixes: exit 2, names, no download | K10 | L2 | `registry/k2-two-prefixes` |
| No app: the text of today, no download | K11 | L2 | `registry/k3-no-app-no-download` |
| Bare app wins over a newer prefixed app | K8 | L2 | `registry/k4-bare-app-wins` |
| Kind not known: the flow of today | K12 | L2 | `registry/k5-kind-unknown-today` (green) |
| Kind says app, the bundle is a platform | K16 | L2 | `registry/k6-kind-hint-wrong` (green) |
| Selector `@2.0.0` | K15 | L2 | `registry/k7-selector` |
| `--json` | K15, K19 | L2 | `registry/k8-json` |
| `tln x` | K18 | L2 | `registry/k9-x-one-prefix` |
| Selector names a version that the chosen name does not have | K15 (Q-K5) | L2 | `registry/k11-selector-no-version` |
| After K9 the bundle is not an app: `--git` has `owner/repo` | K16 (Q-K7) | L2 | `registry/k12-kind-hint-wrong-prefixed` |
| Binary name of the bare name is taken by another tool, K9 chooses `acme/qux/engine`: it installs (G1, R-T28 after the choice) | K9, K19 | L2 | `registry/k14-key-of-bare-taken` |
| A second `tool install acme/qux` after K9: `engine 2.0.0 is installed`, no build (G1, R-T26) | K9, K19 | L2 | `registry/k15-second-install` |
| The key of the chosen name is taken by another tool: clash failure, exit 2, no download (G1, R-T28) | K9 | L2 | `registry/k16-key-of-chosen-taken` |
| `tln x acme/qux` with 2 prefixes: exit 2 and the names (G3) | K10, K18 | L2 | `registry/k17-x-two-prefixes` |
| `tln x acme/qux` with no app: the text of today, exit 2, no download (G3) | K11, K18 | L2 | `registry/k18-x-no-app` |
| `tln tool install acme/qux` against the real Worker: a bare platform and one prefixed app. The line `acme/qux: the app is acme/qux/engine`, the install (real curl, real `roc unbundle`, fake compiler), `tools.json` with the full name and the key `engine`, a second run with no build | K6, K8, K9, K19 | contract | `tests/scenarios/registry/cw10-tool-prefixed` |
| `add --tool owner/repo` reads the GitHub list only (guard) | Q-K2 | L2 | `ptool/k13-add-tool-github-only` (green) |
| `direct` | K17 | L2 | `tool/k10-direct-unchanged` (green) |

The cases k14 to k18 were made by `research/slice-314b-gen/gen_l2b.py` from k1, k9, k2 and k3, baked with `UPDATE=1`, and each exit code, stdout and stderr was read against the rules. The cw10 seed has a prefixed app: `worker/tests/tools/mk-l3w-seed.mjs` has the new optional member `prefix` (the output for the old specs is the same). The L2 cases k1, k2, k3, k4, k7, k8, k9, k11 and k12 are derived by hand from `registry/pc14-tool-prefixed` and `registry/pc15-x-prefixed` (same calls, other names). k5, k6, k7 (calls), k8 (calls), k11 (calls), k12 (calls), k10 and k13 were baked from the flow of today with `UPDATE=1` and read. The order of the `Fx` calls of k1, k4, k7, k8 and k9 is the reading of the test agent: after the choice the flow is the flow of the full name (the calls of pc14). If the code agent needs another order, it writes a dispute (TW18). The generators are `research/slice-314b-gen/gen_l2.py` and `derive_l2.py` (run once, output kept).

### 3.1 Counts

| Layer | Red now | Green now (guards) | Total new |
| --- | --- | --- | --- |
| W0 records | 4 | 1 (K2: the stub reads no kind, so "not known" holds) | 5 |
| W0 Worker | 3 | 0 | 3 |
| W2 | 1 case (`k1-ap1-kind`) and the 8 changed old cases | 0 | 1 new, 8 changed |
| L0 | 32 | 0 | 32 |
| L2 | 9 (k1, k2, k3, k4, k7, k8, k9, k11, k12) | 4 (k5, k6, k10, k13) and 5 (k14 to k18, green on the code of the slice) | 18 |
| L3 | 0 | 0 | 0 (see 7) |

## 4. Stubs and signatures (the test agent wrote them, `crash "todo"`)

| File | Change |
| --- | --- |
| `packages/records/Release.roc` | `Row` has `kind : Try(Code.Kind, [None])`. `Wire` has `kind : Try(Nullable(Str), [Missing])`. `to_wire` writes none and `from_wire` reads none (stub values, no crash, so the old tests stay green) |
| `worker/lib/Reads.roc` | `ReleaseRow` has `kind : Try(U8, [Missing])`. `release_of_row` gives `kind: Err(None)` (stub) |
| `worker/IngestRoutes.roc` | The `ReleaseRow` that it builds has `kind: Err(Missing)` (the ingest answer has no kind: not in this slice) |
| `cli/lib/ToolKind.roc` (new), `cli/lib/main.roc` | `ToolKind.choose`, `ToolKind.line`, `ToolKind.several_failure`: `crash "todo"`. The module is in the `package` list |
| `tests/unit/l0-33.roc` (new) | The driver of `ToolkindTest` |

The SQL of the R-AP1 route (`ReadRoutes.releases_sql`) and the flow (`ToolFlow`) are NOT changed: they are the code agent's.

## 5. Old tests that change

| Test | Old | New |
| --- | --- | --- |
| 15 files with a `Release.Row` literal: `tests/unit/{Closureindex,Probeshare,Yankfilter,Logsnapshot,PublishCheck,Sharequeue,Auditcheck,Smoke,Logproof,Unknownvalues}Test.roc`, `worker/tests/unit/{Ingest,Publish,ClosureQuery,Reads}Test.roc`, `packages/records/tests/WireTest.roc` | The literal has no `kind` | `kind: Err(None)` (the record type has a new required member). Nothing else |
| `worker/tests/unit/{Ingest,Publish,ZeroHash,ClosureQuery,Reads}Test.roc` (the `Reads.ReleaseRow` literals) | No `kind` | `kind: Err(Missing)` |
| 8 W2 cases of `worker/tests/cases/reads/`: `ap1-body-etag-cache`, `ap13-group-series-after`, `ap2-artifact`, `ap24-conditional-first`, `ap43-cache-refresh`, `ap43-not-found-uncached`, `ap56-case-fold`, `bookmark-session` | The exact `body` of a list answer has no `kind` and the `etag` is the SHA-256 of that body | Each release object has `"kind":"package"` (or `app`, `platform`) after `"hash"` (the members are in byte order), and the `etag` of each such body and each `if-none-match` of the case has the new value. Made by `research/slice-314b-gen/addkind.py` from the seed of each case, then read. Assumes Q-K1 (a) |

Test step 2 (contract run, test agent):

| Change | Detail |
| --- | --- |
| K1 correction | `packages/records/tests/WireTest.roc`: the expect of K1 searched `'provenance'` in a text with double quotes, so no `kind` got into the text. The search is now `\"provenance\"` and the member has double quotes. With `from_wire` giving `Err(None)` for `kind`, 3 expects fail (K1 among them) |
| Contract files with `kind` | `tests/scenarios/registry/cw1-add-releases`, `cw2-add-closure`, `cw3-install-short`, `cw5-ingest-ok` (`expect/tree.diff`: the cached body has `"kind":"package"` in each release, and the ETag follows) and `cw7-artifact` (`expect/stdout`: the diff of the real and the fake body has the line `"kind":"package"` and new line numbers). No exit code, no other stdout and no path changed |
| New case | `cw10-tool-prefixed` (section 3) |

The W2 cases with a `json` subset check (`ingest/*`, `yank/*`, `logafter/*`, `publish/*`, `move/*`) need no change: a subset ignores a new member. The ingest answer has no `kind` (K6 is for the read routes).

## 6. Output (proposed, TW24, for the review)

| # | Item | Proposal |
| --- | --- | --- |
| P1 | Wire: a kind that is not known | The member is left out of the text (as the optional members of R-AP16). Not `null` |
| P2 | The line of K9, on stderr, before any other line of the command, also with `--json` and `--quiet` is NOT hidden (it says which app runs) | `<typed>: the app is <full>`, for example `niclas-ahden/joy: the app is niclas-ahden/joy/joy` |
| P3 | The failure of K10 (kind `usage`, exit code 2) | `<typed> has apps with <n> names: <name>, <name>. Name one of them.` (the shape of `Index.only_prefixed`) |
| P4 | The text of K11 | The text of today: `<name> has no release with an app bundle. tln does not build from source by itself. Run: tln tool install --git <name>@<newest tag>` (the newest tag of the rows) |
| P5 | `--json` | No new field. `data.name` is the full name (K19). The line P2 is on stderr |

## 7. Questions (all answered in section 10; the table is kept as the record)

| # | Question | Why the test agent stopped | Recommendation |
| --- | --- | --- | --- |
| Q-K1 | Which routes give `kind`? (a) R-AP1, R-AP2, R-AP13, R-AP14 (one SQL text, `ReadRoutes.releases_sql`, one record). (b) R-AP17 closure answer (`closure/releases.sql`). Slice 314 s5 says "R-AP1" and "`closure/releases.sql`" | The 8 old W2 cases and `reads/k1-ap1-kind` assume (a) and not (b) | (a) yes. (b) no change now: `tln` reads R-AP1 for this (`FullName.read_real!`) |
| Q-K2 | `tln add --tool` (R-PT4), the `[tools]` step of `install` and `tool update` (R-T24) read the GitHub list only (fact 9). Slice 314 s3 says `add --tool` uses the registry. The GitHub list has no kind, so the table cannot run there | No L2 case for `add --tool`. A case would need a new design: a registry read in R-PT4 | Decide: (a) `add --tool`, `[tools]` and `tool update` read R-AP1 when a registry is set, as `tool install`. (b) They stay as today: `add --tool owner/repo` does not take a prefixed app |
| Q-K3 | "The group must not jump" (R-T24): `tool update` of an installed bare tool when the newest release has no bare app and a prefixed app is newer. How does `tool update` know that a prefixed candidate is an app and newer? It reads the GitHub list (no kind) | No test. Without the registry it must download each prefixed bundle to read its header | Same decision as Q-K2 (a): read R-AP1 for the group check. Then the pure function is `ToolKind.choose` plus a compare of the version. Text of the advice: `tln tool install <full name>` |
| Q-K4 | A mix of known and unknown kinds with no known bare app (for example one prefixed app and one row whose kind is not known). Which result? | The design says only "kind not known: the flow of today" for a whole answer. Left out of L0 | (a) A row of unknown kind makes the whole answer `Today` unless a bare app is known (safe). (b) Unknown rows are ignored |
| Q-K5 | A version selector `acme/qux@1.0.0`: does the choice use all rows, or only the rows of that version? | Only the case where the selector does not change the choice is tested (L2 k7) | All live app rows (the choice is by name, not by version), then `pick` says `has no release 1.0.0` if the chosen name has none |
| Q-K6 | A row with `withdrawn` set: does it count as an app? The design says only "not yanked". A withdrawn row is not a candidate (R-AP49) | No test | It does not count (it cannot be installed) |
| Q-K7 | After K9 the bundle is not an app (the kind was wrong). Which name is in the text `... --git <name>@<tag>`: the typed name or the full name? | No L2 case | The typed name `owner/repo` (`--git` takes a repository) |
| Q-K8 | A bare app row that is yanked and a newer live app with a prefix: K13 says the prefixed one wins (tested in L0). Is that wanted, or should a yanked bare app stop the choice? | Tested as K13 says literally | As K13 |

## 8. Findings

| # | Finding |
| --- | --- |
| F1 | Separate check, answered in the report: the released `tln` v0.0.5 installs a tool whose bundle has a path entry for a package (`rt: "runtime/main.roc"`) and a `roc:` pin: yes. The case is `research/slice-314b-pathcheck/` (run with `run.sh`). The real roc `check` of the unpacked bundle passes. The build used a fake compiler (a synthetic platform has no host library): the fact is about `tln` and the unpacked dir |
| F2 | `Release.Row` is a structural alias, so a default member (`?? Err(None)`) is not allowed: each literal needed `kind` (15 files). A nominal record would avoid this, but it is a larger change |
| F3 | `add --tool` reads the GitHub list (see Q-K2). Slice 314 s3 said it uses the registry: corrected in slice 314 (this step). The guard `ptool/k13-add-tool-github-only` pins the calls of today |
| F4 | With a registry and a bare name, `ClosureIndex.candidates` keeps the rows of all prefixes of the repo. So today a repo with only a prefixed app row (no bare row) installs the app under the name `owner/repo`. K9 changes the stored name to the full name for a registry only; `direct` keeps it (k10) |
| F5 | No contract case against the real Worker (`tests/scenarios/registry/cw*`) was written: it needs the Worker build and the new code. The verify step can add `cw10` |

## 9. Verify results

| Step | Result (test agent, red) |
| --- | --- |
| fmt, check | pass |
| l0 | `ToolkindTest`: 32 red (`todo`); the 32 expects pass against a throwaway reference. All other files pass. Wall time 10.8 to 12.1 s with a load average of 11 (9.8 s before): the file adds about 0.1 s of test time |
| w0 | records: 4 red. Worker: 3 red. Others pass |
| L2 | k1, k2, k3, k4, k7, k8, k9, k11, k12 red (wrong value). k5, k6, k10, k13 and all old cases pass |
| w2 | 399 pass, 9 fail (the 8 changed `reads` cases and `reads/k1-ap1-kind`) |
| l2 (`registry/`, `tool/`, `ptool/`) | 363 pass, 9 red |

### 9.1 Code agent (2026-12-20)

| Step | Result |
| --- | --- |
| check, fmt | pass |
| l0 | pass, 33 drivers. `ToolkindTest`: 32 of 32 |
| w0 | FAIL. Worker: 1241 pass. Records: 255 pass, 1 fail with each of the 2 compilers (T1) |
| w1, w2, wtrap | pass. w1: 79. w2: 422 |
| wbuild | pass, 411 s (budget 90 s), with other jobs at the same time |
| l2 | pass, 1107 cases |
| l3 | pass: 155, 23 skipped |
| registry-contract | FAIL. 4 pass, 5 fail (T2) |

Disputes (TW18). The code agent did not change these files:

| # | File | Finding |
| --- | --- | --- |
| T1 | `packages/records/tests/WireTest.roc:298` (K1) | `release_json` already has double quotes, so `replace_first("'provenance'", ...)` changes nothing and no `kind` is in the text. No code can pass. With `"\"provenance\""` as the search text, in a copy, all 256 tests pass |
| T2 | The expected files of `registry/cw1-add-releases`, `cw2-add-closure`, `cw3-install-short`, `cw5-ingest-ok` (the cached body and its ETag) and `cw7-artifact` (the diff of the real and the fake server) | They were made with a Worker that gives no `kind`. The only differences are the new member `kind`, the ETag and line numbers |

D1 rows read (local D1, `research/slice-314b-rows/rows.mjs`). The plan has `SEARCH a USING INTEGER PRIMARY KEY`: no scan of `artifacts`. The cost is 1 row more for each release.

| Page | 1 release | 10 releases | 100 releases |
| --- | --- | --- | --- |
| R-AP1 (`repo`) | 5 to 6 | 59 to 69 | 599 to 699 |
| R-AP13 (`after`) | 5 to 6 | 59 to 69 | 599 to 699 |
| R-AP14 (`group`) | 6 to 7 | 69 to 79 | 699 to 799 |
| R-AP2 (one artifact, one release) | 5 to 6 | 7 to 8 | 7 to 8 |

Mutants: 10 of 11 killed. Killed: a yanked row counts, a withdrawn row counts, an unknown kind is ignored, an unknown kind is read before the bare app, names not sorted, the bare choice keeps the prefixed candidates, `NoApp` downloads, `--git` with the full name, `kind` not written (with the fixed copy of T1), the Worker drops `kind`. Survivor: G1.

Gaps and limits:

| # | Finding |
| --- | --- |
| G1 | With a registry, the check of the binary name (R-T28) runs after the choice. Else a second `tln tool install acme/qux` after K9 can fail for a name that it does not use. No L2 case tests this: the mutant that runs the check first survives. The code agent ran such cases by hand (a repeat, and `qux` held by another tool): they pass |
| G2 | `tln x owner/repo --offline` after K9 does not find the build of the full name: `--offline` reads no list, so there is no choice. Not run, from the code |
| G3 | `tln x` with `NoApp` and with `Several` has no L2 case. Run by hand: exit code 2 and the texts of P3 and P4 |
| G4 | The yank routes (R-YK1) use the same SQL text, so their release has `kind` too |
| G5 | The release table of R-AP49 does not list `kind`. Only R-AP1 has it |

## 10. Answers (TalonRegistry, 2026-12-19; confirmed by the user, 2026-12-20)

| # | Answer |
| --- | --- |
| Q-K1 | (a): R-AP1, R-AP2, R-AP13 and R-AP14. The closure answer R-AP17 does not change |
| Q-K2, Q-K3 | Not in this slice. `add --tool`, the `[tools]` step and `tool update` read only the GitHub list today, for each tool. A registry read there is its own slice (the yank check and the log check come with it). In 314b they stay as they are. A tool that K9 installed has its full name, so `tool update` follows the right prefix. The line "The group must not jump" of 314 section 3 moves to that slice. Section 3 of 314 is wrong about `add --tool` |
| Q-K4 | (a): with no known live bare app, one row of unknown kind makes the result `Today`. The choice is made only from complete facts |
| Q-K5 | All live app rows. The choice is by name and not by version. Then the pick reports a version that the chosen name does not have |
| Q-K6 | A withdrawn row does not count as an app |
| Q-K7 | The repository `owner/repo`: `--git` takes a repository |
| Q-K8 | As K13: a yanked bare app does not count, and the line of K9 shows the full name |
| Open point of round 2 | A yanked or withdrawn row is left out before the choice, so its kind (known or not) has no effect. No row is left: `NoApp` when a row was there, because nothing can be installed |
