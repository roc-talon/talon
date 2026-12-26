# Slice 347: the closure query of a want, the prefixed stop of a want, and the note of a want (Design Q748)

Phase: P1. Status: tests (red), for the human review. Test agent: this file, the design text, the tests. Code agent: after the review.

Source: the analysis of 2026-12-25 (`.tmp/slice-347/analysis.md`, probe cases of phase 1), findings F1 and F10 of slice 345 (`docs/slices/345-release-lines.md`), and the user decisions of 2026-12-25.

A want is a key of `[dependencies]` or `[overrides]` that no app header has (Design 4.3 row "no, yes", R-I5, R-I8). In the code it is a `Vars.Want` that `PickFlow.live_wants!` keeps (only for `tln install`).

## 1. The gap

| Index mode | Before the slice | Correct? |
| --- | --- | --- |
| `--registry direct` | The GitHub release list of the want, then `Index.new_entry` (the release lines) | Yes, but no note (Q748-4) and no prefixed stop (F10) |
| `--offline` | The kept R-AP1 copy, then `Index.new_entry` | The same |
| A registry | No R-AP1 read. The closure body has no group of the want (`PickFlow.roc`: `IndexQuery.groups(scoped).concat(fresh.items)`). `PickIndex.want_slots` uses `Index.new_entry` on the closure answer, which has only the rows that other entries bring (R-AP17) | No: exit 10 when the answer has no row of the want; the old version with exit 0 when the answer has an old row of it as a dep of another package |

## 2. User decisions (Design Q748, 2026-12-25)

| # | Item | Decision |
| --- | --- | --- |
| 1 | How a want gets its group with a registry | The lookup of `tln add` (CLI R-AD35): one R-AP1 read for each want, the privacy guard (R-RG4) once for each new repository, the ingest when R-AP1 answers 404. The group of R-AD35 step 5 goes in the closure query with the range of the key |
| 2 | The release lines and the closure answer (F1) | Not applied a second time: the candidates are the releases of that group in the answer. `Index.new_entry` stays only for `direct` and `--offline` |
| 3 | `owner/repo` with only prefixed packages (F10) | Stop, exit 2, in each index mode. The R-DI6 text after the key and its line (TW24 text in section 5) |
| 4 | The R-DI6 note about other URL forms | Yes: a want prints it, as `add`, `install <names>` and `init` do |
| 5 | A key of `[overrides]` with no header entry | The same path as a key of `[dependencies]` |

## 3. Rules

Design R-I5, R-I8 (changed), R-WS6 (changed); CLI R-AD35 (changed), R-DI6 (changed), R-AD37, R-DI12, R-DI14, R-RG4, R-C16, R-J2; Resolution R-OV1 (changed), R-OV2, R-LF4; Registry R-AP1, R-AP9, R-AP16 (proposal only), R-AP17, R-AP41, R-AP43; Design Q733, Q746, Q748.

### 3.1 Design edits

| File | Rule | Change (quoted, added text) |
| --- | --- | --- |
| DESIGN.md | Q748 | New row after Q747 |
| DESIGN.md | R-I8 | After "A full name needs no search.": "With a registry, the lookup of a full name is that of `tln add` too (CLI R-AD35, Design Q748): one `GET /v1/packages/{owner}/{repo}/releases` (Registry R-AP1) for each key, the privacy guard and the ingest when the answer is 404, and the group of R-AD35 step 5 in the closure query (Registry R-AP16). The candidates of the key are the releases of that group in the closure answer. In `direct` and with `--offline` the release lines of R-DI6 choose the group, as before. In each index mode, a key that names `owner/repo` whose chosen release has only prefixed packages stops with exit code 2 (CLI R-DI6), and a repository with another URL form gives the note of R-DI6. A key of `[overrides]` that the header does not have takes the same path (Resolution R-OV1)." |
| DESIGN.md | R-WS6 | Added: "It finds the package of the key with the lookup of R-I8 (Design Q748)." |
| DESIGN-CLI.md | R-AD35 (intro) | "`tln add` (R-AD2), plain `tln install` for a key that no header has (Design R-I5, R-I8, Q748), `tln tool install` and `tln x` ... then ask the registry to index its releases" |
| DESIGN-CLI.md | R-AD35 step 5 | Title: "The closure query of `tln add`, `tln install <names>` and the keys of plain `tln install` that no header has (Design Q545, Q555, Q748)". Added: "For a key of plain `tln install` the range is the range of the key in `talon.toml` (Design 4.3, Q748)." |
| DESIGN-CLI.md | R-DI6 | After the `tln add owner/repo` stop: "A key of plain `tln install` that no header has (Design R-I8) and that names `owner/repo` stops the same way, in each index mode, and the text starts with the key and its line: `<file>:<line>: the key "<key>" names <owner>/<repo>. <owner>/<repo> <tag> has only prefixed packages: <names>. Name one of them.` (Design Q748-3)." The note sentence: "`tln add`, `tln install <names>`, plain `tln install` for a key that no header has (Design R-I8, Q748-4) and `tln init` print it ..." |
| DESIGN-RESOLUTION.md | R-OV1 | Added: "An `[overrides]` key that the header does not have is found and added as a `[dependencies]` key is (Design R-I8, Q748-5): with a registry its group comes from CLI R-AD35 step 5." |
| DESIGN-REGISTRY.md | R-AP16 | NOT EDITED (not in the files of this stage). Proposal: in `groups`, "the group of `tln add`" becomes "the group of `tln add` and of each key of plain `tln install` that no header has (CLI R-AD35 step 5, Design Q748)". The present words already cover it in substance |

## 4. Readings of the test agent

| Item | Reading | Source |
| --- | --- | --- |
| The order of the reads with a registry | The order of `tln add` and `tln install <name>@<range>`: for each want, the guard (when `repo.json` is not kept), the R-AP1 read (and the ingest on 404), then the closure query. The expected calls.log come from the equivalent `install <name>@<range>` | Q748-1 |
| `direct` and `--offline` | The path of before the slice (`PickIndex.want_slots`, `Index.new_entry`), with the note and the prefixed stop added. The reads keep their order. A stop comes before the header reads of the candidates | Q748-2 ("`Index.new_entry` stays only for direct and Offline") |
| The note | Text, place, `--quiet` and `data.notes` of Q746-3, unchanged | Q748-4, R-DI6, R-C16 |
| The range in the query | The range of the key (`^1`, `^1.1`, `^0.1`, `^2`) | R-AD35 step 5, R-AD26 |
| `update` with a want | No change: `update` ignores the key, so no R-AP1 read and no group | R-WS6, R-I5 |
| A project with no want | No change in calls.log | Q748 (guard) |
| The other stops of the add path for a want (no match, a platform) | The text of `tln add` and of before the slice. No new case in this slice | Q748-1 |

## 5. Output (TW24 proposals)

| Item | Text |
| --- | --- |
| The prefixed stop of a want (stderr, exit 2) | `tln: error[usage]: <from>: the key "<key>" names <owner>/<repo>. <Index.prefixed_stop text>`. Example: `tln: error[usage]: $PROJECT/p1/talon.toml:2: the key "both" names acme/both. acme/both ws-0.1.0 has only prefixed packages: acme/both/ws. Name one of them.` `<from>` is `Vars.Want.from` (`<path>:<line>`), as the other want messages (R-I8 stale key) use |
| The note of a want | `note: acme/threads also has releases in other URL forms: github.com/acme/threads/releases/download/ws-{v}/ws-`, before the report, on stdout; `--json`: `"notes":["acme/threads also has releases in other URL forms: ..."]`; `--quiet`: none (Q746-3 unchanged) |
| The told line of a dry run with an ingest | `dry run: the registry was told about acme/limit 2.0.0 (a public release; nothing local changed)` (R-LF4, Q733 unchanged) |

## 6. Tests

| Layer | Path | Rules | Scenario | Key expected line | Red reason |
| --- | --- | --- | --- | --- | --- |
| L0 | `tests/unit/WantslotTest.roc` (new, driver `tests/unit/l0-45.roc`), expect 1: `PickIndex.want_candidates` (proposal) | R-AD35 step 5, R-AP17, R-DI6, R-I5, R-I8, Q748-1, Q748-2 | With a form: the candidates of that form only (also in another letter case, R-ID2), no second application of the lines. With no form: `Index.new_entry` and its note; no candidate | `(["threads-0.0.9"], "-")` for the chosen form while a newer bare line is in the list | Compile: `lib.PickIndex.want_candidates does not exist` |
| L0 | Same file, expect 2: `Index.want_prefixed` (proposal) | R-DI6, R-ID3, R-I8, Q748-3 | Only a prefixed package: the stop text. A bare package in another line, a shown name, no admitted candidate: none | `$PROJECT/p1/talon.toml:2: the key "both" names acme/threads. acme/threads ws-0.1.0 has only prefixed packages: acme/threads/ws. Name one of them.` | Compile: `lib.Index.want_prefixed does not exist` |
| L2 | `registry/q748-want-not-in-answer` (new) | R-I5, R-I8, R-AD35, R-AP16, R-AP17, R-AP1, R-RG4, R-DI14 | Header pf only, want `known = "acme/known@^1"`; direct, registry | Body `"groups":[{"group":"github.com/acme/known/releases/download/{v}/","range":"^1"}]`; `+ known: acme/known 1.1.0` | calls.log: no guard, no R-AP1, `"groups":[]` |
| L2 | `registry/q748-want-old-row` (new) | R-I5, R-I8, R-WS6, R-AD35, R-AP16, R-AP17 | Header pf and dep (dep depends on known 1.0.0); want `^1`; direct, registry, update | `+ known: acme/known 1.1.0`; update `nothing to change` | calls.log as above |
| L2 | `registry/q748-override-key` (new) | R-OV1, R-OV2, R-I5, R-I8, R-AD35, R-AP16 | `[overrides] known = "acme/known@^1.1"`, no header entry; direct, registry | `+ known: acme/known 1.1.0`; body range `^1.1` | calls.log as above |
| L2 | `registry/q748-want-prefixed` (new) | R-DI6, R-ID3, R-I8, R-AD35, Q746, Q748 | acme/both has only `ws-` and `core-` releases. p1 `owner/repo`, p2 `acme/both/ws`; direct and registry | p1: exit 2 and the stop text (section 5). p2: `+ ws: acme/both/ws 0.1.0` | p1 writes `+ both: acme/both 0.1.0`, exit 0 (F10); registry runs: no R-AP1, `"groups":[]` |
| L2 | `registry/q748-want-prefixed-offline` (new) | R-DI6, R-ID3, R-I8, R-AD37, R-DI12, R-IX6 | The same with `--offline` and a given kept R-AP1 copy (`fx/mtimes`) | p1: `index: cached at 2026-10-14T15:00:00Z`, exit 2, the stop text | p1 writes `+ both`, exit 0 |
| L2 | `registry/q748-want-note` (new) | R-DI6, R-C16, R-J2, R-AD35, R-I8, Q746, Q748 | The world of `q746-add-two-lines`, want `threads = "acme/threads@^0.1"`; direct, registry, `--json`, `--quiet` | `note: acme/threads also has releases in other URL forms: github.com/acme/threads/releases/download/ws-{v}/ws-`; body group `threads-{v}/`, range `^0.1` | No note; registry runs: no R-AP1, `"groups":[]` |
| L2 | `registry/q748-want-ingest` (new) | R-AD35, R-RG4, R-AP9, R-AP41, R-AP43, R-LF4, R-I8, Q733 | The world of `q733-dry-ingest-ok`, want `limit = "acme/limit@^2"`, R-AP1 404, `--dry-run` | The guard, the GitHub list, `POST /v1/releases`, R-AP1 again with the bookmark; `dry run: the registry was told about acme/limit 2.0.0 ...` | No R-AP1, no ingest, no told line, `"groups":[]` |
| L2 | `registry/q748-groups-limit` (new, a guard after the code, user approval 2026-12-26) | R-AP46, R-AP16, R-AP78, R-I3, R-I8, R-AD35, Q748 | 300 free header groups (acme/g001 .. g300 at 1.0.0, each with the range `^2`), the held platform, and the want `known = "acme/known@^1"`: 301 groups. `given/` made by `research/q748-want-query/groups-limit.py` | stderr `tln: error[internal]: the closure query has 301 groups, over the limit of 300: the project is past what Talon supports now`, exit 1; no `http_send POST .../v1/closure`. The guard and the R-AP1 read of the want come before the stop | Guard: green (expected files made with UPDATE=1 on the code of the slice) |
| L2 | `registry/q748-no-want` (new) | R-I5, R-I8, Q748 | Every key is in the header; direct, registry | `nothing to change`; calls.log of before the slice | Guard: green |
| L2 | Guards: `registry/op3-install-skipped`, `al2-install-query`, `of4-*`, `of5-*`, `of6-*`, `add/q746-*`, `registry/q746-*` | (their own) | No change | (their own) | Green |

How the expected files were made (read, each one):

| File | Made by |
| --- | --- |
| stdout, stderr, tree.diff | UPDATE=1 on the equivalent case with `install <name>@<range>` and the want line taken out of `talon.toml` (prototype tree `.tmp/slice-347/proto/`); then `== install <ref> ...` became `== install ...`, the line `$PROJECT/pN/talon.toml: <key> = "<range>"` was taken out, and `"toml":[{...}]` became `"toml":[]` in JSON. The prefixed stop text was written by hand (section 5) |
| calls.log | `research/q748-want-query/hybrid.py`: the registry runs from the prototype; the `direct` and `--offline` runs from the code of be07062df (`.tmp/slice-347/today/`), a stop run cut before its first header read (`random`) after the index read |
| Checks | No `/home/` path; no `"toml":[{`; each run has its intended exit code |

Note: the fake HTTP answer of `POST /v1/closure` is static (the same answer for each body). So in `q748-want-not-in-answer`, `q748-want-old-row` and `q748-override-key` the stdout is the same before the slice, and the red is in calls.log (the body and the reads). The probes of phase 1 (answers that a registry gives for `"groups":[]`) showed exit 10 and the silent 1.0.0.

### 6.1 Existing cases that change

None predicted. Reasons:

| Group | Why no change |
| --- | --- |
| Registry cases with a want | None. Every registry case with `[dependencies]` or `[overrides]` (`al2-install-query`, `of6-online-count-series`, `share/sh51-send-install`, `share/sh62-no-send-roc-update`) has the key in the header. The other registry cases with `owner/repo@` text have it in `[tools]` or `[audit]` |
| `direct` cases with a want (`resolve/rs-*`, `update/up1-flow`, `workspace/ws1-closure-keys`) | They keep the path of before the slice (section 4). Their repositories have one URL form each, so no note; none is `owner/repo` with only prefixed packages |
| `--offline` with a want (`registry/op3-install-skipped`) | The same path; `acme/json` has one URL form |

If the code agent routes `direct` and `--offline` wants through `PickIndex.choose!` (the add path), the order of the reads changes (the header of the new candidate first; with `--offline` one more read of the kept R-AP1 copy). That is a dispute item (section 10), not a choice of the test agent.

## 7. Red output (2026-12-25, base be07062df)

| Run | Result |
| --- | --- |
| L0 `tests/unit/l0-45.roc` | Compile errors: `lib.PickIndex.want_candidates does not exist`, `lib.Index.want_prefixed does not exist` (2 compiler errors, 0 passed) |
| L0 prototype (`research/q748-want-query/WantProto.roc` with `proto-driver.roc`, the 2 functions written there) | 2 passed: the rows can all pass together |
| L2 `q748 op3-install-skipped al2-install-query of4 of5 of6 q746` | 28 passed, 7 failed: the 7 new red q748 cases. `q748-no-want` and each guard passed |

## 7.1 Open: duplicate groups (R-AP63)

| Item | Text |
| --- | --- |
| The problem | When one group text is in `groups` of a closure query 2 times with different ranges (or series), the registry applies both as AND (Registry R-AP63). The answer can then miss releases that one of the 2 items needs |
| Before this slice | Nothing merges duplicates. The problem existed before slice 347: `tln add X` with a free header variable of the group of X, and 2 free variables of one group with different series |
| Slice 347 | The wants add new ways: a want and a header entry of one group, and 2 wants of one package |
| Decision | The user, 2026-12-26: a new slice. Direction: the client merges the items of one group text: one covering range (lowest lower bound to highest upper bound; no range when one item has none or no covering range exists), the series dropped when they differ, and each slot filters the answer again (slice 348, Q749). The registry check that refuses duplicates is TalonRegistry slice 349 (Q750), live only after the tln release with slice 348 |

## 8. Out of scope

| Item | Note |
| --- | --- |
| A want that is a platform, a want with no match (registry) | The text of the add path; no new case |
| A workspace want with more than one member | R-WS6 stop, unchanged |
| Registry R-AP16 words | Proposal in 3.1, for the stage that may edit DESIGN-REGISTRY.md |

## 9. Questions

| # | Question | Proposal |
| --- | --- | --- |
| Q347-1 (TW17) | None open. The read order of `direct` and `--offline` is a reading (section 4) from Q748-2 | - |

## 10. Disputes (from the code agent)

## 11. Verify results
