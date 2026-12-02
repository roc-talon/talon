# Slice 267 (draft): Roc releases in the registry (Design Q648, Q649)

Layout decided 2026-12-02 (relayed by talon-bf): Registry R-IK9 (5/12/13/25/9). D-ID-a to D-ID-e are superseded. The code waits for the OK of the design text in this session.

Phase: P2. Status: DRAFT for review, 2026-12-02. No code, no deploy, no migration, no leaf. Ids of the slices of this work: 267 to 270.

## 1. Facts

| Fact | Source |
| --- | --- |
| Live nightly ids: 5571305371291 to 5579422150289 (134 rows) | D1, 2026-12-01 |
| SQL order of compilers: `nightly >> 28`, then `t`, then the id (R-MX16) | `worker/sql/closure/prefix.sql`, `worker/sql/compat/`, `sql/0002_triggers.sql` |
| `toolchains_leaf_check` has the group `roc-lang/nightlies:` in its text | `sql/0002_triggers.sql` (a migration is needed) |
| A row that is written is never written again (R-PU9), and a leaf is permanent | Registry 7 |

## 2. Drafts (for the user, permanent after the first leaf)

| Id | Draft | Reason |
| --- | --- | --- |
| D-ID | Tag `X.Y.Z` (decimal, no leading zero, no `v`, no prerelease), X at most 15, Y and Z at most 1023: `id = (2^19 + X * 2^20 + Y * 2^10 + Z) * 2^28`. Every other text has no id. | From the tag alone, as each route needs (two lines need no date). Each nightly id is under 2^47 and each release id is at least 2^47, so `id >= 2^47` is the line. `id >> 28` is the version order, so the sort texts of R-MX16 stay. Each id is under 2^53, so a JavaScript number is exact. Cost: a release id takes 8 bytes in SQLite (a nightly 6). A version over the limits has no id and needs a design change. |
| D-ID-b | As D-ID, plus `2^28 - 1`: bits 0 to 27 are the largest value for a final release. Recommended. | The order and the limits stay, and a prerelease could later get a smaller value, before its final. With D-ID the bits are 0, and a later prerelease would sort after its final. No prerelease is listed now (Q650 D3). |
| D-ORDER | In the release line the order is the id alone. In the nightly line it stays `nightly >> 28`, then t, then the id. | A prerelease and its final have one `id >> 28`, so the texts of R-MX16 would compare t before the id, and a prerelease that is published after its final would sort after it. Today no two listed releases share `id >> 28`, so both orders agree. |
| D-LEAF | Group `roc-lang/roc:<target>`, version the tag, hash `sha256:<hex>` | The form of R-SG3. The repo follows from the form of the tag, so `records.Toolchain` needs no new member, and R-AP80 builds the URL from it. |
| D-ASSET | Exactly `roc-<target>-<tag>.tar.gz`, or `.zip` for `windows_x86_64`. Equality, not a prefix. | `roc-source-*` and `*.wasm.zst` do not match |
| D-DONE | A release: all 5 targets that 0.1.0 has, each with a digest and a size, else 422 and nothing is written. A nightly: published at least 60 min ago, else 422 (a nightly can lack a host for good). | A read during an upload must not record a part for ever |
| D-LINE | `LAG`, epochs, runs, nearest, transitions and the window are made in one line only (partition by `id >= 2^47`). A window with no end, or with ends in two lines, gives each line its own part. | Q648; the F10 trap of the audit |

### A broken release after its leaf (D-STOP, question for the user)

A toolchain row never changes (R-RE6, R-PU10), and there is no yank of a toolchain row. So a release that GitHub later marks as a prerelease, or that is broken, stays listed, and it stays the automatic default of each new project and first install (Q649) until a newer release is listed. The leaf stays in each option.

| Option | What | Cost |
| --- | --- | --- |
| (a) | Nothing: wait for the next release. The 2 days of `min-release-age` are the only time to react, and no switch uses them. | none; no stop |
| (b) | Operator yank of a compiler tag, for releases and nightlies: a mutable row beside `toolchains` (as `releases.yanked`), shown as a member of R-AP49 `Toolchain`. Automatic choices skip a yanked compiler. A pin and a named compiler still work, with a warning. | A migration, a route or a runbook, the records row, the CLI filter. The member must be in the wire form and the CLI must read it in 0.0.2, or a 0.0.2 client never learns of a yank. |
| (c) | As (b), and the Worker also follows the prerelease flag of GitHub (as `withdrawn` of a package) | As (b), and a poll of GitHub |
| (d) | (b) in two steps: 0.0.2 has the member and the client filter, the registry has the column, and the operator sets it with a D1 runbook. No route now. | Smaller than (b) |

Condition for (b), (c) and (d): "yanked" and "not listed" are different answers. A yanked compiler keeps its row, so it never takes the GitHub path of Q647. Only an exact name or a pin can use it, and it still needs the hash and the log check. (Condition of talon-bf, 2026-12-02; part of the question to the user.)

Recommendation: (d). Incremental rows are read by `after` (R-AP47), so a client with a kept list does not see a later change of an old row: the yank state needs its own read, or the list must be read whole. This is part of the work.

## 3. Check of D-ID (to be a W0 test and a records test)

The numbers are the same for D-ID and D-ID-b.

| Tag | `id >> 28` |
| --- | --- |
| 0.1.0 | 524288 + 1024 = 525312 |
| 0.1.1 | 525313 |
| 0.2.0 | 526336 |
| 1.0.0 | 1572864 |

## 4. The layout D-ID-c (proposal of talon-bf, OPEN), checked 2026-12-02

`id = 2^52 + X * 2^40 + Y * 2^24 + Z * 2^8 + P`. X at most 4095, Y and Z at most 65535. P: 2 bits of kind, 6 of number, 255 = final.

| Check | Result |
| --- | --- |
| Largest id | 2^53 - 1, exact as a double, in `json_extract` and in a STRICT INTEGER column |
| The line | Each release id is at least 2^52, each nightly id is under 2^47. `id >> 28` of a release is at least 2^24, over each nightly (under 2^19) |
| `ORDER BY nightly >> 28, t, nightly` (today) | WRONG in SQLite: 0.1.0 < 0.1.0-rc < 0.2.0 < 0.1.5 when published in that order |
| The order of D-ORDER | Right: 0.1.0-rc < 0.1.0 < 0.1.5 < 0.2.0, and the nightlies first |
| `sql/0001_init.sql`, 0003, 0004 | No CHECK or range on `nightly`. `WITHOUT ROWID` keys: 8 bytes in place of 6 for release rows |
| A bound `<` with the top id + 1 | 2^53, not a safe integer. No code does this today. Rule: compare with `<=` |
| Texts with `>> 28` that must change | `worker/sql/closure/prefix.sql`, `worker/sql/compat/artifact_runs.sql`, `artifact_hints.sql`, `sql/0002_triggers.sql` (new migration), `sql/tests/cases/closure/c1-random-reference/test.mjs`, `sql/tests/cases/triggers/t3-transitions/setup.sql` |

## 5. Risks of the first release row

| Risk | What to do |
| --- | --- |
| ROLLBACK. The old Worker orders with the old text and has no line cut. After the first release row, a rollback gives runs and epochs across the lines, and a wrong order. | Deploy the SQL and the line cut first, with no release listed. List the first release only in a later step, after the smoke checks. After that step a rollback target must have the line cut. |
| Adding rows for missing targets (D-DONE) | Step 2 of R-AP57 answers with no GitHub read when the tag has rows. It must read again for a tag with missing targets, but not for ever: a limit by age (for example 7 days). The batch is per (nightly, target) already (R-SG8 row 6), so a written row does not change. A new row has a new log index, so R-AP47 clients see it. |
| A young tag (under 120 min) | 422. The bot warns and goes on (BotFlow), and takes it at the next run; the cron takes it. |

## 6. The layout D-ID-d (proposal of talon-bf, OPEN), checked 2026-12-02

`id = 2^62 + X * 2^50 + Y * 2^34 + Z * 2^9 + P`: 12, 16, 25 and 9 bits; P 511 = final. The largest id is 2^63 - 1, exactly. Test: `research/release-id/id62.mjs` (Miniflare D1; not remote D1).

| Check | Result |
| --- | --- |
| Ids over 2^53 in this Worker | Not new: the `names` ids and `artifact` are 64-bit already, bound as text and read with `CAST(... AS TEXT)` (R-IK2), live in production |
| Read of a compiler id into Roc | One place: `worker/lib/Daily.roc:30`, with `CAST(t.nightly AS TEXT)`. All other statements give the tag |
| Text bind to an INTEGER column with no CAST (`WHERE nightly = ?`, `ToolchainRoutes.roc`), and with CAST | Exact, a neighbour id does not match, and both use the primary key |
| `INSERT ... SELECT ?` into a STRICT table, `json_extract` of a JSON number | Exact, typeof integer |
| A text of 2^63 or more | `CAST` clamps to 2^63 - 1 (the top id). A plain insert is refused. `Id` makes an I64, so no such text is made. Never use the top id (4095.65535.33554431 final) as a sentinel |
| A plain read in JavaScript (a tool, `wrangler d1 execute`) | Rounded, with no error. A tool must CAST. `research/d1-dump/` repairs rounded values already |
| The order of today | Wrong for 0.1.0-rc and 0.1.0 (t before the id). `id >> 28` still separates X and Y, but not the low 19 bits of Z: patches go by t. D-ORDER stays mandatory |
| Cost | 8 bytes for a release id in each key and index |

## 7. Answers of the user, 2026-12-02 (relayed by talon-bf), and what follows

| Item | Text |
| --- | --- |
| Layout | D-ID-d (12, 16, 25, 9) is accepted. Why 62 bits: an i64 has 64, one is the sign, and bit 62 is the mark of the release line. |
| P (9 bits) | `P = kind * 128 + number`. Kind 0 alpha, 1 beta, 2 rc, number 0 to 127. Kind 3 has one value: 511, a final. Today only finals get an id (Q650 D3). |
| D-DONE | Age 120 minutes. A later read adds rows for missing targets for 7 days after `published_at`, and never changes a row. |
| Switches | Two settings. Order: deploy with both off; nightly listing on, one nightly is seen; the PUT right of the bot off; release listing on. Each step needs the OK of the user. |
| `-safe` | Not in 0.0.2. What keeps a second build of one id open: section 8. |

## 8. A second build of one compiler (flavor), checked

| Part | Open later? |
| --- | --- |
| `toolchains` key (nightly, target), leaf group `<repo>:<target>`, R-AP49 | Yes, with a flavor in the target text (for example `linux_x86_64-safe`). No schema change: the leaf check uses `NEW.target`. A client skips a target it does not know. |
| R-AP57 step 2 (rows of another tag with the same id: 422) | A code change later, as `<tag>-safe` has the same id |
| The leaf check `version = NEW.tag` and the group by id with `MIN(tag)`, `MIN(published_at)` | A `-safe` row has another tag and time. `MIN(tag)` gives the plain tag (it is a prefix), but `MIN(published_at)` takes the earlier of the two, so it can move t. Filter the flavor in d0 then |
| `compat` (artifact, nightly, target, source) | NOT open: no flavor, so a result of a `-safe` build would be stored as a result of the plain build. Do not post such results |
| D-DONE 7 days of added rows | A flavor row must not count as a missing target |

## 9. The `-safe` twins (Q657: accepted by the user, 2026-12-02, relayed by talon-bf; Registry slice 278)

| Item | Proposal | Reason |
| --- | --- | --- |
| Id | The id of the plain compiler with code 2 (nightly) or 3 (release) in place of 0 or 1. So `twin = plain + (2 << 59)` | The twin of a selected compiler is one sum; no table of pairs |
| Tag | `<plain tag>-safe`. Only this one suffix. | The upstream form |
| Leaf group | The repo of R-SG3, `roc-lang/nightlies:<target>`; version = the tag text (`...-safe`) | The group names the source repo, as D-LEAF. The tag text keeps the two apart, and a leaf has no id. A second group would be a second text for one repo. |
| Asset | `roc_nightly-<target>-` + text + `-safe.tar.gz` (`.zip` for Windows); exactly one for each target | As R-CV2. A plain release must not take an asset that ends with `-safe` |
| Listing | The cron lists each final `-safe` release of the repo as its own tag, with D-DONE (120 min, rows added for 7 days). A twin with no plain compiler, or a plain one with no twin, is listed as it is. | The twin comes 8 s later and is its own GitHub release |
| Bot | No runs on twins in 0.0.2. The client probes a twin itself. | Doubles the bot cost. Facts of a twin must stay its own (R-IK9 lines), so a plain fact never counts for a twin, and the other way |
| Automatic choices | Never a twin, except the machine setting of slice 277 (the twin of the selected compiler) | A twin is chosen only by the user |

## 10. Tests (red)

Test agent, 2026-12-02. Tests and stubs only, no product code (TW18). Scope: records `Id` and the SQL order of R-IK9. The Worker routes are a later slice.

### 10.1 Stubs and names

| File | What | Note |
| --- | --- | --- |
| `packages/records/Id.roc` | `compiler_id : Str -> Try(I64, [NotACompiler])`, `line : I64 -> I64`, both `crash "todo"` | New names. `nightly_id` keeps its name, type and callers (`worker/lib/Compat.roc`, `Publish.roc`, `Hints.roc`, `ClosureQuery.roc`, `Toolchains.roc`, `worker/*Routes.roc`). It gets only the B5 date bound. The callers move to `compiler_id` in the route slice. |
| `sql/0005_compiler_lines.sql` (for the code agent; the user, 2026-12-02: slice 268 moves to 0006) | The new migration: `DROP TRIGGER` and `CREATE TRIGGER` of `sweeps_transitions_insert` and `sweeps_transitions_update` with the R-IK9 order, and of `toolchains_leaf_check` with the group of R-SG3 (Q267-T3) | `sql/0002_triggers.sql` stays as it is (applied in D1). |
| `worker/sql/closure/prefix.sql`, `nearest.sql`, `worker/sql/compat/artifact_runs.sql`, `artifact_hints.sql` (for the code agent) | `d`: the R-IK9 order, a global unique `ord` with a gap between lines, `prev` per line. `nearest.sql`: a `before` fact only in the line of the first place of E, an `after` fact only in the line of the last place of E (R-AP83) | `nearest.sql` was not in the list of section 4: c4 and c5 need it. The compat statements have no window, so R-AP83 does not apply to them. |

### 10.2 Tests

Runs: `scripts/test.sh` step_records (both pins), and `node sql/tests/run.mjs c4-lines c5-window l1-lines t7-lines t8-leaf` (W1).

| Test | File | Rules | State | Why it fails now |
| --- | --- | --- | --- | --- |
| Nightly ids unchanged (live `nightly-2026-11-27-f79ae91` = 5579422150289, `nightly-2026-11-13-03dce41`, the R-IK4 example 5566048545575, month name form) | `packages/records/tests/CompilerIdTest.roc:9` | R-IK9 code 0, R-IK4 | RED | `compiler_id` is `crash "todo"` |
| `compiler_id` = `nightly_id` on nightly tags | `CompilerIdTest.roc:12` | R-IK9, R-IK4 | RED | crash |
| 0.1.0, 0.1.1, 0.0.0, 26.1.0 | `CompilerIdTest.roc:15` | R-IK9 code 1 | RED | crash |
| Final 0.1.0 (P 511) above the largest later rc (P 383), below 0.1.1 | `CompilerIdTest.roc:18` | R-IK9 P, Q650 D3 | RED | crash |
| Carries: 0.1.33554431 < 0.2.0, 0.8191.33554431 < 1.0.0 (exact values) | `CompilerIdTest.roc:24` | R-IK9 | RED | crash |
| Top 4095.8191.33554431 = 2^60 - 1 | `CompilerIdTest.roc:27` | R-IK9 | RED | crash |
| Twins: nightly, month form, 0.1.0, top (2^61 - 1) | `CompilerIdTest.roc:30` | R-IK9 codes 2, 3, Q657 | RED | crash |
| twin = plain + (2 << 59) for 7 plain tags (with both date bounds) | `CompilerIdTest.roc:36` | R-IK9, Q657 | RED | crash |
| Date range ends: 1970-01-01 sha 0 is id 0, 3405-06-14 fffffff is 2^47 - 1 | `CompilerIdTest.roc:39` | R-IK9 B5, R-IK4 | RED | crash |
| `nightly_id` refuses 1969-12-31, 0000-01-01, 3405-06-15, 9999-12-31 | `CompilerIdTest.roc:45` | R-IK9 B5 (Q651 A) | RED | `nightly_id` has no date bound today: it gives a negative id before 1970 and an id of 2^47 or more from 3405-06-15 |
| `compiler_id` refuses the same dates and their twins | `CompilerIdTest.roc:47` | R-IK9 B5 | RED | crash |
| 33 texts with no id: `v0.1.0`, `01.1.0`, `0.01.0`, `0.1.00`, `4096.0.0`, `0.8192.0`, `0.0.33554432`, a U64 overflow, `0.1`, `0.1.0.0`, `0.1.0-rc1`, `0.1.0-rc.1`, `0.1.0_RC1`, `0.1.0+build`, `0.1.0-rc1-safe`, `-safe-safe`, `-SAFE`, `nightly-...-safe-x`, `nightly-...safe`, a twin of a bad date, ... | `CompilerIdTest.roc:88` | R-IK9, Q650 D3, Q657 | RED | crash |
| `line`: codes 0, 1, 2, 3 | `CompilerIdTest.roc:91, 93, 95` | R-IK9 | RED | `line` is `crash "todo"` |
| `line`: code 14 is 14 << 12 + sub (57351, the last code-14 id 61439), code 15 is 15 | `CompilerIdTest.roc:98` | R-IK9 code 14 bound | RED | crash |
| `line` of a negative id (codes 16 to 31): -1 and -16, an arithmetic shift as in SQLite | `CompilerIdTest.roc:101` | R-IK9 | RED | crash |
| c4-lines request 1 (no window end): epochs N1 to N2 and rc to 0.2.0; runs split at each line; twin facts their own run; hints in the R-IK9 order | `sql/tests/cases/closure/c4-lines/` | R-IK9, Q648, Q651 D-LINE, D-ORDER, Q657, R-MX16 | RED | One run `N1 .. 0.2.0` across the line; epoch `0.2.0 .. N2s` across the line; hints `0.1.0, 0.1.5, 0.1.0-rc1, 0.1.1` (t order) |
| c4-lines request 2 (window held N2) | same | R-IK9, D-LINE | RED | `nearest` gives `0.1.0` (stable line) as `after` |
| c4-lines request 3 (window held 0.1.1, id bound as text) | same | R-IK9, D-ORDER | RED | `0.1.1` is its own epoch (rc after 0.1.5 in t order), so no epoch and one run `0.1.1 .. 0.1.1`; `nearest` reaches the twin line |
| l1-lines: `artifact_runs` of A is 3 runs (one for each line), of B 3 runs; `artifact_hints` in the R-IK9 order | `sql/tests/cases/compat/l1-lines/` | R-IK9, R-AP4, D-LINE, D-ORDER | RED | One run `N1 .. 0.2.0`; hints in t order |
| t7-lines: sweeps of 7 compilers write 5 transitions rows, each in one line, in version order. The release rows have leaves in `roc-lang/roc:<target>` (R-SG3) | `sql/tests/cases/triggers/t7-lines/` | R-IK9, R-MX12, R-MX16, R-SG3, D-LINE, D-ORDER | RED | Setup fails now: `leaf-missing` for the first release row (the old leaf check). With only the leaf check fixed, the rows are `0.1.0 <- N2` (across the line), `0.1.5 <- 0.1.0`, `rc <- 0.1.5`, `0.1.1 <- rc`, `0.2.0 <- 0.1.1` |
| c5-window-two-lines request 1 (from N2 in line 0, to 0.1.1 in line 1) | `sql/tests/cases/closure/c5-window-two-lines/` | R-AP83, R-IK9 | RED | Run of A `N2 .. 0.1.1` across the line (with 0.1.5 in it); `nearest` `after` of A is 0.2.0, not 0.1.5; hints in t order |
| c5 request 2 (from N2 in line 0, to N2s in line 2: line 1 in full) | same | R-AP83 | RED | One run of A `N2 .. 0.2.0` across the line; hints in t order |
| c5 request 3 (from 0.1.0, no `to`: the rest of line 1, line 2 in full) | same | R-AP83, R-AP60 | RED | `nearest` `before` gives N2 and N1 (line 0) and not 0.1.0-rc1; hints in t order |
| t8-leaf-lines: a release leaf in `roc-lang/roc:<target>` is accepted, in `roc-lang/nightlies:<target>` refused; a nightly and each twin (codes 2 and 3) need `roc-lang/nightlies:<target>` | `sql/tests/cases/triggers/t8-leaf-lines/` | R-SG3, R-IK9, Q657 | RED (2 steps), GUARD (6 steps) | The old check refuses `0.1.0` in `roc-lang/roc` and accepts `0.1.1` in `roc-lang/nightlies`. The nightly and twin steps (codes 0, 2, 3) pass now and must still pass |
| Nightlies unchanged | `closure/c1-random-reference`, `c3-order-window`, `triggers/t3-transitions` (not changed) | R-MX16 | GUARD (pass) | Nightly only. They must stay green with the new SQL. c1 stays a nightly-only reference: the client inference of section 4 has no lines. |

Check of the expected rows: `research/slice-267-ref/` is a private reference of the R-IK9 text (not the product): with `CLOSURE_SQL_DIR` and `COMPAT_SQL_DIR` on it, c1 to c4, a1 and l1 pass on sqlite and D1; `node research/slice-267-ref/check-triggers.mjs` passes t3 and t7 with its `0005_lines.sql`.

The reference also has the R-SG3 leaf check (`0005_lines.sql`): with it, `check-triggers.mjs` passes t3, t7 and t8. c1 to c5, a1, l1, m1 and m2 pass on the reference SQL (sqlite and D1).

### 10.3 Questions (TW17) and the answers of the user, 2026-12-02 (relayed by the coordinator)

| Id | Question | Answer | Tests |
| --- | --- | --- | --- |
| Q267-T1 | A window with ends in 2 lines: which part of each line? | Each end line answers for the part of the window in that line; each line between them answers in full, in the global `ord` order (Registry R-AP83, Design Q660) | c5-window-two-lines (closure). Not in compat: `artifact_runs` and `artifact_hints` have no window. |
| Q267-T2 | A window with both ends in one line: no facts of the other lines? | Yes, as tested (R-AP83) | c4 requests 2 and 3 |
| Q267-T3 | The group of a release leaf, and which slice changes `toolchains_leaf_check` | Slice 267, in `sql/0005_compiler_lines.sql`: `roc-lang/roc:<target>` for a release id (odd code), `roc-lang/nightlies:<target>` for a nightly id and a twin id (R-SG3) | t8-leaf-lines; t7 has the leaves and no DROP |
| Q267-T4 | `line` of an id under 0 | Keep the 2 Roc tests. Only SQL needs negative ids | `CompilerIdTest.roc:101` |
| Q267-T5 | R-SG3 gives `roc-lang/roc` to an odd code and `roc-lang/nightlies` to a twin. Code 3 (a release twin) is both. Which group? | Answered by the design text: R-SG3 gives every twin id (codes 2 and 3) the group `roc-lang/nightlies:<target>`, as Design Q657 does | t8-leaf-lines: `0.1.0-safe` in `roc-lang/nightlies` is accepted, `0.1.1-safe` in `roc-lang/roc` is refused |

### 10.4 Design text that disagreed with R-IK9 (fixed by the lead, 2026-12-02)

| Place | Text | Conflict |
| --- | --- | --- |
| R-IK9, last paragraph | "A tag that is not a nightly tag has no id: when roc publishes its first release that is not a nightly (R-CV1), a design change gives its id." | The table of R-IK9 gives code 1 to stable releases. |
| R-IK2, table row "Nightly" | `nightly`, "under 47 bits" | A stable id is 2^59 or more, a twin 2^60 or more. |
| R-IK2, after the rules table | "The other integers (nightly, ...) are below 2^53, and they need no cast" | A stable or twin id needs text binding and `CAST(... AS TEXT)` (R-IK9 says so). |
| R-MX16, row "The order of nightlies" | `nightly >> 28`, then t, then the id | R-IK9 gives the line first and the id in an odd line. |
| R-SG3 | group `roc-lang/nightlies:<target>` only | D-LEAF (Q651 A). Fixed: R-SG3 now gives the group by the code of the id; each twin is in `roc-lang/nightlies` (Q267-T5). |
