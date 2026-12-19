# Slice 314a: path entries in the header of `main.roc`

Phase: P2 (registry only). Status: code (green), waiting for the human review. One old clause in `AppBesideTest.roc` is red (section 10). Not deployed. Parent: `docs/slices/314-apps-as-tools.md` section 4, Design Q723 (3). Style of the rules and the cases: `docs/slices/313-app-beside-platform.md`.

## 1. Scope

The registry accepts a path entry in the header of `main.roc` (an app, a package or a platform) when the conditions of section 2 hold. Else it gives 422 `not-a-candidate`, and the `detail` names the file, the alias and the failed condition. No D1 migration, no new log entry, no change in `tln`.

| Item | Value |
| --- | --- |
| Design rules that change | R-PU38 rows 1, 5, 7, 14, 18. R-RE19 (a path entry has no `deps` row). R-H7 (the note that a package can name a file of its own bundle). The code agent writes these texts with the code (`314-apps-as-tools.md` section 9). |
| Rules of the callers | Ingest (R-PU3), publish (R-PU2), webhook job (R-PU13), reconcile poll job (R-PU21). All call `Archive.read!`, so one check serves all (P13). |
| Out of scope | `tln` (it still skips a path entry, `Closure.roc:199`), `read_kind!` (the kind read of slice 313a checks no path), 314b, 314c |

## 2. Rules

A header entry is a **path entry** when its value has no `://` and is not empty. A value with `://` (`https://`, `http://`, `ftp://x/y`, `file:///x`) and the empty value are not a path: in `main.roc` they are refused as a bad dep, with the text of R-PU38 row 14, as today. In a nested header a value with `://` is a URL for P6, and the empty value is a bad dep of that file (Q314a-4). The merged answers of section 8 are in the rules below.

| Id | Rule | Condition (314 section 4) |
| --- | --- | --- |
| P1 | A path entry has no `deps` row, no `platform_hash` and no `roc_pin`. The other entries keep their rows and their order. This holds for each kind of `main.roc`. The row is the same as the row of a header with no path entry | Row 14, R-RE19 |
| P2 | The path is relative. After `.` and `..` are resolved from the directory of the header file, it stays in the bundle. A path that starts with `/` is refused (`Absolute`). A path with a `\` is refused (`Backslash`). A path that starts with a drive letter (`C:/x`, `C:x`) is refused (`DriveLetter`) (Q314a-2). A `..` that goes above the root is refused (`Leaves`), also in the middle (`a/../../x`) and also from a nested header (from `a/b/main.roc`, `../../../x` leaves and `../../x` stays) | 1 |
| P3 | The resolved path names a file member of the archive. A missing path and a directory are refused. The name is exact: `Util/main.roc` does not name the member `util/main.roc` (Q314a-3) | 2 |
| P4 | The name of the file ends with `.roc` (`util/Util.roc` passes, `util/main.txt` is refused). The header of that file is `package`. An `app`, a `platform` (also the `main.roc` of an app or a platform that a nested entry names: a cycle to an app), a file with no header, a file that is not UTF-8 and a header that does not parse are refused (Q314a-6, Q314a-9) | 3 |
| P5 | The entry has no `platform` word (`pf: platform "util/main.roc"`). In `main.roc` and in a nested header | 3 |
| P6 | Each URL of a nested header is also in the header of `main.roc`, as the same text (compared byte by byte). The platform URL of `main.roc` counts. The alias does not matter, and the platform word does not matter: only the text of the URL (Q314a-5). A nested `roc` entry is not checked, but when its value has `://` it is a URL for this rule (Q314a-8). The `deps` are the deps of `main.roc` only | 4 |
| P7 | Each path entry of a nested header follows P2 to P6, from the directory of that header. Each file is read once: a cycle, a file that two entries name, and a file that two nested headers name are accepted. A fault in a file of a cycle is still found. The walk is breadth first: files in the order in which they are named, entries in header order, the first fault wins. For one path entry the order is P5, P2, P3, P9, P4, P8. A URL entry (bad dep) is checked at its place in the header (Q314a-7) | 5 |
| P8 | At most 32 nested headers. `main.roc` is not one of them. A file counts once | 6 |
| P9 | Each nested header is at most 1 MiB (1,048,576 bytes). 1,048,577 bytes are refused | 6 |
| P10 | The order of the members does not change the answer: the nested header before `main.roc`, between the other members, or after them. Also for each chunk size | Section 4, last paragraph |
| P11 | Not changed: a release with no path entry. `http://` and a URL with no hash (bad dep). The `deps` rows. The order of the refusals of R-PU38 row 9 (the hash first, then the first refusal in stream order). A file that no path entry names is never read as a header (a 2 MiB module, a `main.roc` below a dir that is not UTF-8) | R-PU38 rows 5, 9, 14 |
| P12 | The three shapes are accepted: the joy app (`joy_runtime: "runtime/main.roc"`, file `package [JoyRuntime] {}`), kai `machine` (`services` is `package [Caddy] {}`), kai `std` (nested headers have the platform URL only, one has `../../model/main.roc`). A platform with a path entry is accepted | Section 4 table |
| P13 | Each caller gives the same answer: ingest, publish, webhook job, poll job (the job that the reconcile sends) | R-PU38 |
| P14 | The `detail` texts of section 4 | R-AP21 |
| P15 | One pass, no second download, no archive in memory. When `main.roc` is complete and has no path entry, no other file is collected. Else a file member that ends with `.roc` and has at most 1 MiB is collected: its header is parsed and only the entries (alias, value, `platform` word) or the fault are kept, never the bytes. The entries of all collected files have at most 8 MiB (8388608 bytes): over it the reader keeps no more, and the release is refused when `main.roc` has a path entry. With no path entry it has no effect (Q314a-1) | R-PU38 row 1, 314 section 4 |

## 3. Tests

Pure decision (W0, `roc test`, worker compiler): `ArchiveRead.resolve_path : Str, Str -> Try(Str, ArchiveRead.PathFault)` with `PathFault : [Absolute, Leaves]` is a stub (`crash "todo"`). The nested walk (P3 to P9) has no stub: W0 tests the whole read (`ArchiveRead.count`, `push`, `finish` on tar bytes, as `ArchiveReadTest`) and compares the row or the `detail`. So the code agent chooses the inner shape (new `Refusal` variants, the way to keep the nested headers).

| Case | Rule | Layer | Where |
| --- | --- | --- | --- |
| `resolve_path`: relative, `./`, `sub/../x`, `a/b/../../c`, from a nested dir | P2 | W0 | `PathEntryTest.roc` |
| `resolve_path`: `..`, `a/../../x`, `./../x`, from `a/`, from `a/b/` | P2 | W0 | same |
| `resolve_path`: `/etc/x` | P2 | W0 | same |
| `header_fields`: path entry gives no dep, no pin change, no platform hash (package, app) | P1 | W0 | same |
| `header_fields`: `http://` entry is still `BadDep` | P1, P11 | W0 (green now) | same |
| Package with `util/main.roc` (nested after main), deps of main only | P1, P3, P4 | W0 | same |
| `sub/../util/main.roc`, `./util/main.roc`, with and without a dir member | P2, P3 | W0 | same |
| Nested before, between, after `main.roc`, chunks 7, 512, 4096 | P10 | W0 | same |
| Refusal text equal when the nested file is before or after `main.roc` | P10 | W0 | same |
| `pf: platform "util/main.roc"` in a package and in an app; in a nested header | P5 | W0 | same |
| Absolute, `../`, `a/../../`; from a nested header (`../../../x`) | P2, P7 | W0 | same |
| Missing file, directory, missing file in a nested header | P3, P7 | W0 | same |
| Nested `app`, `platform`, `module`, not UTF-8, header that does not parse | P4 | W0 | same |
| `main.roc` is an app and names an app file | P4 | W0 | same |
| Nested URL in main (same text), platform URL of main | P6 | W0 | same |
| Nested URL not in main, other version text, nested two levels down | P6 | W0 | same |
| Chain a, b, c; cycle through main.roc; two files that name each other | P7 | W0 | same |
| Same file named twice (`util/main.roc`, `./util/../util/main.roc`), diamond | P7 | W0 | same |
| Fault in a file of a cycle is found | P7 | W0 | same |
| 32 nested headers pass, 33 refused; 33 entries to 32 files pass; 20 + 13 over two headers refused | P8 | W0 | same |
| 1,048,576 bytes pass, 1,048,577 refused, also before `main.roc` | P9, P10 | W0 | same |
| Unreferenced 2 MiB module and unreferenced non-UTF-8 `other/main.roc` | P11 | W0 | same |
| No path entry (as before); `http://`; URL with no hash | P11 | W0 (green now) | same |
| Wrong hash first; bad member path before the path fault | P11 | W0 (green now) | same |
| joy app (both archive orders), kai `machine`, kai `std` (both orders), platform | P12 | W0 | same |
| Accepted: 4 package shapes, joy app in both orders, machine, std in both orders, platform | P1 to P4, P10, P12 | W2 archive | `archive/p314-accepted` (10 requests) |
| Refused: 17 requests (each condition, nested before and after `main.roc`, 33 headers, 1 MiB + 1 before and after) | P2 to P9, P14 | W2 archive | `archive/p314-refused` |
| Accepted: 32 headers, 1 MiB, cycle, file twice, unnamed files, a package with no path entry (green part) | P7 to P9, P11 | W2 archive | `archive/p314-accepted-limits` (6 requests) |
| Ingest of a package with a path entry: 201 and log row | P13 | W2 ingest | `ingest/p314-ingest-path-entry-package` |
| Ingest: path leaves the bundle: 422 | P2, P13 | W2 ingest | `ingest/p314-ingest-path-entry-leaves` |
| Ingest: nested header before `main.roc` with a hidden URL: 422 | P6, P10, P13 | W2 ingest | `ingest/p314-ingest-path-entry-hidden-url` |
| Ingest of the joy-shape app with the prefix `joy-`: 201, label with the prefix | P12, P13 | W2 ingest | `ingest/p314-ingest-joy-app-with-prefix` |
| Publish with a token: 201; missing file: 422 | P3, P13 | W2 publish | `publish/p314-publish-path-entry-package`, `publish/p314-publish-path-entry-missing-file` |
| Webhook job: indexed | P13 | W2 webhook | `webhook/p314-job-path-entry-package` |
| Poll job (reconcile): indexed | P13 | W2 webhook | `webhook/p314-poll-job-path-entry-package` |
| Webhook job: nested app file: acked, `index job refused`, no write | P4, P13 | W2 webhook (green now) | `webhook/p314-job-path-entry-refused` |

| `resolve_path`: `..\x`, `util\main.roc`, `C:/x`, `C:x`, `z:/main.roc` | P2 | W0 | same |
| Read: backslash and drive letter in `main.roc` and in a nested header | P2 | W0, W2 archive | same, `archive/p314-answers-refused` |
| Exact case: `Util/main.roc` missing, same case found; in a nested header | P3 | W0, W2 archive | same |
| `ftp://x/y`, `file:///x`, `""` in `main.roc`: bad dep (green now); in a nested header: hidden URL, bad dep | P1, P6 | W0, W2 archive | same |
| The URL of main.roc under another alias, as a platform entry, as a plain entry | P6 | W0, W2 archive | same, `archive/p314-answers-accepted` |
| Nested `roc` pin ignored; nested `roc` URL not in main refused, in main accepted | P6 | W0, W2 archive | same |
| Nested entry names an app `main.roc` | P4 | W0, W2 archive | same |
| `util/Util.roc` accepted, `util/main.txt` refused | P4 | W0, W2 archive | same |
| Order: first bad entry in header order; breadth first (`b` before the fault in `a`); files in the order named, any archive order | P7 | W0, W2 archive | same |
| Order inside one entry: P5 before P2, P5 before P3, P9 before P4, P4 before P8 | P7 | W0 | same |
| Order: path entry before a bad URL entry, and after it; in a nested header (missing file, hidden URL) | P7 | W0, W2 archive | same |
| `collect_choice`: no collect with `NoPath`; collect with `Unknown`, `HasPath`; no collect for a name that is not `.roc` and for 1048577 bytes; the `kept` limit (99 and 101 of 100) | P15 | W0 | same |
| `max_kept_bytes` is 8388608 (green now); `kept_verdict` over, at, below, and no path entry in main.roc; text of `KeptOver` | P15, P14 | W0 | same |

The reconcile cron itself reads no package archive (it sends poll jobs, and `Archive.read_kind!` reads a kind only). So the poll job is the reconcile caller. W3: none. L2, L3: none (no `tln` change).

Generator of the W2 cases: `worker/tests/tools/mk-path-entries.mjs` (writes only the `p314-*` dirs; the expected values are computed in it, not read from the Worker). Nobody runs `mk-*.sh` or other `mk-*.mjs`.

### 3.1 Counts

| Layer | New | Red now | Green now |
| --- | --- | --- | --- |
| W0 `PathEntryTest.roc` | 65 `expect` (42 first step, 23 after the answers) | 58 | 7 |
| W0 old (`roc test`, all modules) | 1170 | 0 | 1170 (2 old lists have 1 item less each, section 5) |
| W2 cases | 14 dirs, 69 requests (10 + 17 + 6 + 21 + 6 archive, 4 ingest, 2 publish, 3 webhook) | 13 dirs | 1 dir (`p314-job-path-entry-refused`), and 5 requests inside red dirs: the plain package of `p314-accepted-limits` and the 4 bad-dep requests of `p314-answers-refused` (`ftp://`, `file://`, empty, URL entry before a path entry) |
| W2 old | 408 passed | 0 | 408 |

## 4. Proposed `detail` texts (TW24, the human accepts or changes them)

`<holder>` is the file that has the entry: `main.roc`, or a nested file such as `a/b/main.roc`. `<path>` is the resolved member path.

| Failed | Text |
| --- | --- |
| P2 absolute | `<holder> has a path entry <alias> (<value>): the path is not relative` |
| P2 leaves | `<holder> has a path entry <alias> (<value>): the path leaves the bundle` |
| P3 missing | `<holder> has a path entry <alias> (<value>): the bundle has no file <path>` |
| P3 directory | `<holder> has a path entry <alias> (<value>): <path> is a directory, not a file` |
| P4 app, platform | `<holder> has a path entry <alias> (<value>): the file <path> has an app header, not a package header` (and `a platform header`) |
| P4 no header | `<holder> has a path entry <alias> (<value>): the file <path> has no valid header: <why>`. `<why>` is the text of `BadHeader`: `it is not UTF-8`, `it starts with no app, package or platform header`, `the header stops to be valid at byte <n>` |
| P5 platform word | `<holder> has a path entry <alias> (<value>): the entry has the word platform: a path entry names a package, not a platform` |
| P6 hidden URL | `<file> has a header entry <alias> with the URL <url> that main.roc does not have: a path entry must hide no URL` (`<file>` and `<alias>` are those of the URL entry in the nested file) |
| P8 count | `<holder> has a path entry <alias> (<value>): more than 32 nested headers` (the entry that names the 33rd file) |
| P2 backslash | `<holder> has a path entry <alias> (<value>): the path has a backslash` |
| P2 drive letter | `<holder> has a path entry <alias> (<value>): the path starts with a drive letter` |
| P4 not `.roc` | `<holder> has a path entry <alias> (<value>): the file <path> is not a .roc file` |
| Bad dep in a nested file (empty value) | `<file> has a header entry <alias> that is not a package URL with a hash: <value>` (proposal: the text of row 14 with the nested file as holder) |
| P15 kept limit | `the package headers of the bundle have more than 8388608 bytes of entries` |
| P9 size | `<holder> has a path entry <alias> (<value>): the file <path> has <n> bytes, more than the header limit of 1048576 bytes` |

`<value>` is the text of the entry as written (`./util/main.roc`). All are 422 `not-a-candidate` (R-AP21).

## 5. Old tests that the rule changes

| Test | Old | New | Why |
| --- | --- | --- | --- |
| `ArchiveReadTest.roc` `bad_deps` (`header_fields` of a package) | The list had `"../util/main.roc"`: `Err(BadDep({ alias: "util", url: "../util/main.roc" }))` | The item is removed. A path entry has its own rules (P1 to P9) in `PathEntryTest.roc` | Row 14 is replaced for a path entry. `header_fields` of such a header now gives no dep |
| `ArchiveReadTest.roc` `bad_platforms` (`header_fields` of an app) | The list had `"../pf/main.roc"`: `Err(BadDep({ alias: "pf", ... }))` | The item is removed. The case is P5 (`pf: platform "util/main.roc"`) with a new `detail`, in `PathEntryTest.roc` and `archive/p314-refused` | The refusal stays (R-PU38 row 18), but its text names the failed condition. The `header_fields` result is the choice of the code agent |

| `AppBesideTest.roc` line 398, second clause (slice 313a, J14) | `ArchiveRead.header_fields(joy_app.to_utf8()).is_err()` (R-PU38 row 14: the path entry `joy_runtime` is a bad dep) | `ArchiveRead.header_fields(joy_app.to_utf8()) == Ok({ kind: App, exposed: [], platform_hash: Ok(h_plat), roc_pin: Err(None), deps: [] })`. The first clause (`kind_of_header == Ok(App)`) is unchanged | P1: the same header shape is `Ok` with no dep row for the path entry (`PathEntryTest.roc`, approved). Changed in the code step (code agent finding 1, section 10) |

Not changed, and still green: `ArchiveReadTest.roc` `problem` text of `BadDep({ alias: "util", url: "../util/main.roc" })` (a `BadDep` value keeps its text for any URL), and the 313a cases that have a path entry in an app that is read for its kind only (`a313-ingest-platform-beside-app-path-entry`, `a313-job-platform-beside-app-path-entry`; `read_kind!` checks no path).

## 6. Questions (first round; all nine are answered in section 8 and have tests now)

The open points after the answers are in section 9.

| # | Question | Effect |
| --- | --- | --- |
| Q314a-1 | **How does the Worker find the nested headers?** Design 314 section 4 says: two passes "over the bytes that the job has in memory". R-PU38 row 1 says: the Worker keeps only `main.roc`, the paths and the size, and never the unpacked tree. `main.roc` can come after the nested headers, and an archive has up to 256 MiB unpacked. The isolate has 128 MiB (R-WH9). Which files does the read keep before it knows the names (all `.roc` files up to 1 MiB, only files whose first bytes are a `package` header, a second download of the asset)? | The tests check the answer only (P10, P11: a 2 MiB module that no entry names is accepted). The code agent needs the choice, and R-PU38 row 1 changes with it |
| Q314a-2 | **A path with a `\` (Windows-style separators) and a path with a drive letter (`C:/x`, `C:\x`).** Design 314 says "relative, stays in the bundle". On Linux `..\x` is one file name. On Windows it leaves the bundle. R-PU38 row 6 refuses both in a member path. Refuse them in a path entry too (proposed), or accept them as file names? | No test. The `PathFault` type has no tag for them yet |
| Q314a-3 | **Case.** `Util/main.roc` and the member `util/main.roc`: the key of R-PU38 row 17 folds ASCII case, so a lookup by key finds the file. roc on Linux does not. Is the path entry exact (proposed: `Util/main.roc` is a missing file) or by key? | No test |
| Q314a-4 | **Which values are a path entry?** `https://` and `http://` are URL entries. What is `ftp://x/y`, `file:///x`, `C:x` and an empty value `""`: a path (and then P2 to P3 refuse it) or a bad dep (the text of row 14)? | No test. P1 uses `https://` and `http://` only |
| Q314a-5 | **The URL in `main.roc` under another alias.** P6 says "the same text" and names no alias. Does the nested header `pf: platform URL` fit when `main.roc` has the same URL as `std: URL` (another alias) or as a platform entry with another alias? The proposal: the alias does not matter, the text of the URL does. | The tests use the same alias |
| Q314a-6 | **Reading to confirm: a cycle is accepted.** "Each file is read once" stops a cycle. I read it as: the second visit is skipped, so the cycle is accepted (also an entry that names `main.roc`). If the design means a refusal, 3 cases change (`PathEntryTest.roc` P7, `archive/p314-accepted-limits`) | In the tests as accepted |
| Q314a-7 | **Two faults in one header.** When two entries are bad (or a bad entry and a hidden URL), which `detail` comes first: the first entry in header order, or the first condition? And is the walk of nested files depth first or breadth first? The tests have one fault in each archive, and the 33rd-file cases are built so that any order gives the same entry | No test of an order |
| Q314a-8 | **A nested `roc:` pin and a nested entry that is a URL with another host** (not `https://`). P6 says each URL must be in `main.roc`. Is a nested `roc: "0.1.0"` a URL for P6? (Proposed: no, as `header_fields` treats the `roc` entry.) | No test |
| Q314a-9 | **A path entry to a package file with another name** (`util/Util.roc` with a `package` header, not `main.roc`). Condition 3 names the header only. Proposed: accepted. | No test |

## 7. Findings of the test step

| # | Finding |
| --- | --- |
| 1 | `scripts/test.sh` takes no lock and no cap by itself. The runs of this step used `.tmp/run.sh` (a script of the worktree: the lock of the main checkout `heavy.lock`, `systemd-run -p MemoryMax=16G -p MemorySwapMax=0`, `timeout 600`, the compilers and caches of the main checkout through `WORK`). No job died at its cap. The W0 run takes 4 s, the W2 run 49 s (419 cases). |
| 2 | I did not build `app.wasm` (6 to 8 minutes, heavy). The W2 cases ran on the build `2757721463-815936` of the main checkout (built 2026-12-19 22:25 from the code of slice 313a, and since then only docs commits). That build has the old refusal, so it is the right "red" build. The stub is never called by the Worker. After the code agent writes the code, `scripts/test.sh w2` builds again. |
| 3 | `worker/tests/frame.sh`, `roc fmt --check` and the `unit_modules_check` of `scripts/test.sh w0` pass. `roc check` of `worker/main.roc` and `worker/archive-test.roc` pass with the stub. `scripts/test.sh check fmt` pass. W0: 1170 passed, 38 failed (all in `PathEntryTest.roc`). W2: 408 passed, 11 failed (all `p314-*`). |
| 4 | Red reasons: W0 `resolve_path` crashes with "todo". Every other red case has the old answer (`BadDep` text `... is not a package URL with a hash: <path>`, or 422 where 200 is expected). |
| 5 | I checked the expected rows of the W0 shapes with a copy of each shape that has no path entry (they pass today), so a green run later checks the new rule and not a wrong row. The offset of the `header does not parse` case is computed in the test with `Header.parse`. |
| 6 | The design text of 314 section 4 and R-PU38 row 1 disagree (Q314a-1). |
| 7 | Memory: the biggest W0 case builds a 2 MiB module and a 1 MiB nested header in a list. No W0 job came near its cap. The W2 `p314-accepted-limits` and `p314-refused` cases make the Worker read 1 MiB headers, but not more than the old `pu38-paths-and-header` case does. |

## 8. Answers (TalonRegistry, 2026-12-19; the human confirms them in the review)

| # | Answer | Rule |
| --- | --- | --- |
| Q314a-1 | One pass, no second download, and no archive in memory. `roc bundle` writes `main.roc` first (R-PU38 row 7), so most reads know at once if a path entry exists. When `main.roc` is complete and has no path entry, the reader collects no other file: the cost of such a release does not change. Else, for each file member with a name that ends with `.roc` and a size of at most 1 MiB, the reader collects the file, parses its header, and keeps only the entries (alias, value, `platform` word) or the fault. It does not keep the bytes. The size of each larger `.roc` file is kept for the text of P9. The walk (P2 to P8) runs in `finish`. "Two passes over the bytes in memory" in 314 section 4 is replaced by this | P15 |
| Q314a-1, limit | The text of all kept entries is at most 8 MiB. Over it the reader keeps no more. When `main.roc` has a path entry, the release is then refused: `the package headers of the bundle have more than 8388608 bytes of entries`. With no path entry in `main.roc` it has no effect | P15 |
| Q314a-2 | Refused. New tags `Backslash` and `DriveLetter` of `PathFault`. Texts: `the path has a backslash`, `the path starts with a drive letter`. `C:x` is a drive letter too | P2 |
| Q314a-3 | Exact. `Util/main.roc` does not name the member `util/main.roc`: `the bundle has no file Util/main.roc` | P3 |
| Q314a-4 | A value with `://`, and the empty value, are not a path: a bad dep with the text of row 14, in `main.roc`. In a nested header, a value with `://` is a URL for P6, and the empty value is a bad dep too | P1, P6 |
| Q314a-5 | The alias does not matter. Only the text of the URL counts, also for a platform entry | P6 |
| Q314a-6 | Confirmed: a cycle is accepted. The rule is there to hide nothing, not to replace the checks of roc. An entry that names an app or a platform `main.roc` is refused by P4 | P7, P4 |
| Q314a-7 | Breadth first. Files in the order in which they are named, entries in header order, and the first fault wins. For one path entry the order is P5, P2, P3, P9, P4, P8. A URL entry is checked at its place in the header | P7 |
| Q314a-8 | A nested `roc` entry is not checked, except when its value has `://`: then P6 holds for it. So it cannot hide a URL | P6 |
| Q314a-9 | Accepted when the name ends with `.roc`. Else refused: `the file <path> is not a .roc file` (at the place of P4) | P4 |

## 9. Open after the answers

| # | Point | Effect |
| --- | --- | --- |
| O1 | `C:\x` has a backslash and a drive letter. Which text, `Backslash` or `DriveLetter`? The order inside one entry (Q314a-7) names neither | No test of `C:\x` |
| O2 | The text of a bad dep in a nested file (empty value): the holder is the nested file (proposed) | In the tests (red) |
| O3 | `kept` exactly at the limit: the tests use 99 and 101 of 100, so they do not fix it. `kept_verdict` at the limit passes (at most 8 MiB) | At the limit is in the test: `Ok` |
| O4 | The place of the `.roc` name check against P9 (a 2 MiB `main.txt`): the answer says at the place of P4, after P9. No test | None |
| O5 | The real 8 MiB limit has no end to end test (it needs 8 MiB of entry text). `collect_choice` and `kept_verdict` take the limit as a parameter, so W0 tests them with 100. The code agent must give `max_kept_bytes` to both | None |
| O6 | Answers that contradict a fact in the code: none found. Q314a-4 matches the code today (`dep_of` refuses each value that does not start with `https://`), so these cases are green now | None |

### 9.1 Answers to section 9 (TalonRegistry, 2026-12-19)

| # | Answer |
| --- | --- |
| O1 | The drive letter wins for `C:\x` |
| O2 | The proposed text stays |
| O3 | Exactly at the limit is accepted |
| O4 | The `.roc` name first, then the 1 MiB limit |
| O5 | The code agent passes `max_kept_bytes` in the real read, and the review of the code checks this line |

## 10. Code step (2026-12-19)

| # | Point |
| --- | --- |
| 1 | `AppBesideTest.roc:398` (slice 313a) is red. Its second clause says that `header_fields` refuses the header of the joy app (a platform URL and `joy_runtime: "runtime/main.roc"`). P1 and the approved `PathEntryTest.roc:208` say that the same shape is `Ok`. The clause is out of date. The test agent or the human changes it (TW18). |
| 2 | `collect_choice` collects also when `kept` is equal to the limit. Else a header after that point is not seen, and the answer depends on the order of the members. |
| 3 | The default `max_collect_bytes` of roc-tar (16 MiB, the sum of all collected files) is raised to 256 MiB. Else a bundle with more than 16 MiB of `.roc` files before `main.roc` is refused. The reader holds one file at a time. |
| 4 | The kept entries are packed in bytes. A list of records takes about 30 bytes for an entry of 1 byte, so 8 MiB of text could need more memory than the isolate has. |
| 5 | Choice for the review: a URL that `main.roc` has only as the value of its `roc` entry does not count for P6. That entry gives `roc_pin` and no dep, so the closure of `tln` does not see the URL. |
| 6 | Choice for the review: the limit of the kept entries is checked before the entries of `main.roc`. So `KeptOver` comes before a bad URL in `main.roc`. |
| 7 | Not in the rules: a nested header with 2 platform entries is accepted here (roc refuses it, R-PU38 row 13). |

Measured in workerd (Miniflare, one read, CPU of the process; the peak RSS includes about 77 MiB of workerd itself):

| Archive | CPU | Peak RSS |
| --- | --- | --- |
| 100 modules of 1 MiB, `main.roc` first, no path entry: the code of 313a | 0.77 s | 159 MiB |
| The same, the code of 314a | 0.66 s | 157 MiB |
| 100 modules of 1 MiB, `main.roc` last, with a path entry | 0.74 s | 159 MiB |
| 4,900 small modules, `main.roc` last, with a path entry (first with no path entry: 0.49 s, 146 MiB) | 0.52 s | 149 MiB |
| 10 package headers of 1 MiB, full of short entries, `main.roc` last | 0.33 s | 161 MiB |

## 11. Tests added after the code step

| Case | Rule | Layer |
| --- | --- | --- |
| 17 MiB of `.roc` text before main.roc, with a path entry: accepted (the 16 MiB default of roc-tar for collected files would refuse it); the same with main.roc first | P15 | W0 |
| The real limit end to end: 15 nested files with a 524287 byte URL entry and one file with a `roc` pin of 524284, 524285 or 524286 bytes: 8388607 and 8388608 bytes of entries pass, 8388609 are refused (`KeptOver` text), with main.roc first and last | P15 | W0 |
| 17 big files and no path entry in main.roc: no effect, main.roc first or last | P15 | W0 |
| `choose` with the state of a kind read (`NoPath`): only main.roc is collected. A kind read of a bundle with a missing path and 17 MiB of `.roc` text gives the kind (`empty_kind`, `finish_kind`) | P15 | W0 |
| A nested URL that main.roc has only as the value of its `roc` entry: refused (hidden URL text) | P6 | W0 |

The W0 run of all modules takes 3.3 s and has a peak of 660 MB (cap 16 GB). Counts: W0 `PathEntryTest.roc` 72 `expect`s, all green with the code; W0 total 1238 pass; W2 421 pass (fresh build `1091101309-832861`). The kind-read case (`empty_kind`) cannot be seen through the public API of the state, so the test uses `choose` with `main: NoPath` and the result of a kind read.
