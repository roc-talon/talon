# 269a Two lines, ids and the fact filter (Roc releases, part 1 of 4)

Phase: P2. Status: scope, 2026-12-02. No tests, no code. Evidence: `research/roc-0.1.0/AUDIT.md` (F numbers), `RELEASE.md` (X numbers).
Ids: slice 269 (this file and 269b, 269c, 269d: all CLI parts) and slice 270 (`270-bot-releases.md`), Design Q647 to Q650 (G-C277 to G-C280). Slices 267 and 268 are the registry's: `267-roc-releases-registry.md` (D-ID, D-LEAF, D-ASSET, D-DONE, D-LINE). Review of it: `research/roc-0.1.0/ID-REVIEW.md` (B numbers of it are named IR-B). Questions have local names (RQ1 ...): the list for all 4 files is section 8 of this file.

Order of the parts:

```mermaid
flowchart LR
  a["269a1 publish filter"]
  b["269a2 order in a line"] --> c["269a3 evidence in a line"]
  b --> e["269a5 prefixes"]
  d["269a4 bad pins"] --> g
  b --> f["269b1 list reader, asset rule"] --> g["269b2 named, not listed"] --> h["269b3 gates, install"]
  b --> i["269c1 update, default moves"]
  c --> j["269c2 upgrade, unify, ranges"]
  f --> k["269d1 registry rows, log"] --> l["269d2 one source, default"] --> m["269d3 share, texts, live"]
  h --> k
  i --> l
  j --> l
```

| Label | Meaning |
| --- | --- |
| NOW | Can start now: the answer is in Q647 to Q650 and no registry id is needed |
| DESIGN | Waits for the design text of a rule that Q647 to Q650 replaces |
| RQn | Waits for the answer of an open question |
| ID | Waits for the user's accept of D-ID, D-LEAF, D-DONE of the registry draft |

## 1. Rules

R-NS1, R-NS7 (replaced by Q648: DESIGN), R-SO4, R-EP1, R-EP6, R-EF1, R-AP17, R-AP19, R-PUB3, R-AP71, R-CH16, R-SC10, R-SC12, R-TF5, R-DI3, R-PX; Q648, Q650 D3, D5 (a), D6, D11.

## 2. Parts and behaviours

| Part | # | Behaviour | Rule | Finding | Start | Size |
| --- | --- | --- | --- | --- | --- | --- |
| 269a1 | B1 | `Publish.facts` sends only facts whose compiler is an official nightly tag. A release, `git-*`, `link-*`, `copy-*` and a user-channel build stay local. They do not count for the 500 limit. With none left: the R-PUB3 warning, no `compat` member | R-PUB3, R-AP71, R-CH16, Q431 | F6 | NOW (a fix of today also with no release) | S |
| 269a2 | B2 | `line` of an id: nightly, release, other. The 2 tag forms of a nightly are one line. A prerelease id is of the release line only for text and pins, never in an order of selectable compilers | Q648, Q650 D3 | F3 | NOW | S |
| 269a2 | B2b | The release line is the grammar of D-ID (`X.Y.Z`, no `+`, no pre), from one function (`records.Id.compiler_id` or its parse, slice 267), not `PinOrder.is_release`. Today `0.1.0+hotfix` is a release of the client (IR-B3). A version over the limits stays a name and is never selected: RQ22 | Q648 | IR-B3 | NOW; RQ22 | S |
| 269a2 | B3 | Two releases compare by version, never by date, also when one has no date. Two nightlies as today | Q648 | F3, F24 | NOW | S |
| 269a2 | B4 | Ids of two lines have no order. The pure function says so with its own result, so that a caller cannot read it as older, same or newer | Q648 | F5, F10 | NOW | M |
| 269a2 | B5 | `>=<release>` admits only releases at or after it, `>=<nightly>` only nightlies (the code of today for the kind; the version order of B3 is new). `=`, `^`, `0.1.*` do not change | Q648 (RQ2 can change it) | F3, F9 | NOW for two ids of one line; RQ2 for the other line | S |
| 269a3 | B6 | `Matrix.rows`, `Matrix.intervals`: a run or epoch covers only ids of the line of both its ends. Ends in 2 lines, or an end that has no place in the order: the item gives rows only for an id that is equal to an end, else none. It never becomes "from the start" or "to the end" | R-AP17, R-EF1, Q648 | F10, F11, F18 | NOW | M |
| 269a3 | B6b | Two nightlies of one day: the client keeps milliseconds and the real times in the callers that give 0 now. An id with no time that shares a day has no place. TEST: today a run of the Worker order gives a false pass on the other nightly of the day | R-MX16, R-AP17 | IR-B2 | NOW | S |
| 269a3 | B7 | `Epochs.infer`: the epochs, "adjacent" (R-EP1) and the "before and after" of R-EP6 (b) are made in one line. A direct-only release is never a target or a source of an inferred fact, also next to another release | Q648, Q650 D5 (a) | F12 | NOW | M |
| 269a4 | B8 | Proxy: a header pin that the parser reads and that is not a full id is exit 19, with file and line, the same text as `tln`. Nothing runs. A header that the parser cannot read stays R-TF5 (the proxy goes on) | Q650 D3, R-SC12 | F14 | NOW | S |
| 269a4 | B9 | `X.Y.Z-<pre>` (semver grammar, as roc reads it) is an id that can be named: pin, `.roc-version`, `ROC_TOOLCHAIN`, `roc +`. It is never selected: no range, `*`, `@latest`, step, "newest installed". `0.1.0_RC1` is not an id: exit 19 or 2, as today | Q650 D3, R-DI3 | F14 | NOW (the download is 269b, RQ9) | M |
| 269a4 | B10 | FROZEN by the user (2026-12-02: -safe builds are not decided; no test). A `-safe` tag: one clear text at each place (argument exit 2; pin and `.roc-version` exit 19; `ROC_TOOLCHAIN` exit 2) | Q650 D11 | F19 | NOW | S |
| 269a5 | B11 | A text that parses as a full version is never a prefix. A shorter version text matches only at a `.` (`0.1` is `0.1.x`, not `0.10.x`). Nightly prefixes do not change. All callers: `install`, `default`, `remove`, `use` | Q650 D6, R-SC10 | F15 | NOW | S |

Output (proposed, TW24):

| Case | Text |
| --- | --- |
| B10 (FROZEN, proposal only) | `nightly-2026-11-27-f79ae91-safe is a -safe build, and Talon does not support it. Use nightly-2026-11-27-f79ae91.` In a pin, the prefix `<file>:<line>: the roc pin` as today |
| B8 | The text of `Locked.roc:54`: `<file>:<line>: the roc pin <text> is not a full compiler id` |
| B1 | no new text |

Facts that limit the scope:

| Fact | Effect |
| --- | --- |
| X8 | roc itself gives a warning and exit 2 for a pin of another compiler. Talon reads the summary (`Probe.classify` row 7, R-RC1), so a probe across compilers is `Pass`. No change; one guard test (below) with the real 0.1.0 text |
| X11 | A `-safe` binary prints the plain id. Talon cannot see that a `roc` on `PATH` is a `-safe` build: its facts go to the key of the plain nightly. B10 cannot catch it: RQ11 |

## 3. Tests (red first)

| Layer | Case | Checks |
| --- | --- | --- |
| L0 | `PublishTest`: rows on nightly, `0.1.0`, `0.1.0-RC2`, `git-`, `link-`, user build: only the nightly goes; 501 rows where 1 is a release: no warning; only releases: empty | R-PUB3, R-CH16 |
| L0 | `PinTest`: `0.1.10` after `0.1.9`; `0.1.5` with a later date than `0.2.0` is older; a missing date changes nothing; each cross pair has no order (both directions); `>=0.2.0` refuses `0.1.0` with a date | Q648 |
| L0 | `MatrixTest`: run `[0.1.0, nightly]`, `[nightly, 0.1.0]`, `[0.1.0, 0.1.1]` with D of nightlies only, of both, with `0.1.0` dated between 2 nightlies; end not in D; `published_at` 0 | R-AP17 |
| L0 | `EpochsTest`: pass on 2 nightlies around a release date: no fact for the release; pass on 0.1.0 and 0.1.2 (listed): 0.1.1 gets it; the same when direct-only: none | R-EP6, D5 |
| L0 | `ConsentTest`, `CompilerTest`, `NightliesTest`: B9 to B11, with `0.1.1` and `0.1.10` installed | D3, D6 |
| L0 | `ProbeTest`: guard, the mismatch output of `roc check` 0.1.0 (exit 2, `0 errors and 1 warning`) is `Pass` | R-RC1 |
| L2 | `publish/rl1-release-fact`: the stored facts have one release: the request body has the nightly only, exit 0 | F6 |
| L2 | `proxy/rl2-bad-pin`: `0.2.0+x`, `v0.1.0`, `alpha4-rolling`, `0.1`, `-safe`: exit 19, no child. `rl3-bad-pin-outranked`: `roc +<id>` and `ROC_TOOLCHAIN` still run (ranks 1, 2) | F14 |
| L2 | `roc/rl4-range-two-lines`: `>=0.2.0` with a dated `0.1.0` and a nightly installed, `TALON_AUTO_INSTALL=no`: exit 13, no run (R-SO13: a required download that the consent refuses; today it runs 0.1.0) | F3 |
| L2 | `roc/rl5-prefix`: `roc remove 0.1.1` with only `0.1.10` installed: exit 2, nothing removed; `roc default 0.1` is an error when `0.1.0` and `0.1.10` are installed | F15 |
| L2 | `roc/rl6-safe`: FROZEN (the user froze -safe, 2026-12-02; the case is in `research/slice-269a/frozen-safe/`) | F19 |
| L2 | `registry/rl7-run-end-release` (also `outdated`, `why`): the closure answer has a run with end `0.1.0` that D does not list: no bot pass on any nightly, and the unit probe runs | F10, F11 |
| L3 | `compilers/rl8-pin-forms` (fake `roc`): pin `0.1.0` installed runs; bad pin exit 19 | F14 |

## 4. Old tests that assert the old rule

| Test | Old assertion | Why it changes |
| --- | --- | --- |
| `PinTest.roc:195-212` | One order by date of both kinds | Q648 |
| `PinTest.roc:211-212`, `CompilerTest.roc:324` | A release with no date is older than each nightly | B4 |
| `CompilerTest.roc:155-171` | Mixed order in a range | B4; the part about "newest of both" waits for RQ1 |
| `PinTest.roc:48`, `:51` | `>=` admits its own kind only | STAYS under B5. Only the rule id changes (Q648 in place of Q9) |
| `NightliesTest.roc:425` | A version text is a prefix | B11 |
| `MatrixTest`, `EpochsTest` | A hidden end is always a dated nightly | B6: cases with an end that is not in D must be read one by one |
| CLI `PublishTest` | Rows of one kind only | New cases; the old ones stay |
| `ProxyTest` / L2 cases with a bad pin that runs the default | Silent default | B8 (search `is not a full compiler id` and the pin fixtures before the hand-off) |
| `SharequeueTest.roc:149`, `SmokeTest.roc:156`, `ClosurerequestTest.roc:71` | Release refused / window accepted | STAY in 269a (269d3) |

## 5. Mutation targets

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | `Publish.facts` without the filter | rl1, `PublishTest` |
| M2 | Releases compared by date | `PinTest`, rl4 |
| M3 | Cross-line result read as `Before` | `MatrixTest`, rl7 |
| M4 | An end with no place read as "from the start" | rl7 |
| M5 | R-EP6 (b) over both lines | `EpochsTest` |
| M6 | Prefix match with no `.` | rl5 |
| M7 | Proxy falls back to the default on a bad pin | rl2 |
| M8 | Bad pin checked before ranks 1 and 2 | rl3 |

## 6. Size

269a1 S (30), 269a2 M (200), 269a3 M (200), 269a4 M (200), 269a5 S (60). Each is under the TW19 limit; 269a2 changes a type that about 15 callers match. Where a caller needs an answer that is open (the newest of both lines), 269a2 keeps the behaviour of today for that caller and names it in the Disputes part.

269a3 must ship before the first release row (F10). D-LINE of the registry makes each run and epoch in one line, so a client without 269a3 gets no false row from a run `[0.1.0, 0.1.1]` (from is placed, to is not: no row). 269a3 stays necessary: the client must not depend on the server for a false pass.

## 7. What a v0.0.1 user meets when the registry serves release rows

| Item | Result |
| --- | --- |
| Release rows of `/v1/toolchains`, runs, log leaves | Nothing: v0.0.1 has no registry, closure, publish or log code. It reads only the GitHub nightlies list |
| A project of a 0.0.2 user with `roc: "0.1.0"` | v0.0.1 cannot install it: `roc install 0.1.0` is exit 2, the proxy is exit 13 and both fixes fail (F1, F2). A hand-installed or PATH 0.1.0 works |
| `[toolchain] roc = "^0.1"` | Exit 10 unless 0.1.0 is installed; `>=0.2.0` can run 0.1.0 (F3) |
| `roc update` with default 0.1.0, `upgrade` on a 0.1.0 project | Moves to a nightly (F4, F5) |
| A pin `0.1.0-RC2` | The default compiler runs with no message (F14) |
| `tln self update` or the install script | Gives 0.0.2. Release note line (proposal): `Update tln before you use a numbered Roc release.` |
| A build of HEAD from before this slice (smoke binaries, not released) | Skips release rows (`Nightlies.from_rows`). Wrong facts only if a run has ends in 2 lines (D-LINE forbids it) |

## 8. Open questions for slice 269 (TW17: not decided)

| Id | Question | Options | Recommendation | Blocks |
| --- | --- | --- | --- | --- |
| RQ1 | "Newest installed" when both lines are installed and nothing selects one: R-SO24 (no default), R-ST16 case 1, R-RR1 (the default was removed), R-SO4 with `*`, the unpack compiler | (a) releases first, a nightly only if no release. (b) nightlies first. (c) by install time. (d) R-RR1: stay in the line of the removed default, else (a) | (a), and (d) for R-RR1. It agrees with Q649 | 269c1, 269c3 |
| RQ2 | `*` and "no range" in `[toolchain] roc`: which line? And does a `>=` bound admit the other line? | `*`: (a) both lines, the pick stays in the line of the held compiler; with none held, RQ1. (b) the release line only. Bound: (c) own line only. (d) the other line is not limited by the bound | (a) and (c) | 269c2, 269c3 |
| RQ3 | `@latest`, `@-N`, `@+N` with no line word, and `roc use @latest` on a project with no pin | (a) the line of the held compiler or default, else RQ1. (b) `@latest` is the release line, `nightly@latest` the other. (c) error with both words | (a) for steps, and (a) for `@latest` with `stable@` and `nightly@` as the explicit words | 269c1 |
| RQ4 | The words (D2 was not answered): `stable`, `stable@latest`, `roc update stable`, `roc channel list`. `nightly` exists today and is the only way to cross a line by a word; the way back needs one | (a) all of them. (b) ids only in 0.0.2, with one clear text for `stable` | (a): with two lines, a user on a nightly has no word to get to the newest release | 269c1 |
| RQ5 | `nightly = true` (default) and `false` with two lines: does `false` still forbid a crossing by name (R-U5)? | (a) as R-NS2, R-NS4 and R-NS5: off is releases only. (b) the switch also selects the line when on | (a) | 269b1, 269c |
| RQ6 | Q649 names the newest release for `init`, `setup` and R-SO14. When no release fits (younger than `min-release-age`, the range refuses it, the platform does not check on it, no asset for the host)? | (a) the newest allowed nightly, with a note. (b) stop, exit 10, and name the nightly. (c) `setup` (a), `init` and R-SO14 try all releases, then nightlies | (c). 0.1.0 itself is old enough from 2026-12-02 02:25 UTC; 0.1.1 will show it | 269d2 |
| RQ7 | Workspace members, or a header and `talon.toml`, with pins of two lines (`unify`, R-UP): today the nightly wins | (a) conflict: exit 10, the text names both, `roc use <id>` settles it. (b) the line of the root member. (c) the release line | (a): nothing crosses a line with no name | 269c2 |
| RQ8 | What is "named" (Q647): (i) arguments, `roc +`, `ROC_TOOLCHAIN`, `.roc-version`, header pin, `default-roc`, tool pin. (ii) also `=0.1.0` in a range, `[toolchain] roc = "=..."`. (iii) also a baseline or probe compiler that a range search chose | (a) only (i). (b) (i) and (ii). (c) all | (b): `=` names one compiler. (iii) is a choice of Talon, so registry only | 269b2 |
| RQ9 | How a named compiler is read from GitHub: the list (R-DI2 pages) or one `GET /repos/<repo>/releases/tags/<tag>`? A prerelease is not in the list of candidates (R-DI3), but Q650 D3 says it can be named | (a) by tag, always, when a full id is named: 1 request, no paging, and it finds a prerelease. (b) the list, so a prerelease cannot be installed | (a), and R-DI3 gets the sentence "a full id that the user names is read by its tag" | 269b2 |
| RQ10 | Q647-1, "not listed" | N1 not read is `direct`. N2 read to the end in this run, and no row of the tag for any target, before each filter; not read is exit 15. N3 as N2, and a tag in the kept rows or with a first-seen row of `source` `registry` is listed for ever. States S1 to S12: ID-REVIEW section 8 | N3 (N2 is the minimum for 0.0.2). Q489 is R-AP74 row 4 (Q647 says R-AP61 row 4), and it downloads nothing, so it can stay. The leak is R-RG9: RQ21 | 269b2 |
| RQ11 | A `-safe` `roc` on `PATH` prints the plain id (X11). Its facts are stored, shared and published as the plain nightly. Same class: a source build that prints `0.1.0` (F27) | (a) accept, document. (b) facts of a PATH `roc` are not shared or published unless its sha256 is the recorded one. (c) its facts get no key | (b) if cheap: the hash of the binary is not in the registry row (the row has the archive hash), so (a) for 0.0.2 and (b) later | none (doc) |
| RQ12 | A compiler first seen from GitHub that the registry lists later with another sha256 (or the reverse): R-CV6 is exit 16 for ever on this machine | (a) as R-CV6. (b) the registry value wins once, with a note | (a) | none (test only) |
| RQ13 | A direct-only compiler that is installed, later listed: is it checked against the log then? | (a) no (R-LV1 is at the download). (b) once, at the next registry read | (a) | none |
| RQ14 | A user of `direct`: which lines does the list have? Q647 to Q649 speak of a registry run. `direct` has no log and no leaf | (a) both GitHub lists, releases selectable, as today for nightlies. (b) nightlies selectable, releases only when named | (a): `init` with `direct` then gives the release too. D7: the release list is read only where it can be used | 269b1 |
| RQ15 | `0.1.0` asks for the archive hash, and the release is attested (X6). Use the attestation? | (a) no, the digest is enough. (b) later | (a) | none |
| RQ16 | Facts of a release when the registry has it: share (Q431, filter 3), hints, publish. An older Worker gives 400 for the WHOLE publish | (a) send only when `GET /v1/toolchains` of this run lists the id. (b) send by the tag form | (a): safe against each Worker version, and D-ID versions over the limit have no id | 269d3 |
| RQ17 | X9 is not known: the build-cache dir of a release (`compat-<id>`, the version, `nightly-`?). R-GC and `learn_compat` read only `compat-`, `nightly-`, `debug-` | (a) measure with a real 0.1.0 before 269b3, then a rule. (b) leave: GC never removes it, `install` prints a warning | (a): a research run with a real 0.1.0 and `--opt=dev` | 269b3, partly |
| RQ18 | The registry lists the release, and the host has no row (a target that is not complete, D-DONE) | (a) it is listed: exit as "no asset for the host", no GitHub. (b) per target: not listed | (a) | 269d1 |
| RQ19 | `roc channel add x roc-lang/nightlies` or `roc-lang/roc` (F29): a second name for an official list | (a) refuse both repos. (b) leave | (a), in a later slice | none |
| RQ20 | `tln roc list`, `--json`: the sort of 2 lines (no order between them) | (a) releases first (newest first), then nightlies. (b) by publish date, for display only | (a). TW24 proposal, settled at the review | 269c1 |
| RQ21 | R-RG9 in an automatic choice (`init`, `setup`, R-SO14, `@latest`, `update`): the built-in registry gives no answer, and today the list is the GitHub list. Q647 says automatic choices use only the registry list | (a) exit 15, text names `TALON_REGISTRY=direct`. (b) the fall back stays, nightlies only. (c) the fall back stays for both lines, with the not-in-log note | (a): Q647 says it, and (b) is a choice from a list that is not the registry's. It changes R-RG9 (Q601) for compilers only | 269b2, 269d2 |
| RQ22 | A version over the limits of D-ID (`16.0.0`, `2026.12.0`, `0.1.1024`) or a scheme that has no id | (a) named only, with the note; automatic choices stay on the last listed, no message. (b) also a message | (a) | 269b1 |
| RQ23 | Yank of a compiler (D-STOP (d)): the wire form | Y1 to Y6 of ID-REVIEW section 6 | Y2: the top member `yanked` (a list of tags, never `null`) of each page of `GET /v1/toolchains`; the client stores the set in `toolchains.json`. Yanked is "listed" | 269d1 |
| RQ24 | The client compares the `asset_name` of a release row with D-ASSET, and the age with the leaf `time` (IR-B4) | (a) name only. (b) both. (c) none | (a) for 0.0.2 | 269d1 |

## 9. Tests written (test agent, 2026-12-02)

Status of the tests: red, for review. No code was changed. The wording of the rule ids: `Q648`, `Q650 D3`, `Q650 D5 (a)`, `Q650 D6`, `Q650 D11` are used where the rule text is not written yet. Each such test says "the final rule id is not written yet".
Not pinned (open): the numeric form of the registry id and its limits (RQ22), `records.Id.compiler_id`, RQ1, RQ2, RQ8, RQ9, RQ11 to RQ18, RQ24. Not written: the L3 case `compilers/rl8-pin-forms`.

| Layer | Case | Red for (new rule) | Guards in the same case (green today) |
| --- | --- | --- | --- |
| L0 | `PublishTest` (2 expects at `R-PUB3 ... 269a1`) | 7 local ids are sent today; a release counts for the 500 limit | the 2 nightly facts stay, sorted |
| L0 | `PinTest` "0.1.5 with a later date" (order by version) | date order of 2 releases; a missing date | 0.1.10 after 0.1.9, `Same`, 2 nightlies |
| L0 | `PinTest` ">= admits" | `>=0.2.0` admits a dated 0.1.0; `>=0.1.0` refuses 0.2.0 with no date | `>=` never admits the other line, `*`, `=`, `0.1.*` |
| L0 | `PinTest` "`X.Y.Z-<pre>` is an id" | `Pin.is_id` of a prerelease, of `0.1.0+x`; `*` admits a prerelease | `0.1.0_RC1`, `v0.1.0`, `0.1`, `=0.1.0-RC2`, `^0.1`, `>=0.1.0` |
| L0 | `CompilerTest` "one line at a time" | rank 4 and rank 6 by version, `>=0.2.0` with a dated 0.1.0, `>=0.1.0` with an undated 0.2.0, the newest installed | `>=nightly`, `>=release` never cross, a prerelease is never selected, named at rank 1, 2 and 6 |
| L0 | `CompilerTest` ".roc-version and ROC_TOOLCHAIN" | prerelease is an id; `0.1.0+x` is not | `0.1.0_RC1`, `0.1`, `v0.1.0` |
| L0 | `LockedTest` "the `roc:` pin of a header" | prerelease is a pin; `0.2.0+x` is not | `0.1.0_RC1`, `v0.1.0`, `0.1`, `alpha4-rolling` |
| L0 | `NightliesTest` "a text that parses as a full version is never a prefix" | `0.1.1` with `0.1.10`, `0.1.0` with only `0.1.0-RC2`, `0.1` with `0.10.0`, `1` with `10.0.0` | the exact id wins, `0.1` with 0.1.0 and 0.1.10 is ambiguous, nightly and build prefixes |
| L0 | `MatrixTest` (3 expects at `Slice 269a3`) | run with a release dated between 2 nightlies; run `[0.1.0, 0.1.1]` in a mixed D; `[0.1.0, c4]`; hidden-release ends; `0.1.1+x`; same-day nightlies with time 0; epochs of 2 lines | run `[c1, c5]` in a nightly D, `[0.1.0, 0.1.1]` with a D of nightlies only, same-day nightlies with real times |
| L0 | `EpochsTest` (1 expect at `Slice 269a3`) | a pass on 2 nightlies gives a release a fact; a pass on 2 releases gives a nightly one; an epoch of 2 lines | 0.1.0 and 0.1.2 give 0.1.1 a fact; 2 nightlies |
| L0 | `ProbeTest` last expect | none (guard, X8) | `Probe.classify` of the real 0.1.0 output (exit 2, `0 errors and 1 warning`) is `Pass` |
| L2 | `publish/rl1-release-fact` | the body has 8 facts (a release, a prerelease, link, git, copy, user build); run 2 sends 4 local facts; the TW24 text of the facts that were not sent (`note: 2 of 8 facts ... were sent`, `warning: none of the 4 facts ... was sent`) | the 2 nightly facts |
| L2 | `proxy/rl2-bad-pin` | p1 to p4, p8: the default runs (p1 is exit 13); p6 prerelease is not an id; p10, p12 `.roc-version` (p5 and p11, the -safe ones, are frozen) | p7 installed nightly pin, p9 unreadable header (R-TF5, the default runs) |
| L2 | `proxy/rl3-bad-pin-outranked` | rank 1 and rank 2 with a prerelease | `+<nightly>` and `ROC_TOOLCHAIN` outrank a bad pin (M8), `ROC_TOOLCHAIN=0.1.0_RC1` is exit 2 |
| L2 | `roc/rl4-range-two-lines` | `>=0.2.0` runs 0.1.0; `>=0.1.0` takes the later date | none |
| L2 | `roc/rl5-prefix` | `roc remove 0.1.1` removes 0.1.10; `roc default 0.1` with 0.10.0 is ambiguous | `remove 0.1.1` with 0.1.1 and 0.1.10; `default 0.1` with 0.1.0 and 0.1.10 is ambiguous |
| L2 | `roc/rl6-safe` | FROZEN: moved to `research/slice-269a/frozen-safe/`. No active test pins acceptance or refusal of a -safe build | none |
| L2 | `registry/rl7-run-end-release` | `why json`: a bot pass on H from a run `[0.1.0, nightly]` | none |

Old tests changed: section 10. Staged blocks (functions that do not exist): `research/slice-269a/` (README.md).

## 10. Old tests that were changed

| Test | Old rule | New rule |
| --- | --- | --- |
| `PinTest` "R-NS1 R-NS7 R-CV1": 4 rows removed (a release newer than a nightly of its day, older than it, older on an earlier day, older with no time); the `with_releases` list | One order by date of both kinds | Q648: no order between the 2 lines. The same rows with the result `Apart` are staged in `research/slice-269a/PinApart.roc.txt` |
| `PinTest` comment of the `>=` rows | Q9 | Q648 (rows unchanged) |
| `CompilerTest` 3 rows of `select` ("a release of the same day is newer", "a release of an earlier day is older", "R-SO24 case 3: a release of a later day is newer") and 2 rows of `newest_installed` ("older than every nightly", "a later `published_at` wins") | one order of 2 lines | Q648. Wait for RQ1 and RQ2 (the newest of 2 lines) |
| `ManageTest` 2 rows of `next_default` ("a newer release wins over the nightlies", "an older release loses") and the `newer`, `older`, `dated` helpers | one order by date | Q648. Wait for RQ1 (R-RR1 option (d)) |
| `NightliesTest` | no row asserted the prefix of a version | new expect (B11) |
| Not changed, to check by the code agent | `roc/so1-ranks` r4 (`*` with 3 releases and nightlies installed: the chosen compiler is an input of the case `compiler=`, so it does not assert the order), `PinTest` rows `>=` (they stay) | RQ1, RQ2 |

Added in the follow-up (2026-12-02):

| Layer | Case | Red for | Guards |
| --- | --- | --- | --- |
| L0 | `CompilerTest` `Slice 269a2 (RQ1, RQ2)` | `*` and no default with both lines: releases first (an earlier or an undated release too), the newest version; the pick stays in the line of the held compiler (`default`); the held line empty gives RQ1 | same-day release, nightlies only, a prerelease and a nightly |
| L0 | `ManageTest` `Slice 269a2 (RQ1, R-RR1)` | after a removal: the line of the removed default first (a nightly removed, a release installed: a nightly); a release removed: the newest version, never by date | the last release removed gives the newest nightly; only a prerelease left gives none |
| L0 | `MatrixTest` last expect | `Matrix.real` of a run that ends at a release that D does not list gives a fact on the end only: no false fact, so no skipped probe of an older nightly (the pick of `outdated`, `why`, `upgrade` reads these facts) | a run `[c2, c4]` |
| L0 | `PinTest` and `CompilerTest` RQ22 | an over-limit X.Y.Z (major > 4095, minor > 8191, patch >= 2^25) is chosen by `*`, `>=`, the newest installed | it is an id and `=` admits it; the values inside the limits are chosen; named at rank 1, 2, 6 |
| L0 | `NightliesTest` last expect | a plain release that has only a `-safe` host asset picks it today (a fact that holds either way) | the tag of a -safe release is never the plain id; with both assets the -safe one is not picked |
| L3 | `compilers/rl8-pin-forms` | `0.1.0-RC2` pin runs; `0.2.0+x`, `v0.1.0`, `alpha4-rolling`, `0.1`, `0.1.0_RC1` are exit 19 (today the default runs, or exit 13); `roc +0.1.0-RC2` runs | `0.1.0` pin runs; `ROC_TOOLCHAIN=0.1.0` outranks a bad pin |

`outdated` and `upgrade --dry-run` as whole commands: not written. The pick shows the effect only after a probe round, and its `calls.log` cannot be predicted by hand. The facts that the pick reads are asserted at L0 (`Matrix.real`, last expect of `MatrixTest`).

### Request to the code agent: signatures that the tests need (staged, `research/slice-269a/`)

| Staged file | Signature | Reason |
| --- | --- | --- |
| `PinApart.roc.txt` | `Pin.order : { a, b, times } -> [Before, Same, After, Apart]` (`Apart` is a proposed name: any tag that no caller can read as older, same or newer), and `Pin.line : Str -> [Nightly, Stable, User(Str), Other]`, the channel of an id (user decision 2026-12-02: the id is a channel number and a payload; a prerelease is `Stable`, `0.1.0+x` is `Other`, a build of a user channel is `User(name)`). `Apart` is also the order of 2 ids of different channels (R-CH7: 2 user channels, a user channel and a nightly or a release) | B2, B4 |
| `EpochsDirectOnly.roc.txt` | `Epochs.infer` input gets `direct_only : List(Str)` (ids of releases that the registry does not list) | B7, D5 (a) |
| `BaseLockedOf.roc.txt` | `Base.locked_of : Reads, Str, Try({}, Fail) -> Try(Locked, [NoPin, BadPin(Fail)])`: `BadPin` for a header that the parser reads and whose pin is not a full id (exit 19 with file and line), `NoPin` for a header that the parser cannot read | B8 |
| `PublishSkipped.roc.txt` | `Publish.skipped : { hash, sent, stored } -> Try({ kind : [Note, Warning], text : Str }, [None])` (a proposed name), the TW24 text of `publish/rl1-release-fact` | B1 |

The `-safe` builds are frozen (the user, 2026-12-02): nothing in the 269a tests pins their acceptance or refusal (README of `research/slice-269a/`).

Old row -> new row (RQ1, RQ2 decided by the user, 2026-12-02):

| Old row (removed) | New row |
| --- | --- |
| `CompilerTest` select "a release of the same day is newer than a nightly" (old: the release) | `Slice 269a2 (RQ1, RQ2)` row 1: `*`, none held: the release |
| `CompilerTest` select "a release of an earlier day is older" (old: the nightly) | row 2: the release (the date of a release decides nothing) |
| (new, no old row) | rows 3 to 8: a release with no time; 2 releases and a nightly; the pick stays in the line of the held default (nightly, release); the held line empty; a prerelease and a nightly |
| `CompilerTest` select "R-SO24 case 3: a release of a later day is newer than a nightly" | rows 9 to 13 (rank 6): the release with a same day, earlier and no time; nightlies only; a prerelease and a nightly |
| `CompilerTest` newest "a release is older than every nightly with no times" (old: the nightly) | `newest` row 1 and 2: the release, both list orders |
| `CompilerTest` newest "a release with a later published_at wins" | `newest` rows 3 and 4: the release, with an earlier and with a later date; rows 5 and 6: 2 releases, a prerelease |
| `ManageTest` "a newer release wins over the nightlies" (old: the release) | `Slice 269a2 (RQ1, R-RR1)` row 1: a nightly was removed, so a nightly |
| `ManageTest` "an older release loses" (old: the nightly) | rows 2 and 3: the same nightly, with an older release and with a release with no time |
| (new, no old row) | rows 4 to 11: a release removed (newest version, never by date), the last release removed, the last nightly removed, a prerelease left |
| `PinTest` 4 rows of `order` (release against nightly) | staged `PinApart.roc.txt`: the result `Apart`, both directions, with and without times |

Follow-up 2026-12-02 (user decision: the compiler id is a channel number of 5 bits and a payload): the limits are major <= 4095, minor <= 8191, patch < 2^25 (`0.8192.0` is over, `0.8191.0` is in; rows changed in `PinTest` and `CompilerTest`). The staged `Pin.line` is about a channel, with rows for 2 user channels, a user channel and a nightly, and 2 builds of one user channel; one guard of the last kind is active in `PinTest` (green today). -safe stays frozen.

## 11. Disputes (code agent, 2026-12-02)

The code is in `cli/lib/` (no test, fixture or staged file was changed, TW18). These 4 tests stay red. Each one disagrees with another test or with the code of today that no rule of 269a changes.

| # | Test | What it asserts | Why it looks wrong | Code does |
| --- | --- | --- | --- | --- |
| D1 | `tests/unit/PinTest.roc:431-432`, `tests/unit/CompilerTest.roc:458` | `16.0.0` and `2026.12.0` are over the limits; `15.0.0` is inside | The comment of the same expects (PinTest:428, CompilerTest:445) and the user decision say major <= 4095. 16 and 2026 are <= 4095. The rows look like the old limit (major <= 15) | major <= 4095, minor <= 8191, patch < 2^25 (`PinOrder.over_limit`, `cli/lib/PinOrder.roc:187`). The 4096, 8192 and 2^25 rows pass |
| D2 | `tests/commands/cases/roc/rl4-range-two-lines`, run 1 (`expect/stdout:2`, `expect/stderr:1`, `expect/calls.log:1-22`) | `>=0.2.0` gives exit 13 | `given/home/.cache/roc/toolchains/0.2.0` is installed (run 2 needs it), and `>=0.2.0` admits 0.2.0 itself (`PinTest` ">=0.1.0 admits 0.1.0 itself"). The expected `calls.log` of run 1 reads `0.2.0/.talon.json` | Run 1 runs 0.2.0 (exit 0). Run 2 passes. Fix: give run 1 a home without 0.2.0 |
| D3 | `tests/commands/cases/proxy/rl2-bad-pin/expect/calls.log:169-171` (p12) | After the read of `p12/.roc-version` (`0.1.0+x`): `list_dirs toolchains`, `path_roc`, `read_files path-roc.json`, then exit 19 | A bad `.roc-version` stops in `Base.load!` (`read_version`, `cli/lib/Base.roc`), before the list of toolchains, as today for each bad text (`compilers/so2-ranks`). No 269a rule moves that check. Exit, stdout and stderr of p12 match | Stops after the `read_files` of p12 |
| D4 | `tests/scenarios/compilers/rl8-pin-forms/expect/roc.log`, `expect/tree.diff:5-12` | (a) one `version` call of the `roc` on `PATH`. (b) the `.last-use` of `0.1.0-RC2` before the one of `0.1.0` | (a) Each run selects an installed compiler, so `Base.choose!` never calls `OnPath.file!`. The `version` call comes from the build of HEAD, where `roc +0.1.0-RC2` was a missing compiler (exit 13). (b) The runner sorts the tree in C order (TW30): `0.1.0` comes before `0.1.0-RC2` | stdout, stderr and exit match. No `roc` call; `0.1.0` first |

Staged blocks: all pass on a copy in `.tmp/` (not in the repo), with one change to the copy: `EpochsDirectOnly.roc.txt` line 7 (`infer = |ids, facts, direct_only| ...`) does not compile ("two different map methods": `ids.map` gives 2 result types in one lambda). With `List.map(ids, no_asset)` and `List.map(ids, |id| iv(id, id))` it compiles and passes. The test agent fixes it when it moves the block. `PinApart.roc.txt` passes with the tag `Apart`. `Pin.line` gives `Stable` (not `Release`): the `README.md` table of `research/slice-269a/` still says `[Nightly, Release, Other]`.

## 12. Code notes (code agent)

| Item | Where | Note |
| --- | --- | --- |
| Lines and order | `PinOrder.line`, `PinOrder.order_of` (`cli/lib/PinOrder.roc:36`, `:50`); `Pin.line`, `Pin.order` (`cli/lib/Pin.roc:55`, `:95`) | `Apart` for 2 lines or channels, a prerelease, `0.1.0+x`, 2 ids of no line |
| Ids | `PinOrder.is_release` (no pre, no build), `is_stable`, `is_prerelease`, `over_limit`; `Pin.is_id` takes a prerelease and refuses a build part; `Pin.selectable` | `Pin.parse_req` is not changed: `>=0.1.0-rc1` and `=0.1.0-RC2` stay semver ranges |
| `admits` | `cli/lib/Pin.roc:80` | `*`, `>=`, a semver range: never a version over the limits; `*` and `>=` never a prerelease (`^0.1` already refuses it in `Ranges`) |
| RQ1, RQ2 | `Pin.newest` (`cli/lib/Pin.roc:104`), `Compiler.newest_installed`, rank 4 `in_range` (held line = `default`), `Manage.next_default` (held line = the removed default) | The line of the held compiler, then releases, then nightlies, then user builds |
| Callers kept as today (open: RQ1, RQ2, RQ7, 269c) | `Pin.sort_order` in `NightlyPlan`, `Fetch`, `ToolCompiler`, `Toolchain`, `Lags`, `ClosureRequest` | Across a nightly and a release: the date order of slice 022. In one line: the new order, so 2 releases are by version also there (B3) |
| B6, B6b | `Matrix.covers`, `Matrix.placed`, `Matrix.times_of` (`cli/lib/Matrix.roc:217-235`) | `published_at` 0 is no time. 2 nightlies of one day, one with no time: no order between them |
| B7 | `Epochs.infer` (`cli/lib/Epochs.roc:59`, `:124`) | Sources of the line of r only. `direct_only ?: List(Str)` (optional, so the callers of today need no change; no caller gives it yet: 269b). `Matrix.found` passes it on |
| B8 | `Locked.read_checked`, `Base.locked_of` (`cli/lib/Base.roc:223`, `:272`) | `BadPin` stops only a `Read` load (the proxy with no rank 1 or 2). `Given` (`selected!`) and `Patches` keep "no pin", as today |
| B11 | `prefix_of` (`cli/lib/Nightlies.roc:556`) | A text that `Semver.parse` reads is never a prefix. 1 or 2 numeric parts match only at a `.` |
| -safe | `read_asset` (`cli/lib/Nightlies.roc:512`) | Only: an asset that ends with `-safe.tar.gz` or `-safe.zip` is not the asset of a plain id (the active `NightliesTest` row). Nothing else |
| B1 | `Publish.facts`, `Publish.units`, `Publish.skipped`, `PublishFlow.facts!` | The R-PUB3 text only when no unit fact is stored |

TW24 texts (from the tests, not new): `note: <sent> of <stored> facts for <hash> were sent. The other <n> are on a compiler that the registry does not take: a release, a link, git or copy build, or a user channel build.` and `warning: none of the <n> facts for <hash> was sent. They are on ...`. No other new text.

No new question (TW17). Verify (capped scope, `JOBS=2`): `check` pass, `fmt` pass, `l0` 2 failures (D1 only), `l2` 847 pass, 2 fail (D2, D3), `l3` 100 pass, 1 fail (D4). No `UPDATE=1` was used. No mutation run was made.

## 13. Rulings on the disputes (test agent, 2026-12-02)

| # | Ruling | Change |
| --- | --- | --- |
| D1 | Code agent right (major <= 4095) | `16.0.0`, `2026.12.0` moved inside the limits (a year major is selectable, new row in `CompilerTest`); the over-limit rows use `4096.0.0`, `0.8192.0`, `0.0.33554432`, `4097.1.0` |
| D2 | Code agent right (0.2.0 is installed in the shared home) | Run 1 of `roc/rl4-range-two-lines` has HOME `home2` (0.1.0 and a nightly only), exit 13; run 2 keeps `home` |
| D3 | Code agent right (a bad `.roc-version` stops in `Base.load!`) | p12 `calls.log` ends after the read of `.roc-version` |
| D4 | Code agent right (no `roc` call; C order) | `expect/roc.log` removed, `tree.diff` in the order of the runner |

Staged: `EpochsDirectOnly.roc.txt` uses `List.map`; the README names the channel signature of `Pin.line`.

## 14. Answers (the user, 2026-12-02, for 269c and 269d)

Scope of tln 0.0.2 (the user): 269c, 269d1, 269d2 and 269d3 are in. 281b is not.

| Id | Answer |
| --- | --- |
| RQ3 | (a) `@latest`, `@-N`, `@+N` with no line word: the line of the held compiler or default, else RQ1. `stable@latest` and `nightly@latest` are the explicit words |
| RQ4 | (a) all words: `stable`, `stable@latest`, `roc update stable`, both lines in `roc channel list` |
| RQ6 | (c) `setup`: the newest allowed nightly with a note. `init` and R-SO14 try all releases, then nightlies |
| RQ7 | (a) pins of two lines in one workspace (or header and `talon.toml`): exit 10, the text names both, `roc use <id>` settles it |
| RQ16 | (b) NOT the recommendation: facts of a release are shared, hinted and published by the tag form `X.Y.Z` (no check that the run's `GET /v1/toolchains` lists the id) |
| RQ18 | (a) a listed release with no row for the host target is listed: exit as "no asset for the host", never GitHub |
| RQ20 | (a) `tln roc list` and `--json`: releases first (newest first), then nightlies |
| RQ24 | (b) NOT the recommendation: the client checks both the `asset_name` of a release row (D-ASSET) and its age against the leaf `time` (IR-B4) |
