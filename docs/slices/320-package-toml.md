# Slice 320: the registry Worker reads `package.toml` from the release archive

Status: code done (2026-12-20), one dispute open (section 10). Not deployed. Design Q728. Design Q721, Registry 7.4 (R-MD1 to R-MD3, R-MD5, R-MD7), R-PU38 (rows 1, 5, 7), R-AP2. Slice 312 did the GitHub source (`docs/slices/312-github-about.md`). The website part is a later slice (320b).

Problem: a repository with 2 or more packages has one GitHub text. All 4 packages of `Karakatiza666/roc-reify-squealbee` show one description. Each package has its own `package.toml` in its release archive (R-MD2, R-MD3). The first real files are in `roc-reify-sql-builder` (`src/package.toml`, `adapters/*/package.toml`). They are the test data.

## 1. Scope

| In scope | Out of scope |
| --- | --- |
| The keys `description`, `tags`, `license`, `docs` | Icons (R-MD6) and the key `icon` (ignored) |
| The archive read keeps `package.toml` (R-MD7, R-PU38) | README, examples |
| The pure read of the fields (`worker/lib/PackageMeta.roc`) | `tln publish` warnings (R-MD5, last sentence) |
| The table `artifact_about` (migration 0009), the write in the ingest batch | The website change (320b): the merge of R-MD1 and the search (R-MD8) |
| The read route: the member `about` of `GET /v1/artifacts/{hash}` | A live read, a backfill of old releases, a deploy |

## 2. Rules

Each rule has its design source. The ids P1 to P16 are local to this slice.

| Id | Rule | Design |
| --- | --- | --- |
| P1 | The fields are stored for each artifact (the hash), in the table `artifact_about` (section 4). No row when no field has a valid value | R-MD3 |
| P2 | The file is the member with the exact path `package.toml` at the archive root. A member in a sub folder, and a name in another letter case (`Package.toml`), are not the file. The kind of the archive (app, package, platform) does not matter | R-MD2 |
| P3 | The archive read keeps the bytes of the file when the member has at most 16384 bytes (16 KiB). A larger member is skipped, not refused. The file can come before or after `main.roc`, and the result does not depend on the order or on the size of the chunks. The state keeps at most 16 KiB for it | R-MD5, R-MD7, R-PU38 rows 1, 7 |
| P4 | A file that is not UTF-8, not valid TOML 1.0.0, empty, or over 16384 bytes counts as absent: all 4 fields are absent | R-MD5 |
| P5 | `description`: a text of 1 to 200 code points (not bytes). A longer text, an empty text, or another type: the field is absent. The cut with `…` is for GitHub only | R-MD1 table, R-MD5 |
| P6 | `tags`: a list. Each item is a text with the form of a GitHub topic (`a` to `z`, `0` to `9`, `-`, not first or last), at most 30 bytes, not one of `roc`, `roc-lang`, `package`, `library`, `platform`. A bad item is dropped, the others stay in file order. No duplicate (the first stays). At most 8 tags. `tags` that is not a list: the field is absent (`[]`) | R-MD1 table, R-MD5 |
| P7 | `license`: a text of 1 to 100 bytes, shown as text. Another type or a longer text: absent | R-MD1 table, R-MD5 |
| P8 | `docs`: a text that starts with `https://`, at most 500 bytes. `http://`, another scheme, another type or a longer text: absent | R-MD1 table, R-MD5 |
| P9 | A value of the wrong type makes that one field absent. The other fields stay | R-MD5 |
| P10 | An unknown key is ignored. Only the root table counts: a key in a table (`[package]`, `[[x]]`) is not a key of the root. The key `icon` is ignored (R-MD6 is later) | R-MD5, R-MD2 |
| P11 | A fault of the file or of a value never refuses a release. The answer, the log leaf, the hash and the labels do not change | R-MD5 |
| P12 | `GET /v1/artifacts/{hash}` (R-AP2) has the member `about` when the row exists: `{description, docs, license, tags}`. `description`, `docs` and `license` are `null` when absent, `tags` is `[]` for none. With no row the member is left out, and the body is the body of before, byte for byte (the ETag does not change) | R-AP2, R-MD1 |
| P13 | A client that does not know `about` ignores it (`tln` 0.0.5 and 0.0.6 read `Index.Detail` with `Index.decode_detail`: an unknown member is skipped) | R-AP44 |
| P14 | The write is in the batch of the ingest (`IngestRoutes.writes_of`), so the ingest, the publish and the webhook path all have it. It is `INSERT ... SELECT ... WHERE NOT EXISTS` (no `OR IGNORE`, no `UPDATE`): the row of a hash never changes. One more statement in the existing D1 call, only when at least one field is present | R-MD3, Q86 |
| P15 | The GitHub fields do not change: `repo_about`, the reconcile and `GET /v1/repos` (R-AP84) stay as slice 312. The ingest writes no `repo_about` row. The merge "first valid source for each field" (R-MD1) is made by the reader (section 5, Q-320-2) | R-MD1, R-MD7 |
| P16 | A hostile file cannot cost more than a file of 16 KiB: `roc-toml` refuses more than 128 levels of arrays and inline tables, the size limit of P3 bounds the rest, and a file with more than 512 bytes `.` (`PackageMeta.max_dots`, in a key, a text or a comment) counts as absent, because a key of 3000 parts is a trap of workerd (section 10, D1) | R-MD5 |

## 3. Data flow

```mermaid
flowchart LR
  A["Archive read (R-PU38)<br/>ingest, publish, webhook"] -->|"member package.toml, at most 16 KiB<br/>before or after main.roc"| S["ArchiveRead state<br/>meta bytes"]
  S -->|"finish: hash is right"| M["PackageMeta.of_bytes (pure)<br/>roc-toml, P4 to P10"]
  M -->|"at least 1 field"| W["write batch of the ingest:<br/>INSERT artifact_about WHERE NOT EXISTS"]
  W --> R["GET /v1/artifacts/{hash}<br/>member about"]
  R --> C["website cron (320b):<br/>per field, file first, then GitHub (R-MD1)"]
  G["reconcile: repo_about (slice 312)"] --> C
```

| Step | Where | Notes |
| --- | --- | --- |
| Keep the bytes | `ArchiveRead.choose` gives `Collect(16384)` for the path `package.toml` and `Skip` over 16384 bytes. `on_event` keeps the bytes in the state. `ArchiveRead.meta_of(state)` gives the fields | No second download. The kind read (`read_kind!`, slice 313a) stops after `main.roc` and ignores the file |
| Parse | `PackageMeta.of_bytes` | Pure. Never fails |
| Write | `writes_of` adds one statement | After the hash check: a wrong hash writes nothing (R-PU38 row 4) |
| Read | `ReadRoutes` (R-AP2): one more `SELECT` in the one D1 batch | The same number of D1 calls |

## 4. Storage

| Option | What | Migration | Verdict |
| --- | --- | --- | --- |
| S1 | A table `artifact_about(artifact INTEGER PRIMARY KEY, description TEXT, tags TEXT NOT NULL, license TEXT, docs TEXT) STRICT`. No `time`: the row never changes | 0009 (adds a table) | **Proposed.** The key is the artifact, as R-MD3 says (the hash covers the file). 5 columns, so a record that is decoded from a row stays far under the limit of 10 fields. No change to `artifacts`, to its decoders or to a row type that the optimized build must compile (`research/worker-build-time/README.md`) |
| S2 | 4 columns on `artifacts` (`ALTER TABLE ... ADD COLUMN`) | 0009 | Not proposed. Each read of an artifact row (the closure query, the compat routes) would decode 4 more fields. `artifacts` has 6 columns, and the record is near the limit that doubles the build time for each field |
| S3 | By release (`releases`) or by repository (`repo_about`) | | Not proposed. The same hash can be in 2 releases, and a repository has several packages (the problem of this slice) |

The key can also be the group of a package, but the file is a property of the bytes, and a package page shows the newest release (R-MD4). A row for each hash is the natural form.

## 5. API form and the route (Q-320-1)

| Option | Change | Reads for the website | Verdict |
| --- | --- | --- | --- |
| A | The member `about` in `GET /v1/artifacts/{hash}` (R-AP2), next to `artifact`, `releases`, `apps`, `repos` | None more. The cron already reads this route for each hash (`Registry.artifacts!`, slice 314c3 P2). It chooses the newest release that is not yanked and not withdrawn and not a prerelease (R-MD4), and reads the metadata of that hash | **Proposed.** The route is by hash, so the answer never changes (R-MD3) and has a stable ETag. No new rule of R-MD4 in the Worker. `Artifact.Row` and the closure answer do not change, so `tln` and the closure see nothing |
| B | A member `packages` in each item of `GET /v1/repos` (R-AP84): the fields of the newest release of each group | One read for all | Not proposed. The Worker would compute R-MD4 (yank, withdraw, prerelease, a group in each spelling) in one join, and a yank or a release would change the ETag of a page of 1000 repositories. The cost of one read is small: the cron reads the artifact routes already |
| C | `about` in each row of `GET /v1/releases?after=` | None more | Not proposed. The page gets larger for each release, and the file of an old release is not needed |

The member (a proposal of the test agent, TW24):

```json
"about": {"description": "Runs squealbee queries ...", "docs": "https://karakatiza666.github.io/roc-reify-squealbee/", "license": "UPL-1.0", "tags": ["squealbee", "basic-cli"]}
```

Members are in alphabetical order as the other bodies. The member is left out when there is no row.

## 6. The parser `roc-toml`

| Check | Result |
| --- | --- |
| Release | 0.2.0, by release URL `https://github.com/Karakatiza666/roc-toml/releases/download/0.2.0/2jDX3pSSC7cpPb3iuoemnX1BkYJfsxQTHB2p2vBsUzz7.tar.zst` (as `cli/lib/main.roc`). Never a path entry (CLAUDE.md). Size of the asset: 21,998 bytes. It needs `roc-parser` 2.0.0 (its own header) |
| Header entries to add (code step) | `worker/lib/main.roc`, `worker/main.roc`, `worker/archive-test.roc`, `worker/tests/unit/w0.roc`, and the Worker `talon.toml` if the sync needs it. The test agent did not add them: the stubs do not import it |
| Use in the Worker | A throwaway copy of `PackageMeta.of_bytes` with `import toml.Toml` passes all 1459 tests of W0 (3.5 s, native) and `roc check worker/main.roc` (0.8 s). A `--opt=dev` wasm32 build of the app works, but it does not use the code yet, so the size is not measured |
| Input limit | 16 KiB (P3). A parse is a pass over at most 16384 bytes. `roc-toml` keeps the text and the tree |
| Nesting | More than 128 levels of arrays and inline tables is an error (README of `roc-toml`). A file of 9000 `[` ends with a fault, not a crash |
| Other hostile shapes tested in W0 | 1000 keys, 1500 tables, a dotted key with 3000 parts, a text of 15000 bytes, a key set 2 times (a fault of the whole file), a byte order mark, CRLF |
| NOT checked | The stack depth of `roc-toml` at 128 levels in wasm32 on workerd (the tests are native). The CPU time and the memory in workerd. The time of the `--opt=speed` build with `roc-toml` in the call path. Do these in the code step on CI, and in the first W2 run |

### 6.1 What of `About.roc` can be used again

| Part of `About.roc` | Use again | Reason |
| --- | --- | --- |
| `tag_bytes` (30), `tag_limit` (8), `dropped`, `good_tag` | Yes (`good_tag` is the form without the lower-case step) | R-MD1 says "a GitHub topic has the same form", and the 5 dropped words are the same |
| `description_limit` (200) | Yes for the number | The limit counts code points in both |
| `tags_from` | No as it is | It lower-cases and keeps the first 8. P6 depends on Q-320-4 |
| `clean_description`, `cut_points` | No | They turn control characters into spaces and cut with `…`. R-MD1 says the cut is for GitHub only. P5 depends on Q-320-3 |
| The JSON parts (`of_repo`, `Topic`) | No | The input is TOML, not JSON |

## 7. Cost

| Item | Cost |
| --- | --- |
| D1 calls | None more. The ingest has 1 more statement (only when a field is present), the read of R-AP2 has 1 more `SELECT ... WHERE artifact = ?` (one primary key row) in its one batch |
| Rows | One row for each artifact that has a file. About 200 to 700 bytes. The 4 first files are 4 rows |
| Archive read | No extra request. The state keeps at most 16 KiB. The parse is at most 16 KiB of TOML |
| Row record | 4 or 5 fields. No new large record (the limit of 10 fields) |
| Build | `roc-toml` and `roc-parser` come in the wasm. Size and the optimized build time: not measured (section 6) |

## 8. Questions (answered)

Answered by the user, 2026-12-20: each proposal of this table is accepted, and so are the tests (Design Q728).

The test agent left out the part of a test that each question names. An input of a question has no test.

| # | Question | Proposal | Left out |
| --- | --- | --- | --- |
| Q-320-1 | Which route gives the fields to the website: A, B or C (section 5)? | A: the member `about` of R-AP2 | The W2 cases and the test of `Reads.artifact_body_about` assume A. For B or C they change |
| Q-320-2 | R-MD1 says each field has its own source. Who merges file and GitHub, and is an empty `tags` list a value? | The reader (the site, 320b) merges, field by field. The Worker gives the file fields only. An empty `tags` (`[]`) is no value, so the GitHub topics are used | No test of the merge |
| Q-320-3 | `description` with a control character (a line end), or with spaces at the ends: a bad value (field absent), or cleaned as G3 of slice 312 (control characters become spaces, the ends are trimmed)? R-MD1 says "one line of plain text: no markup, no control character (as R-YK6)" | Clean as G3, then check the length (the same function for both sources) | No test of a control character, of a line end or of spaces at the ends |
| Q-320-4 | `tags`: (a) a tag with an upper-case letter (`"SQL"`): lower-cased as for GitHub, or a bad tag? (b) more than 8 valid tags: the first 8, or the whole field absent? (c) do duplicates count before the limit of 8? | (a) lower-case it. (b) the first 8, in file order. (c) No: a duplicate is dropped first | No test of an upper-case letter or of more than 8 tags |
| Q-320-5 | `license` and `docs`: a control character or a space at the ends, `https://` with no host (`"https://"`), a scheme in upper case (`HTTPS://`)? | A control character or `\n`: absent. No trim. `docs` needs 1 byte or more after `https://`. The scheme is exact lower case | No test of these inputs |
| Q-320-6 | An artifact that has no row (a release of before this slice): when does it get the row? | Only with a new LABEL of the hash (another tag, which reads the archive again). The write is `WHERE NOT EXISTS`, and the file is a function of the hash (R-MD3). The SAME URL again is answered from D1 (the release row exists, 200, one D1 call, no archive read), so it writes no row. It is no backfill: nothing runs without an ingest | W2: `a320d-ingest-old-hash-gets-row` (a new label writes the row), `a320d-ingest-same-url-again-no-row` (the same URL writes none) |
| Q-320-7 | An archive with both `package.toml` and `PACKAGE.TOML` is refused today by the duplicate rule (R-PU38 row 17: the case is folded, because `roc unbundle` writes one over the other on macOS and Windows). R-MD5 says a fault in the metadata never refuses a release | Keep it: the refusal is about the archive, not the metadata. A name in another letter case alone is not refused (tested) | No test of the pair |
| Q-320-8 | The shape of `about` in R-AP2: `null` for an absent text (as proposed), or leave the member out of the object? | `null`, and `tags` `[]`. One form for the reader | The W0 test pins `null` (a proposal, TW24) |

## 9. Tests

| Layer | Case | Checks |
| --- | --- | --- |
| W0 | `worker/tests/unit/PackageMetaTest.roc`: the 4 real files (all fields, own text for each package), the order of keys, comments, CRLF, BOM | P5 to P8, P1 |
| W0 | The same file: not UTF-8, not TOML, a key set 2 times, empty, 16384 and 16385 bytes | P3, P4, P11 |
| W0 | The same file: unknown key, `icon`, a table, an array of tables | P10 |
| W0 | The same file: `description` (empty, wrong types, 200 and 201 code points, emoji, 3 text forms) | P5, P9 |
| W0 | The same file: `tags` (bad items, 30 and 31 bytes, 5 dropped words, duplicates, wrong item types, not a list, a multi-line list) | P6, P9 |
| W0 | The same file: `license` (100 and 101 bytes, wrong types), `docs` (`http`, `ftp`, `javascript:`, 500 and 501 bytes) | P7, P8, P9 |
| W0 | The same file: hostile (9000 `[`, 129 and 100 levels, 200 inline tables, 1000 keys, 1500 tables, a long dotted key, a long text) | P16 |
| W0 | The same file: `ArchiveRead.choose` for `package.toml` in each state of `main`, 16384 and 16385 bytes, a sub folder, other letter case, a dir | P2, P3 |
| W0 | The same file: `ArchiveRead.meta_of` with a real tar: before, between and after `main.roc`, chunks of 7, 513, 4096 and 1000000 bytes; a sub folder; other letter case; a fault that does not refuse (`finish` is `Ok`) | P2, P3, P11 |
| W0 | The same file: `Reads.artifact_body_about` (no row: the body of before; a row: the member; `null`; a quote and an emoji), `Index.decode_detail` of the new body | P12, P13 |
| W1 | `sql/tests/cases/schema/s11-artifact-about` | P1, P14 |
| W1 | `s1-tables` (changed: one more table, 5 columns, STRICT) | P1 |
| W2 | `ingest/a320-ingest-meta-order`: the file first, between, last; 201; the read has `about`; the table has the rows; no `repo_about` row | P3, P12, P14, P15 |
| W2 | `ingest/a320-ingest-two-packages`: 3 prefixes of one release, 2 own files (the real texts), 1 with none | P1, P12 |
| W2 | `ingest/a320-ingest-file-faults`: not UTF-8, not TOML, over 16 KiB, 9000 `[`, a sub folder, other letter case, only unknown keys: 201, no row | P2, P4, P10, P11, P16 |
| W2 | `a320d-ingest-old-hash-gets-row`, `a320d-ingest-same-url-again-no-row` (Q-320-6), `a320d-ingest-both-letter-cases` (Q-320-7) | P1, P14 |
| W2 | `a320d-ingest-second-label-keeps-row` (a second label of a hash that has its row: 201, one row, `WHERE NOT EXISTS`), `a320d-ingest-dotted-key-3000` (3000 parts and 513 dots in a comment: 201, no row) | P14, P16 |
| W2 | `publish/a320d-publish-writes-row`, `webhook/a320d-job-writes-row`, `webhook/a320d-poll-job-writes-row`: the other 3 ways in write the row | P14 |
| W0 | `PackageMetaDecidedTest.roc`: the decisions Q-320-3 to Q-320-5, and `max_dots`: 512 pass, 513 absent, in a key, a text, a comment, and the sum | P5 to P8, P16 |
| W2 | `ingest/a320-ingest-field-faults`: one bad field each (201 code points, bad tags, wrong types, 101 bytes and `http://`, unknown keys, a file of 16384 bytes) | P5 to P11 |

The W2 cases are made by `worker/tests/tools/mk-package-meta.mjs` (it writes only the `a320-*` dirs). The cases of the decisions and of D1 (Q728) are made by `mk-package-meta-decided.mjs` (the dirs `a320d-*` of `ingest`, `publish` and `webhook`). Not tested here: `GET /v1/repos` (unchanged), the migration on a database with data (it only adds a table).

### 9.1 Old tests that change

| Test | Change | Reason |
| --- | --- | --- |
| `sql/tests/cases/schema/s1-tables/expect.tsv` and `rules` | The table `artifact_about` and its 5 columns | P1: the shape of the whole schema |
| W0 `PackageMetaTest.roc` line 241 (D1) | A dotted key of 3000 parts: all fields absent (was: the description) | P16: the code stops a trap of workerd with `max_dots` |
| `PackageMetaTest.roc` (D2) | Only the format (`roc fmt`) | `w0` checks it |

No other old expectation changes: a read of an artifact with no row has the same bytes (P12).

## 10. Disputes (from the code agent)

| # | Test | Reason | Fix |
| --- | --- | --- | --- |
| D1 | W0 `PackageMetaTest.roc` line 241: a dotted key of 3000 parts, then `description = "a"`, gives the description | It holds in the native test only. In workerd `roc-toml` uses one level of recursion for each part of a dotted key or header, with no limit. A key of 3000 parts is a trap (`memory access out of bounds`), so the ingest is 500 and the release is refused: against P11. 1000 parts pass. So the code counts a file with more than 512 bytes `.` (`PackageMeta.max_dots`) as absent | Expect `none` for 3000 parts, add the pair 512 (read) and 513 (absent), and a W2 case with 3000 parts (201, no row) |
| D2 | `PackageMetaTest.roc` is not in the format of the worker compiler | `w0` has `roc fmt --check` | `roc fmt` with `ROC_WORKER` |

The limit of 512 is a proposal. Another way is a limit for key parts in `roc-toml`: then only a deep key counts, not each `.` of a text or a comment.

## 11. Verify results

| Step | Result |
| --- | --- |
| Code | W0: 1521 of 1522 tests pass (D1), and the format check fails (D2) |
| Hostile files in workerd (33 throwaway W2 cases, each at most 16 KiB) | With the limit of 512: no trap, each ingest is 201. The slowest is 0.3 s in all (`[a.a...]` with 512 parts, then 15 KiB of entries); a normal one is about 0.02 s |
| `app.wasm` | 6,735,947 bytes before, 7,049,848 bytes after (+314 KB) |
| Throwaway code (removed) | W0: all 1459 tests pass. W1: `s1-tables`, `s11-artifact-about` pass on node:sqlite and D1 with a throwaway migration. W2 not proved (section 12) |

## 12. Not verified

The CPU time of an ingest on Cloudflare itself. The times of section 11 are wall times in a local workerd.
