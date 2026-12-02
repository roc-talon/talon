# Review of the id draft (docs/slices/267-roc-releases-registry.md), as a client author

2026-12-02, HEAD 42d06474. Not tested: unknown members in the closure answer, and `?:` members on the Worker's compiler (`records` must build on both). TEST = a `roc test` against `cli/lib` and `packages/records` (41 expects on the pinned nightly 2026-11-13; 40 pass. The one that fails is my guess that `nightly-2026-7-3-...` is a nightly for the client: it is not). CALC = Python or SQLite. READ = read only. The test source is in section 9. The Worker was not run.

## 1. Result

| # | Finding | Severity | Who |
| --- | --- | --- | --- |
| B1 | A client with a kept list reads no change of an old row (R-AP47). A top-level member of each list page solves it with no extra request (section 6) | must, before 0.0.2 | both |
| B2 | Client and Worker can disagree on the order of two nightlies of ONE day, today. It can give a false bot fact (section 5) | should, 269a3 | CLI |
| B3 | A semver with build metadata (`0.1.0+hotfix`) is a release id for the client (TEST), and has no registry id. It compares `Same` with `0.1.0` but is not `same_id`. The client must use the SAME grammar as D-ID for "the release line" | must, 269a2 | CLI |
| B4 | `asset_name`, `size` and `published_at` of a row are not in the leaf (section 4). `published_at` decides `min-release-age`: a lying registry can make a release look old enough | accept or add | design |
| B5 | The nightly parser of `records.Id` takes the years 0000 to 9999. From `nightly-3405-06-15` the id is at or above 2^47, so it is in the release line (TEST). Years before 1970 give a negative id. Only a tag of the real repo gets a `toolchains` row, but hints and facts compute the id from any text | small fix: refuse days outside 0 to 2^19 - 1, for example in 267 | registry |
| B6 | Upper-case `RC2`, `_RC1`, `-rc.10` (section 3): no numeric code fits the semver order of a spelling such as `RC10` and `RC2` (TEST: semver puts `RC10` before `RC2`) | no change now; D-ID-b keeps the room | registry |
| B7 | A scheme that D-ID cannot hold stops automatic choices at the last listed release, with no message (section 7) | note text in 269d | CLI |

None of these breaks D-ID-a or D-ID-b. Recommendation: D-ID-b, with D-ORDER, D-LEAF and D-LINE, plus B1, B3 and B5.

## 2. D-ID-a (low bits 0) and D-ID-b (low bits 2^28 - 1)

| Attack | D-ID-a | D-ID-b | How checked |
| --- | --- | --- | --- |
| Largest id `15.1023.1023` under 2^53 | 4644336847290368 | 4644337115725823. 2^53 is 9007199254740992 | CALC |
| Exact as a double, in SQLite `REAL` and `TEXT` round trips | yes | yes (odd numbers under 2^53 are exact) | CALC |
| Roc `I64` (`Id.nightly_id`), D1 `INTEGER` bind as text with `CAST` | fits | fits | READ |
| Injective and in version order | yes. The carry `2^19 + Y * 2^10` (Y = 1023) goes over bit 20 of X, but the sum stays strictly increasing, since `Y * 2^10 + Z` is under 2^20 | same | CALC, corners of all 3 fields |
| `id >= 2^47` for each release | yes: 0.0.0 is 2^19 * 2^28 = 2^47 exactly | yes | CALC |
| Text order: is an id ever sorted as text, or put in the wire? | No. The id is not on the wire: rows, runs, windows, epochs have tags. The client has no id at all | same | READ: no `nightly_id` in `cli/lib`; `records.Toolchain.Row`, `Closure` |
| `id & (2^28 - 1)` read as sha7 | No consumer found in `worker/`, `sql/`, `cli/`, `packages/`. The tag has its own column | `fffffff` would be a possible sha. No consumer | READ (grep of `bitwise_and`, `268435456`, `& 268435455`, `% `) |
| `id >> 28` read as a day | Only as a sort key: `closure/prefix.sql:15-16`, `compat/artifact_runs.sql:4`, `artifact_hints.sql:3`, `0002_triggers.sql:109-132`. The sweep window (548 days) and the trim use `published_at` | same | READ |
| `id + 1` as an exclusive bound | No `nightly + 1` in `worker/` and `sql/`. The `+ 1` and `- ROW_NUMBER` are on `ord` | The final of X.Y.Z plus 1 is the base of X.Y.(Z+1), which is no release (its release ends in fffffff), but is the place of its first prerelease. A future half-open range `[id, id + 1)` is right; `[id >> 28, (id >> 28) + 1)` is also right. A bound "up to X.Y.Z" must be `<= id` | READ, CALC |
| Adjacent ids | D-LINE uses `ord`, not ids. `runs.sql`, `artifact_runs.sql`: the island `ord - ROW_NUMBER()` joins the last nightly and the first release (they have adjacent `ord`) unless the line is in the PARTITION. The same for `LAG`, `SUM .. OVER`, `nearest` (side partition), `e` (MIN, MAX of `ord`), `w` (one `lo`, `hi`) and both `0002` trigger arms | same | READ |
| A later prerelease below its final | Impossible: 0 is the floor, so it can only sort after | Any value under 2^28 - 1 | CALC |
| 2 tags, 1 id | No: each tag text has one form (no leading zero, no `+`, no pre) | same | CALC |
| Bytes in SQLite | 8 (the draft says it) | 8 | - |

D-ORDER: with D-ID-b, R-MX16 on (final, t = 100) and (rc, t = 200) gives final, rc. `ORDER BY id` gives rc, final (CALC). So D-ORDER is needed only when a prerelease gets an id. It costs nothing to write it now, and later it would be a migration of 4 texts and a trigger. Recommendation: write it now.

Choice: D-ID-b. D-ID-a has no advantage that I found, and one permanent loss.

## 3. Encodings of a prerelease in the 28 low bits (nothing to decide now)

Upstream used `0.1.0_RC1` and `0.1.0-RC2` (RELEASE.md). roc's header grammar is `X.Y.Z[-pre]`.

| Encoding | Holds | Breaks on |
| --- | --- | --- |
| E1: bits 24 to 27 a kind (alpha 1, beta 2, rc 3, final 15), bits 0 to 23 a number | `-alpha.1`, `-beta.2`, `-rc1`, `-RC2`, `-rc.10` | Differs from semver for `RC10` < `RC2` and for upper case (`RC2` < `rc1`, TEST). Two spellings of one kind and number (`RC2`, `rc2`, `rc.2`) collide in one id: the PRIMARY KEY (nightly, target) takes the first only |
| E2: E1 plus 2 bits for the spelling | The same, no collision of the 4 spellings | A fifth spelling |
| E3: number by publish order of the prereleases of a version | any text | Not from the tag alone, which each route needs |
| E4: no id for a prerelease, for ever | - | Named use only, from GitHub (Q650 D3). Needs nothing |

If a client is to order prereleases, it must use the same code as the registry and not `Semver.order_relative_to`. Recommendation: E4 now. Room is kept by D-ID-b.

## 4. The leaf check from tag, target and row

| Question | Answer |
| --- | --- |
| Can the client compute the group? | Yes: the tag form gives the line, the line gives the repo, the row gives the target. `check_leaf` today compares any non-nightly group as a package and fails (TEST, F17), so it needs its own case, made by the tag form and not by a `starts_with` of a group that the row gave |
| Can a nightly leaf pass for a release, or the reverse? | No, if the group comes from the tag form: the group and the version are both compared. A package group starts with a host (`github.com/...`), so `roc-lang/roc:` cannot be a package group |
| Can another target's bytes pass? | No: the target is in the group |
| Is the URL bound? | No URL in the row (R-AP80). Built as `https://github.com/roc-lang/roc/releases/download/<tag>/<asset_name>`. `asset_name` is not in the leaf: TEST, a row with `asset_name` `zzz` and `size` 999 and `published_at` 0 passes the leaf check. A lie gives a 404 or a hash failure (exit 16), never other bytes. With D-ASSET the client can compute the name of a release (equality) and refuse another: one line, recommended |
| `size` | Wrong size: a wrong progress or consent text, and a failed download. No other effect |
| `published_at` | Used for `min-release-age` (2 days, automatic choices), `--snapshot <time>` and the nightly order in a day. Not in the leaf. The leaf has its own `time` (`Tlog.Leaf.time`), which is in the log. Lie: a fresh bad release looks old. Option: the client takes the LATER of `published_at` and the leaf `time` (minus nothing) for the age of the chosen compiler. Cost: the bundle is read for the check anyway. Effect: a release that was listed late (a backfill) is young at first. Recommendation: not for 0.0.2; write it as an accepted gap (as R-LV12 and R-SE11 class) |
| Old `log_index` in the row | The row names its index; the entry at that index must be equal. A wrong index is exit 16 |
| Is the leaf the first of its (group, version)? | Not provable. A second leaf of the tag with other bytes is the R-CV6 case: `row_changes` finds it if the registry shows both rows. A registry that shows only the second row to a new client passes. Same gap as packages and nightlies today |
| D-DONE (all 5 targets) | Not needed by the client. But the client cannot see it: a row for 1 target of a version is accepted. Good (RQ18 is then "the host has no row: no asset") |

What the client cannot derive: that the list is complete (a hidden newest row), that a tag was never listed, that a row was withdrawn, the order t of a nightly that it has no row of, whether a release has a complete set of targets, and the true publish time.

Paths that compare ids or tags across kinds (all client): `PinOrder.order_of` (callers: `Compiler`, `Proxy`, `Base`, `ResolveSelect`, `Fetch:72`, `ToolCompiler:60`, `Pin.gate`, `outside`), `Nightlies.order` (`sort_key`: a release is `[0,0,0,at]`, so first), `Matrix.rows`, `intervals`, `NightlyPlan`, `Lags`, `Manage`, `RocUse:117`, `Epochs.infer` by place. All are in 269a to 269c.

## 5. Can client and Worker disagree on the order of two compilers?

| Pair | Worker | Client | Disagree? |
| --- | --- | --- | --- |
| 2 nightlies of 2 days | day | day | No |
| 2 nightlies of 1 day, both in the list with a time | `t` = MIN(published_at) in ms, then the id (sha as a number) | `published_at` in SECONDS (`// 1000`), then the sha text | Yes, when both are in one second and the ms order is against the sha order (TEST: 1999 ms and 1001 ms are `Before` by text). Very rare |
| The same, with `published_at: 0` (callers of F18: `Ladder`, `EvidenceFlow`, `InstallFlow`, `PickLoop:553`, `ProbeRange`, `ShareHook`) or with one not in the list | `t` | the sha text (TEST) | YES, whenever the time order is against the sha order. TEST (`Matrix.rows`): Worker order x, b, a, run `[x, b]`: with times 0 the client gives rows for x, a, b, a FALSE pass of rank 2 on `a`. With the times it gives x, b. The live list has 27 tags and no same-day pair (CALC), upstream has some (`nightly-2026-09-01-24e3995`, `-db83307`) |
| The same, one row per target | `t` is MIN over the targets | the row of the host | Only if the targets of one tag have different times. Live: none of 27 tags (CALC). D-DONE's later targets of a nightly use the same release time |
| `Nightlies.order` against `PinOrder` | - | day, time, id text against day, time, sha text | Equal except the 2 tag forms of a month in one second |
| 2 releases | the id | Today by date (`0.1.5` later than `0.2.0` is After, TEST): disagree. After 269a2 (version): equal to the id for each `X.Y.Z` | Fixed by 269a2 |
| release and nightly | the id (D-LINE: no statement compares them) | Today by date. After 269a2: no order | Fixed by 269a2, 269a3 |
| `0.1.0` and `0.1.0+x` | the second has no id | `Same`, not `same_id` (TEST) | B3: the client must not take `+` as the release line |
| Upper-case or 8-digit sha, `02-30` | no id (TEST) | `is_nightly` is true (TEST); the client orders it | The Worker reads a window end as missing, and a fact or hint is 400 for the whole request. `Publish.facts` filter (269a1) must use the grammar of the registry id, not `is_nightly`: move `Id.compiler_id` to `records` and use it there (267 has it; the CLI imports `records`) |
| `Publish.facts`, `ProbeShare`: text order "newest first" | none | text of the tag: `nightly-2026-September-..` sorts after `nightly-2026-1..`; `0.1.0` sorts before all; `0.10.0` before `0.9.0` | Only which 500 of more than 500 facts go. Use the order of the line, releases and nightlies each |
| `Facts`/`Db` file order | none | text | No meaning. Stays |

Options for B2: (a) keep `published_at` in ms in the client and pass the real times in the 6 callers with 0; (b) the Worker's order is sent (an `ord` member); (c) an order that needs no time (day, then the sha). Recommendation: (a), and one rule: an id with no known time that shares a day with another has no place (269a3 B6). (c) changes R-MX16 and the stored transitions.

## 6. D-STOP: the wire form of a yank (Q: read reliably by a client with a kept list)

Facts (TEST): `records.Toolchain.decode_page` takes an unknown member in a row and at the top (also an object or a list). `RegistryToolchains.file_text_keep` keeps an unknown top member, and an unknown row member of a KEPT row. `Wire.encode_row` writes only the known members, so an unknown member of a NEW row is lost in the file. A member declared `yanked ?: List(Str)` decodes when it is absent and when it is there; `null` or a wrong type fails the whole page (exit 15). Each command that reads the list sends one `GET /v1/toolchains?after=<largest>` with no `If-None-Match` (R-IX4), also when it has all rows. The answer has `max-age=300`.

v0.0.1 has no registry code: nothing breaks (READ). A HEAD client ignores a new member (TEST).

| Option | Form | Reliable with a kept list? | Cost | Offline, kept list | Break |
| --- | --- | --- | --- | --- | --- |
| Y1 | A member of each row | No: old rows are not read again | 0 | stale for ever | - |
| Y2 | A top-level member of EACH page: `"yanked": ["0.1.1", ...]`, the whole set, sorted | Yes: each command already sends this request | 0 requests, some bytes. One D1 column read | The client writes the set to `toolchains.json` (a top member) when it changed, also with no new row. Offline uses it | The set is complete in one answer; bound it (for example 100 tags). The absent member (older Worker) is "unknown": keep the kept set |
| Y3 | `GET /v1/toolchains/yanked` | Yes | 1 request for each command | own copy | One more failure mode: the list is read and this is not |
| Y4 | A counter in each page; on a change read all from 0 | Yes | 365 KB a year on each change, and the row must have the member | as Y1 until the next online read | A bug in the counter hides a yank |
| Y5 | Always read from `after=0` with `If-None-Match` | Yes | 304 mostly; the whole list on each new nightly | kept | Reverses R-AP47 |
| Y6 | A NEW ROW with a larger log index and an own leaf, for example `target` `yank`. A client of today skips it: `from_rows` and `row_changes` take the target of the host only (READ), the page decodes (TEST) | Yes, by R-AP47 itself, also with `log:N`, and the yank is IN THE LOG | A leaf form that is permanent, the `size > 0` check, `MIN(published_at)` and `GROUP BY nightly` see the row (they would need a filter). Unyank needs a second kind | kept and reproducible | Permanent form chosen in a hurry |

Rules of Y2 to fix before 0.0.2: never `null`, tags only (text), an unknown tag is ignored, the set of the LAST page counts, the edge cache makes it up to 300 s late, `--snapshot log:N` uses the same set (a yank is not in the log, so G3 does not hold for it; the same is true of a package yank).

Recommendation: Y2 for 0.0.2 (it is D-STOP (d)). Keep Y6 as the logged form of later: the client of 0.0.2 ignores such rows, so it can come without a break. Keep Y2 small: 1 member, 1 filter in the choices of Talon, 1 warning.

Behaviour of a yanked compiler in the client (proposal): automatic choices skip it (R-NS3 list, `init`, `setup`, R-SO14, `@latest`, steps, `update`, ranges, probe searches, newest-in-range of rank 4 only for a DOWNLOAD, an installed one is used as today). A name or a pin works, with the hash and log check and a warning. It is "listed" for Q647. An installed yanked default stays (note once in `roc update`). A newer listed release that is not yanked: `update` moves as usual. All releases yanked: RQ6 for the default (a nightly, or stop).

What a lie achieves (the yank is in no log):

| Lie | Effect | Power that the registry does not have already? | Unlogged path? |
| --- | --- | --- | --- |
| Invent a yank of the newest | Automatic choices stay on an older REAL, logged compiler (or none: exit 10) | No: hiding the row does the same today (a freeze: no freshness proof) | Never: yanked is "listed" |
| Hide a yank | A broken compiler stays the automatic choice | No: without a yank it is always so | Never |
| Different answers to different users | A split view of the set; the log cannot show it (T4 covers the tree only) | No for rows; new for the set, same class | Never |
| Invent a yank of ALL | R-NS3 finds nothing: exit 10 or, by RQ6, a nightly | It moves `init` to a nightly: real and logged. Acceptable only if RQ6 never picks an unlogged one | Never |
| Hide the ROW (not a yank) of a compiler that the user names | Q647: GitHub, no log | This is the risk that the user accepted. Section 8 N3 shrinks it | Only in the first run of a machine |

Acceptable: yes, with 2 conditions. (1) "Yanked" is tested before "not listed". (2) An automatic choice that finds only yanked rows never goes to GitHub.

## 7. A future upstream scheme

| Upstream ships | Registry | A deployed 0.0.2 |
| --- | --- | --- |
| 0.1.1, 0.2.0, 1.0.0 | listed | works |
| `0.1.1-RC1` (prerelease true) | no id | skipped in the list; a named use from GitHub (Q650 D3) |
| `0.1.0+hotfix`, `0.1.0.1`, `v0.2.0`, `release-0.2.0` | no id | Not a release id (B3 for `+`): skipped, and a pin is exit 19. roc reads `X.Y.Z[-pre]` only, so `+` and 4 parts cannot be a header pin |
| `2026.12.0` or `16.0.0`, or a Z over 1023 | no id (limits) | The client takes the text as a release id (TEST). Named: unlogged path with the note. Automatic: stops at the last listed one, silently (B7) |
| A release prerelease false, with 4 of 5 targets (a target dropped) | D-DONE: 422 for ever. The releases stop for ALL hosts | Same as above. D-DONE fixes the 5 targets for ever, and upstream can drop one. Option: a fixed list in the Worker that a deploy changes; not a data format. It is not in the id, so it can be changed later |
| A new target (`windows_arm64`) | not in the 5: should be taken when it is there, and not be required | Client target table (R-CV8): skipped |
| Assets renamed (`roc-0.2.0-linux_x86_64.tar.gz`) | D-ASSET: 422 | Not listed. Direct: not a candidate. The same stop, B7 |
| Nightly sha of 8 digits, or a new tag form | no id | `is_nightly` takes 8 digits (TEST); it sees the tag in `direct` only |
| A renamed repo, or a second one | D-LEAF has the repo in the text | Not listed. GitHub redirects the URL, not the leaf group: old rows stay valid |
| A second build of one version (a re-tag, `immutable` true says no) | The first row wins, R-PU9 | R-CV6: exit 16 for who saw the other digest |

B7, proposal: when `roc update` or `init` is in the release line, and the newest listed release is older than 120 days, no message today. Option: none for 0.0.2, or a line of the registry answer. Recommendation: none; `outdated` and `tln self update` are the place.

Does one unknown row break a deployed client? No: rows of an unknown tag form or an unknown target are skipped (READ), and the decoder takes unknown members (TEST). A row with `size` above 2^63, a negative number or a `null` breaks the page (exit 15).

## 8. The meaning of "not listed" (Q647-1)

Note: Q489 is R-AP74 row 4. The text of Q647 says R-AP61 row 4. Q489 holds H and downloads nothing, so Q489 itself is not a leak. The leak is R-RG9 (`Nightlies.list_plain!`, built-in registry gives no answer: the GitHub list, `Direct`), and the kept/offline cases.

| State of the list in this run | What it says about a tag with no row |
| --- | --- |
| S1 200, all pages read | Not listed |
| S2 200, page 2 fails | Not read (today the whole read fails: good) |
| S3 no answer, 5xx, 4xx, 3xx, bad body | Not read |
| S4 `--offline`, kept file | A row is listed; no row: not read |
| S5 R-RG9 fall back | Not read |
| S6 `--snapshot log:N` | Judge on ALL rows, before the hide. Hidden by N: "listed, after the snapshot" (exit 10), never GitHub |
| S7 a row of the tag for another target only | Listed, no asset for the host |
| S8 the tag is yanked | Listed |
| S9 the row is dropped by `row_changes` or R-CV6 | Listed, exit 16 |
| S10 the row has no valid sha256, size 0 or an unsafe asset name | Listed, "no asset" or exit 16, never GitHub |
| S11 the registry answers, but is older than release rows (before the deploy) | Not listed (S1). Right: the note says it is not in the log |
| S12 `direct` chosen by the user | The word does not apply: all is unlogged |

| Option | Definition | For | Against |
| --- | --- | --- | --- |
| N1 | As today: not read is `direct` | never blocks | A network attacker who breaks the registry request turns off the log check |
| N2 | Not listed = S1 only: the list was read to its end IN THIS RUN and has no row of the tag for ANY target, before each filter (S6 to S10). Not read: exit 15, names the cause and `TALON_REGISTRY=direct` | simple | A registry that hides a row later turns a logged compiler into an unlogged one |
| N3 | N2, and a tag counts as listed for ever on this machine when the kept rows have it, or when a first-seen row of `compat.db` (R-CV6, survives `cache clean`) has `source` `registry`. Such a tag that the list no longer has: exit 16, `<tag> was in the registry list and is not any more` | Closes the hide lie for each compiler that was ever seen | The hash is known then (first-seen), so the check is against a known value anyway: the gain is the log and the message. One more `compat.db` read. Needs the source name of the registry if 2 registries are used |
| N4 | N3, and the search of the LOG itself for the leaf | complete | The log has no index by name; a full read. No |

Recommendation: N3. It keeps the accepted risk of Q647 to a compiler that this machine never saw. Minimum for 0.0.2 is N2; N3 can follow with no format change (the first-seen row has `source`).

By state, for a NAMED compiler under N3: S1 GitHub with the note; S2 to S5 exit 15 (S5 also: the fall back of R-RG9 does not apply to a compiler download that is named); S4 with a kept row: the kept row; S6 to S10 as in the table; S12 as today. Automatic choices: never GitHub with a registry set (RQ21 for R-RG9). Nothing changes for a compiler that is installed.

## 9. The test source

Run: a copy of this text as `Q.roc` beside an app `q.roc` with `lib: cli/lib/main.roc`, `records: packages/records/main.roc`, `semver:` roc-semver 0.2.1, then `roc test q.roc` in a 16 GB scope. The line that failed is marked.

```roc
import lib.PinOrder
import lib.RegistryToolchains
import lib.Selector
import lib.LogProof
import semver.Semver
import records.Toolchain
import records.Closure
import records.Id
Q :: [].{}
row0 = "\"tag\":\"0.1.0\",\"target\":\"linux_x86_64\",\"asset_name\":\"a\",\"sha256\":\"b\",\"size\":1,\"published_at\":2,\"log_index\":3"
# 1 unknown members
expect Toolchain.decode_page("{\"toolchains\":[{${row0},\"yanked\":true}],\"more\":false}").is_ok()
expect Toolchain.decode_page("{\"toolchains\":[{${row0}}],\"more\":false,\"yanked\":[\"0.1.0\"]}").is_ok()
expect Toolchain.decode_page("{\"toolchains\":[{${row0}}],\"yanked\":[{\"tag\":\"0.1.0\",\"x\":null}],\"more\":false}").is_ok()
# 2 the kept file: unknown top member stays, unknown row member stays for kept rows
file = "{\"format\":1,\"rows\":[{${row0},\"yanked\":true}],\"yanked\":[\"0.1.0\"]}\n"
expect RegistryToolchains.parse_file(file).is_ok()
keep = RegistryToolchains.file_text_keep(RegistryToolchains.parse_file(file) ?? [], RegistryToolchains.file_extras(file))
expect keep == "{\"format\":1,\"rows\":[{${row0},\"yanked\":true}],\"yanked\":[\"0.1.0\"]}\n"
# 3 optional / defaulted members in a record decoder
Opt : { toolchains : List(Toolchain.Row), more : Bool, yanked ?: List(Str) }
opt : Str -> Try(Opt, _)
opt = |t| Json.parse(t)
expect opt("{\"toolchains\":[],\"more\":false}").is_ok()
expect opt("{\"toolchains\":[],\"more\":false,\"yanked\":[\"0.1.0\"]}").map_ok(|o| o.?yanked ?? []) == Ok(["0.1.0"])
# wrong type of the new member
expect opt("{\"toolchains\":[],\"more\":false,\"yanked\":null}").is_err()
# 4 a row of an unknown target (yank as a row)
expect Toolchain.decode_page("{\"toolchains\":[{\"tag\":\"0.1.0\",\"target\":\"yank\",\"asset_name\":\"\",\"sha256\":\"\",\"size\":0,\"published_at\":0,\"log_index\":9}],\"more\":false}").is_ok()
# 5 nightly ids against the line bound
expect (Id.nightly_id("nightly-3405-06-01-0000000") ?? 0) < 140737488355328
expect (Id.nightly_id("nightly-3406-01-01-0000000") ?? 0) >= 140737488355328
expect (Id.nightly_id("nightly-1969-12-31-0000000") ?? 0) < 0
# 6 sha length and case: client id against registry id
expect PinOrder.is_nightly("nightly-2026-12-01-abcdef12")
expect Id.nightly_id("nightly-2026-12-01-abcdef12").is_err()
expect PinOrder.is_nightly("nightly-2026-12-01-ABCDEF1")
expect Id.nightly_id("nightly-2026-12-01-ABCDEF1").is_err()
expect PinOrder.is_nightly("nightly-2026-02-30-abcdef1")
# FAILS: expect PinOrder.is_nightly("nightly-2026-7-3-abcdef1")
# 7 release text forms the client takes
expect PinOrder.is_release("0.1.0+hotfix")
expect PinOrder.is_release("16.0.0")
expect PinOrder.is_release("2026.12.0")
expect PinOrder.is_release("0.1.1024")
expect !PinOrder.is_release("v0.1.0")
expect !PinOrder.is_release("00.1.0")
expect !PinOrder.is_release("0.1.0-RC2")
expect !PinOrder.is_release("0.1.0_RC1")
expect !PinOrder.is_release("0.1")
# 8 order
t0 = []
expect PinOrder.order_of("0.1.0", "0.1.0+hotfix", t0) == Same
expect !PinOrder.same_id("0.1.0", "0.1.0+hotfix")
ver = |a, b| match (Semver.parse(a), Semver.parse(b)) {
	(Ok(x), Ok(y)) => x.order_relative_to(y)
	_ => Same
}
expect ver("0.1.0-RC10", "0.1.0-RC2") == Before
expect ver("0.1.0-rc.10", "0.1.0-rc.2") == After
expect ver("0.1.0-RC2", "0.1.0-rc1") == Before
expect ver("0.1.0-RC2", "0.1.0") == Before
# 9 same-day nightlies: with no times the client uses the sha text
a = "nightly-2026-09-01-24e3995"
b = "nightly-2026-09-01-db83307"
expect PinOrder.order_of(a, b, []) == Before
expect PinOrder.order_of(a, b, [{ id: a, published_at: 20 }, { id: b, published_at: 10 }]) == After
expect PinOrder.order_of(a, b, [{ id: a, published_at: 0 }, { id: b, published_at: 0 }]) == Before
# the truncation to seconds: server ms 1999 and 1001 give one second
expect PinOrder.order_of(a, b, [{ id: a, published_at: 1999 // 1000 }, { id: b, published_at: 1001 // 1000 }]) == Before
# 10 patch published later than the next minor: the client (today) by date
expect PinOrder.order_of("0.1.5", "0.2.0", [{ id: "0.1.5", published_at: 1900000000 }, { id: "0.2.0", published_at: 1800000000 }]) == After
# 11 leaf of a release against the code of today, and group confusion
leaf = { grp: "roc-lang/roc:linux_x86_64", version: "0.1.0", hash: "sha256:b", time: 1 }
check = LogProof.compiler_check({ tag: "0.1.0", target: "linux_x86_64", asset_name: "a", sha256: "b", size: 1, published_at: 2, log_index: 3 })
expect LogProof.check_leaf(check, leaf) == Err(EntryDiffers)
# the row asset_name, size and published_at are not compared with the leaf
nleaf = { ..leaf, grp: "roc-lang/nightlies:linux_x86_64" }
other = LogProof.compiler_check({ tag: "0.1.0", target: "linux_x86_64", asset_name: "zzz", sha256: "b", size: 999, published_at: 0, log_index: 3 })
expect LogProof.check_leaf(other, nleaf) == Ok({})
expect Closure.decode_answer("{}").is_err()
# the same-day false pass (own file W.roc, 2 expects, both pass):
# x0 = nightly-2026-08-31-aaaaaaa, run { from: x0, to: b, Bot, Pass }
# Matrix.rows with D [x0, a, b] and published_at 0 is [x0, a, b]; with x0 5, b 10, a 20 it is [x0, b]
```
