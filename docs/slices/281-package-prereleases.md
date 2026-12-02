# 281 Package pre-release versions, client side

Phase: P2. Status: 281a tests (red), 2026-12-02. 281b: scope. No code.
Design question: Q662 (G-C292, decided by the user 2026-12-02). Questions of this file: Q281-1 to Q281-11 (section 9). Registry side: slice 274 (`docs/slices/272-274-index-fixes.md`, `Ingest.tag_kind`).
Evidence: `research/package-channels/EVIDENCE.md`, `research/package-channels/PROPOSAL.md`, the probe `research/slice-281/probe.roc` (section 2, rows marked RUN).

Urgent: the registry will soon serve `0.27.0-rc1` rows in the group of `0.27.0`. Today `tln add` can then write the rc URL (section 2, T5 and T6). So the slice has 2 parts. Part 281a stops all automatic choices of a pre-release, and is small. Part 281b lets a selector ask for a pre-release by semver rules.

## 1. Decided and facts

| # | Item | Value | Source |
| --- | --- | --- | --- |
| U1 | Tag `<prefix>X.Y.Z-<pre>`, `<pre>` a semver pre-release | A pre-release. Group = the group of `<prefix>X.Y.Z`. Version = `X.Y.Z-<pre>` | Q662, R-DI5, R-IK5 |
| U2 | Other text after `X.Y.Z` (`+meta`, `.4`, `_x`, `-rc1+b`, `-` alone) | Not a candidate. The registry refuses it with 422 `not-a-candidate` | Q662, R-DI3, R-PU6, Q-274-1 |
| U3 | When `tln` selects a pre-release | Only when the selector asks for it by semver rules. Never by default | Q662 |
| U4 | GitHub flag `prerelease` | Still skipped (R-DI3). The flag wins over the tag text: a flagged `-rc1` is never a candidate, also when it is named | Q662, R-DI3 |
| U5 | Registry | Indexes and serves pre-release rows now, before this slice ships. The user accepted the gap | Q662 |
| F1 | Real tags | 76 of 77 `-rc` tags have the GitHub flag, so U4 hides them. One `-rc` tag has no flag: `roc-lang/path` `3.0.0-rc1` (log index 170). 2 `alpha-N` tags with no flag have no `X.Y.Z` | EVIDENCE.md lines 17, 59, 60 |
| F2 | Published headers that pin a pre-release URL | 11 releases: `roc-pdf` pins `roc-deflate` `0.4.0-rc4`, `roc-signals` pins `roc-parser` `6.0.0-rc.3`/`-rc.5`, `weaver` pins `path` `3.0.0-rc1` | EVIDENCE.md line 70 |
| F3 | roc | Reads only the `X.Y.Z` run. The text around the run is part of its URL id. So for roc, `.../0.26.0-rc1/` and `.../0.26.0/` are 2 packages | Registry R-IK5 text, `roc:src/base/url.zig:183-203`, PROPOSAL.md 2.2 |
| F4 | roc-semver 0.2.1 | `VersionReq.matches` never admits a pre-release version (its Q6, Q12). A comparator keeps only a flag "has a pre-release", not the identifiers | `roc-semver/package/VersionReq.roc:99-104`, `Internal/Comparator.roc:7,120,193-200` |
| F5 | Worker range filter | `ClosureQuery.fits` uses `VersionReq.matches`, so a request `range` never returns a pre-release row | `worker/lib/ClosureQuery.roc:247-262` |
| F6 | Precedent for compilers | Q650 D3 (slice 269a2): `*`, `>=` and a range never admit a compiler pre-release; `=` names it. Packages follow semver rules instead (U3) | `cli/lib/Pin.roc:79-80` |

## 2. Today's behaviour

RUN = seen in `research/slice-281/probe.roc` (`roc test`, capped scope). READ = read in the code.

| # | Case | Today | How |
| --- | --- | --- | --- |
| T1 | direct, tag `0.27.0-rc1`, no flag | Candidate. Version `0.27.0` (the `-rc1` is lost). Group form `.../{v}-rc1/`, series `0.27` | RUN; `cli/lib/Ident.roc:30-46` |
| T2 | direct, tag `0.27.0-rc2` with the GitHub flag | Skipped (R-DI3). The flag wins over the tag | RUN; `cli/lib/Index.roc:153` |
| T3 | direct, tag `v0.26.0-beta.2` | Version `0.26.0`, group form `.../v{v}-beta.2/` | RUN |
| T4 | direct, tags `0.26.0+meta`, `0.26.0_x`, `0.26.0-rc1+b` | Candidates, each in its own group, version `0.26.0`. `0.26.0.4` is foreign (not a candidate) | RUN |
| T5 | `tln add acme/json` (no selector), direct. Releases `0.26.0` (Oct) and `0.27.0-rc1` (Nov, no flag) | R-DI6 takes the URL form of the newest by `published_at`: `.../{v}-rc1/`. Range `*` admits `0.27.0`. The rc URL goes in the header. The note says `acme/json also has releases in other URL forms: .../{v}/`. Same path: `tln init` platform (`Init.roc:94`), `tln tool install` (`ToolInstall.roc:166`) | RUN (`Index.new_entry`); READ `PickIndex.roc:191-197`, `PickAsk.roc:238` |
| T6 | `tln add acme/json` with a registry that serves the rc row (group `{v}`) | R-AD35: `FullName.closure_item` keeps all rows, the newest is the rc, group `{v}`. The closure query has no `range` (`join_ranges` drops `*`), so the rc row comes back. `ClosureIndex.candidates` reads the URL again with `Ident.of_url` (the row `group` and `version` are not read): result as T5. This is the urgent bug | READ `FullName.roc:113-145`, `ClosureRequest.roc:116-121`, `ClosureIndex.roc:40-66` |
| T7 | Registry, a request with a range (implied range of an entry, `^0.26`) | The worker drops pre-release rows (F5) | READ |
| T8 | `update`, `upgrade`, `outdated` of an entry in group `{v}` | The rc is in group `{v}-rc1` for `tln`, so `Index.in_group` and the `any_series` form filter never see it. Safe today | READ `PickIndex.roc:113`, `Outdated.roc:69-70` |
| T9 | `Ranges.admits` of version `0.26.0-rc1` with `^0.26.0`, `*`, `>=0.26.0-rc1`, `=0.26.0-rc1`; `^0.26.0-rc1` on `0.26.0-rc2` | All false (F4) | RUN |
| T10 | `Ranges.admits`: `^0.26.0-rc1` on `0.26.0`; `=0.26.0-rc1` on `0.26.0`; `>=0.26.0-rc1, <0.27.0` on `0.26.1` | true, false, true | RUN |
| T11 | `tln add acme/json@0.26.0-rc1` | `Selector.parse` gives `Exact("0.26.0-rc1")`, range `=0.26.0-rc1`. Direct: no candidate has the version text `0.26.0-rc1` (T1), so "no release". Registry: `closure_item` matches the row text, sends range `=0.26.0-rc1`, the worker returns no row (F5), so "no release". Naming a pre-release never works | RUN (selector); READ `Add.roc:176`, `FullName.roc:113-116` |
| T12 | `@latest` | Range `*`: as T5, T6 | READ `PickAsk.roc:114-118` |
| T13 | A header entry `.../0.26.0-rc1/<h>.tar.zst` (held pin) | Version `0.26.0`, group `{v}-rc1`, implied range `>=0.26.0, <0.27.0`. `update`: only its own group, so it stays. `upgrade`: only its own URL form, so it stays. `outdated`: wanted and latest `0.26.0`, also when the final `0.26.0` exists | READ `Vars.roc:212`, `Outdated.roc:63-78` |
| T14 | `min-release-age` | `Age.hides` by `published_at` only. An exact named version skips the age (R-C7). No pre-release rule | READ `Age.roc:31-32`, `Pick.roc` rule 3 |
| T15 | Header and lock text | The header is the lock (R-H1). The URL is written as is. The label is `acme/json@0.26.0`, and `add` prints `acme/json 0.26.0`: the `-rc1` is not shown | READ `Ident.roc:43`, `Add.roc:186-191` |
| T16 | `Index.order` (R-DI9) | Splits the text on `.` and reads each part as a number (`?? 0`). `0.26.0-rc1` ties with `0.26.0`; `0.26.0-beta.2` sorts above `0.26.0`. Not reached today (no version has a pre-release) | READ `Index.roc:240-248` |
| T17 | `Ranges.admits` with no range (`[]`) | Admits each version. `outdated` latest (`Outdated.roc:70`) uses `[]`. Not reached today | READ `Ranges.roc:31-40` |
| T18 | Closure walk, Mvs, R-C2 | Group key from `PackageUrl.group` (roc's rule), not from `Ident`. So rc and final are 2 groups for the closure, as for roc (F3) | READ `Closure.roc:176-180` |
| T19 | `tln publish` of tag `0.26.0+meta`, no flag | Goes on (`Ident.of_url` is `Ok`). The registry then answers 422. With the flag: exit 2 | READ `Publish.roc:138-142` |
| T20 | Audit ignore item `name@X.Y.Z:reason` | A pre-release version is refused (`version_ok` needs 3 digit parts) | READ `AuditCheck.roc:221-235` |

## 3. Rules that change

| Rule | Today | Change | Part |
| --- | --- | --- | --- |
| Design R-ID2, R-ID4 (4.1) | Group and label by roc's rule | Text not yet changed: Q281-1, Q281-10 | 281a |
| CLI R-DI3, R-DI5 (text changed for Q662) | Code: a tag with text after `X.Y.Z` is a candidate in its own group (T1, T4) | `Ident`: pre-release version and group (U1). `Index.candidates`, `ClosureIndex.candidates`: other text is not a candidate (U2) | 281a |
| CLI R-DI6 | Form of the newest candidate | The newest candidate that the selector admits (Q281-6) | 281a |
| CLI R-DI9 | Numeric split order (T16) | Semver precedence (`Semver.order_relative_to`): `0.26.0-beta.2` < `0.26.0-rc1` < `0.26.0` | 281a |
| Resolution R-C1, Design R-I4 | A range never admits a pre-release (F4); no range admits all (T17) | No range and `*` admit no pre-release (281a). A range admits a pre-release by semver rules (281b, Q281-2) | 281a, 281b |
| Resolution R-UP1, R-UP10, R-UP12 | Domain with no range | No pre-release in a domain with no range (Q281-5) | 281a |
| CLI R-SL3, R-AD25 | `@X.Y.Z-<pre>` parses, matches nothing (T11) | Names that pre-release, writes `=X.Y.Z-<pre>` | 281b |
| Registry R-AP74 row 3 (client) | One `range` text | A range with a pre-release comparator: Q281-4 | 281b |
| CLI R-PUB2 | Text after `X.Y.Z` goes on (T19) | Not a semver pre-release: exit 2 before the token (as the flag case) | 281a |

## 4. Smallest behaviour set

```mermaid
flowchart LR
  T["tag of a release URL"] --> K{"text after X.Y.Z"}
  K -->|none| F["final: version X.Y.Z"]
  K -->|"-pre, semver"| P["pre-release: version X.Y.Z-pre, group of X.Y.Z"]
  K -->|other| R["not a candidate"]
  P --> S{"selector admits it by semver rules?"}
  S -->|"281a: never"| N["not chosen"]
  S -->|"281b: =X.Y.Z-pre, >=X.Y.Z-pre, ^X.Y.Z-pre, implied range of a held pre"| Y["candidate"]
```

| # | Behaviour | Part |
| --- | --- | --- |
| B1 | `Ident.of_url` (or a new index view, Q281-1): tag `<prefix>X.Y.Z-<pre>` gives version `X.Y.Z-<pre>`, group form `<prefix>{v}`, label `<name>@X.Y.Z-<pre>` | 281a |
| B2 | `Index.candidates` and `ClosureIndex.candidates`: a URL whose tag has other text after `X.Y.Z` is no candidate. The classifier has the cases of the worker `Ingest.tag_kind` (Q281-11) | 281a |
| B3 | `Ranges.admits` with no range: no pre-release (fixes T17 before B1 reaches it) | 281a |
| B4 | `Index.order` by semver precedence | 281a |
| B5 | `tln add`, `@latest`, `init` platform, `tool install`: the form and the release come from candidates that the range admits, so a newer rc never wins (fixes T5, T6, T12) | 281a |
| B6 | Closure walk, Mvs and R-C2 keep roc's rule (T18). No code: a test only (Q281-1) | 281a |
| B7 | `tln publish`: other text after `X.Y.Z` is exit 2 (R-PUB2) | 281a |
| B8 | Semver opt-in: a pre-release `T-p` is admitted only when a comparator has the same `T` with a pre-release, and the full precedence fits | 281b |
| B9 | `tln add x@T-p` writes the rc URL and `=T-p`. A held `T-p` pin: `update` moves by its implied range `>=T-p, <next` (rc2 or the final of T, or a later final in the series) | 281b |

## 5. Tests (red)

| Layer | Case | Checks | Part |
| --- | --- | --- | --- |
| L0 | `tests/unit/IdentTest.roc`: `0.26.0-rc1`, `v0.26.0-beta.2`, `core-1.2.0-rc.1` give the version with the pre-release and the group without it; `0.26.0` and `0.26.0-rc1` have one group | R-DI5, R-ID2, R-ID4 | 281a |
| L0 | `tests/unit/IndexTest.roc`: change the expect at lines 67-76 (`0.26.0-rc1` now version `0.26.0-rc1`, form `.../{v}/`). Add: `+meta`, `_x`, `-rc1+b`, `-`, `-01` are no candidate; a flagged `-rc1` stays skipped | R-DI3, R-DI5 | 281a |
| L0 | `IndexTest.roc`: `Index.order` of `0.26.0`, `0.26.0-rc1`, `0.26.0-beta.2`, `0.26.1`, both strategies | R-DI9 | 281a |
| L0 | `IndexTest.roc`: `new_entry` + `newest_admitted` with range `*` over final `0.26.0` and newer `0.27.0-rc1`: form `{v}`, release `0.26.0`, no note | R-DI6, R-C1, Q662 | 281a |
| L0 | `tests/unit/ClosureindexTest.roc`: a registry row with url `.../0.27.0-rc1/<h>` gives a candidate in group `{v}` with version `0.27.0-rc1`; a row with `.../0.27.0+b/<h>` gives none | R-DI5, R-DI14, R-PU6 | 281a |
| L0 | `tests/unit/RangesTest.roc`: `admits([], "0.27.0-rc1")` and `admits(["*"], ...)` are false | R-C1, Q662 | 281a |
| L0 | `tests/unit/OutdatedTest.roc`: latest ignores a newer `0.27.0-rc1` | R-UP1, Q281-5 | 281a |
| L0 | `tests/unit/ClosureTest.roc`: header `.../0.26.0-rc1/` and a dep `.../0.26.0/` of the same repo are 2 rows (2 groups), no R-C2 raise | R-AL9, R-C2, Q281-1 | 281a |
| L0 | `tests/unit/PublishTest.roc`: tag `0.26.0+meta` is exit 2 with the text of section 7 | R-PUB2 | 281a |
| L2 | `tests/commands/cases/add/q662-add-skips-rc` (direct pages) and `q662-add-skips-rc-registry` (closure answer with the rc row): `tln add acme/json` writes the `0.26.0` URL | R-DI6, R-AD35, Q662 | 281a |
| L0 | `RangesTest.roc`: `=0.26.0-rc1` admits rc1 only; `>=0.26.0-rc1, <0.27.0` admits rc2, `0.26.0`, `0.26.3`, not `0.26.1-rc1`; `^0.26.0` admits no rc | R-C1, B8 | 281b |
| L2 | `add/q662-add-named-rc`: `tln add acme/json@0.27.0-rc1` writes the rc URL and `=0.27.0-rc1` (direct and registry) | R-SL3, R-AD25, B9 | 281b |
| L2 | `update/q662-held-rc-moves`: header `0.26.0-rc1`, releases `0.26.0-rc2`, `0.26.0`: `tln update` writes `0.26.0` | R-I4, R-UP10, B9 | 281b |

## 6. Mutation targets

| # | Mutation | The test that must fail |
| --- | --- | --- |
| M1 | `Ident`: keep `-<pre>` in the group form (today) | IdentTest, IndexTest group |
| M2 | `Ident`: version without the pre-release (today) | L2 `q662-add-skips-rc` (writes the rc) |
| M3 | `Ranges.admits`: no range admits a pre-release (today) | RangesTest, OutdatedTest |
| M4 | `Index.order`: numeric split in place of semver precedence (today) | IndexTest order |
| M5 | Classifier accepts `+meta` or `-rc1+b` | IndexTest, ClosureindexTest |
| M6 | `Closure.key_of` takes the `Ident` group | ClosureTest 2 groups |
| M7 | `Index.candidates` ignores the GitHub flag for a semver pre-release tag | IndexTest flagged rc |
| M8 (281b) | A pre-release of another `X.Y.Z` passes (`>=0.26.0-rc1` admits `0.26.1-rc1`) | RangesTest 281b |

## 7. Output (proposed, R-OUT2, TW24)

| Case | Text |
| --- | --- |
| `tln add` and only pre-releases are left (281a, no selector or a range) | `acme/json has no release that the range '<range>' admits. Pre-releases are not chosen unless named: <v1>, <v2> (newest first, at most 3). Name one: tln add acme/json@<v1>` (in 281a, without the last sentence until 281b) |
| `add` / `install` / `outdated` lines of a pre-release | the version text with its pre-release: `acme/json 0.27.0-rc1` |
| `tln publish` of other text after `X.Y.Z` | `the release <tag> of <owner>/<repo> has the text '<rest>' after its version. Only a semver pre-release (-rc1, -beta.2) can follow X.Y.Z.` |
| `--json` `data` version fields | The version text with its pre-release (no new field) |

## 8. Out of scope

| Item | Why |
| --- | --- |
| Audit ignore items with a pre-release version (T20, R-AU9) | Not urgent. Later slice |
| `roc bump` baseline for a pre-release publish (R-PU39, `PublishCheck`): `--expect X.Y.Z-<pre>` to roc | roc reads only `X.Y.Z` (F3). Needs a question of its own |
| Worker range filter and `key_bounds` with a pre-release comparator (F5) | Registry slice; see Q281-4 |
| The compiler pre-release rules (Q650 D3) | Different rule, not changed (F6) |
| `tln` self-update tags (`TalonUpdate`) | Not a package |

## 9. Questions (stop until answered)

| Id | Question | Options | Recommendation |
| --- | --- | --- | --- |
| Q281-1 | Q662 puts `0.26.0-rc1` in the group of `0.26.0`. roc sees 2 packages (F3). Which group does the closure walk (Mvs, R-C2, R-AL9) use? | (a) The closure keeps roc's rule (T18: `Closure.key_of` already reads `PackageUrl`). The Q662 group is for the index, the domain and the output only. (b) The closure uses the Q662 group too: a held `0.26.0-rc1` and a dep on `0.26.0` then give an R-C2 raise that roc does not see | (a). No code, the closure stays what roc builds (Pick rule "the closure that roc builds"). B6 adds a test |
| Q281-2 | Where does the semver pre-release rule (B8) live? | (a) roc-semver 0.3.0: a comparator keeps its pre-release identifiers, `matches` admits `T-p` only when a comparator has the same `T` with a pre-release and the precedence fits (cargo and node-semver rule). `tln` (and later the worker) bump the URL (R-GP rules). (b) A Talon wrapper in `Ranges.admits` and `packages/resolve/Domain.roc` that reads the range text again. (c) No opt-in now | (a) in part 281b. 281a needs no roc-semver change, because 0.2.1 already refuses every pre-release (F4) |
| Q281-3 | After 281a and before 281b: a direct header entry that holds a pre-release (`0.26.0-rc1`). `tln update` frees it, and its implied range `>=0.26.0-rc1, <0.27.0` then admits no pre-release (F4), also not the header value (R-C1 is hard over R-C9) | (a) Accept: it moves to a final of the series, and with no final it stops with exit 10 (no tuple). (b) 281a keeps the header value in its own domain when its version is a pre-release. (c) Ship 281a and 281b together | (a). Q662 says "never by default", only one unflagged rc tag exists (F1), and `install` holds the entry (no range check). 281b gives the semver result |
| Q281-4 | 281b: the closure query `range` of a variable whose range has a pre-release comparator. Today's worker returns no pre-release row for it (F5) | (a) `tln` leaves `range` out of that group item (the answer has all rows of the group; `tln` filters). (b) The worker bumps roc-semver 0.3.0 and `tln` sends the range. Older workers then answer nothing | (a) for 281b. (b) later, in a registry slice |
| Q281-5 | Domains with no range: `tln upgrade` (R-UP1) and the `latest` column of `outdated`. Are pre-releases in them? | (a) No pre-release (as `*`). A held pre-release header value stays by R-C9. (b) When the header value is `T-p`, pre-releases of the same `T` are in (cargo `outdated` rule) | (a). Same as "no range" in B3, and simple |
| Q281-6 | R-DI6: which candidates choose the URL form of a new entry (`add`, `init --platform`, `tool install`)? | (a) The newest candidate that the selector admits. (b) The newest of all (today) | (a). With (b) a newer rc in another prefix form gives a form with no admitted release, and `add` fails |
| Q281-7 | A header value or a dep URL with other text after `X.Y.Z` (`.../0.26.0+meta/`), for example in an old header | (a) Not a candidate, but `Ident` still reads it with roc's rule: held, its own group (today). (b) Foreign (R-H4): listed, never changed | (a). R-DI5 is a candidate rule; roc reads such URLs |
| Q281-8 | `tln add acme/json@0.26.0-rc1` in 281a (before the opt-in) | (a) "No release" as today, with the section 7 text. (b) A text that says that naming a pre-release needs a later `tln` | (a) |
| Q281-9 | Is the rc that the user names subject to `min-release-age`? | (a) No: a named exact version skips the age (R-C7, as for a final). (b) Yes | (a). No rule changes |
| Q281-10 | Design 4.1 R-ID2 and R-ID4 still say "roc rule" only, and CLI R-DI5 says the Q662 group (TW17: the design says two things) | The lead changes R-ID2 (group: a semver pre-release after the run is not in the group, for the index) and R-ID4 (the label has the pre-release), with the answer of Q281-1 | A design edit, not a choice of this slice |
| Q281-11 | One classifier of the tag for the worker and `tln`? | (a) A shared function in `packages/records` (both nightlies). (b) A `tln` copy in `Ident` with the same case table as TT-274-1 and TT-274-2 | (b) now: the worker code (`Ingest.tag_kind`) is not committed yet. (a) later |

## 10. Size

| Part | Code | Tests | Notes |
| --- | --- | --- | --- |
| 281a | About 70 lines: classifier and `Ident` (35), `Index` filter and order (15), `ClosureIndex` (5), `Ranges` (5), `Publish` (5), R-DI6 form (5) | About 9 L0 groups (one expect changed: `IndexTest.roc:67-76`), 2 L2 cases | One review. No roc-semver release. TW19 fits |
| 281b | About 30 lines in `tln` (selector path, Q281-4) plus roc-semver 0.3.0 (comparator with identifiers, `matches`, about 60 lines and its tests) | 1 L0 group, 2 L2 cases | Needs a roc-semver release first (R-GP rules) |

## Tests written (281a, red, 2026-12-02)

The user accepted Q281-1 to Q281-11 (the recommendations), 2026-12-02. "Red" = fails now for the reason in the last column. "Guard" = green now, red under the mutation (section 6). The opt-in (`=T-p`, `>=T-p`) is 281b and is not tested as active.

| Layer | Test (file:line of the comment) | Rule ids | State now | Why red / what it guards |
| --- | --- | --- | --- | --- |
| L0 | `tests/unit/IdentTest.roc:248` | R-ID2, R-ID4, R-DI5, Q662 (B1, M1) | Red | Version `0.26.0-rc1`, label `acme/json@0.26.0-rc1`, group `{v}` (also `v{v}`, `core-{v}`); `0.26.0` and `0.26.0-rc1` are one group. Today: version `0.26.0`, form `{v}-rc1` |
| L0 | `tests/unit/IdentTest.roc:275` | R-ID2, R-ID4, R-H4, Q281-7 (a) | Guard | `+meta`, `_x`, `-rc1+b`, `-01`, `-` are read with the roc rule (version `X.Y.Z`, text in the group), not foreign |
| L0 | `tests/unit/IndexTest.roc:53` (changed row, line 78) | R-DI3, R-DI5 | Red | The old row `0.26.0-rc1` -> version `0.26.0`, form `{v}-rc1` is now version `0.26.0-rc1`, form `{v}` (the only old expect that asserted the old rule) |
| L0 | `tests/unit/IndexTest.roc:314` | R-DI3, R-DI5, R-ID2, R-ID4, Q662, Q281-11 (B2, M5, M7) | Red | Unflagged `0.27.0-rc1` and `v0.26.0-beta.2` are candidates in the group of the final; flagged `-rc2` skipped; `+meta`, `_x`, `-rc1+b`, `-`, `-01`, `.4` no candidate, no warning |
| L0 | `tests/unit/IndexTest.roc:347` | R-DI9 (B4, M4) | Red | Semver order: `0.26.1 > 0.26.0 > -rc1 > -rc.10 > -rc.2 > -beta.2 > 0.25.9`, both strategies (checked against roc-semver 0.2.1: `research/slice-281a/order_probe.roc`) |
| L0 | `tests/unit/IndexTest.roc:362` | R-DI6, R-DI7, R-C1, R-AD25, Q281-6 (B5, T5, M2) | Red | Final `0.26.0` and newer `0.27.0-rc1`: form `{v}`, no note; `newest_admitted` with `*` is `0.26.0`; `^0.27`, `=0.27.0-rc1` admit nothing |
| L0 | `tests/unit/RangesTest.roc:87` | R-C1, R-I4, R-UP1, Q281-5 (B3, M3) | Red | `admits([], "0.27.0-rc1")` is false (today true); `*` and a range admit no rc |
| L0 | `tests/unit/ClosureindexTest.roc:206` | R-DI5, R-DI14, R-AP49, R-PU6 (B2, T6, M5) | Red | A registry row `1.2.0-rc1` (group `{v}`) is a candidate with version `1.2.0-rc1` in `{v}`; a `1.2.0+b` row is none |
| L0 | `tests/unit/OutdatedTest.roc:197` | R-UP1, R-UP10, R-UP12, Q281-5 (B3, M3) | Guard | `latest` of `0.26.0` ignores a newer `0.27.0-rc1` |
| L0 | `tests/unit/OutdatedTest.roc:205` | R-UP10, R-UP12, R-I4, R-C9, Q281-3, Q281-5 | Red | Header `0.26.0-rc1`: wanted and latest `0.26.1`. Today `("0.26.0", "0.27.0", new series)`: outdated offers the rc |
| L0 | `tests/unit/ClosureTest.roc:350` | R-C2, R-AL9, R-CM9, R-ID2, Q281-1 (a) (B6, M6) | Guard | Header `json 0.26.0-rc1`, a dep names `json 0.26.0`: 2 rows (roc's 2 groups), no raise, no R-C2 failure, no clash |
| L0 | `tests/unit/ClosureTest.roc:366` | R-ID2, R-ID4, R-CM9, Q281-1 (a) (B1) | Red | The rows of that walk show version `0.26.0-rc1`, form `{v}` |
| L0 | `tests/unit/PublishTest.roc:443` | R-PUB2, R-DI3, R-DI5, R-PU6 (B7, T19) | Red | `+meta`, `_x`, `-rc1+b`, `-`, `-01`: exit 2 with the section 7 text; unflagged `0.26.0-rc1` goes on |
| L0 | `tests/unit/AddTest.roc:348` | R-SL12, R-AD25, R-C1, R-EC2, Q281-8 (a) | Red | `Add.no_release` gives the section 7 text (no selector, `latest`, a named rc), exit 2 |
| L0 | `tests/unit/PickTest.roc:277` | R-UP1, R-UP2, R-C1, Q281-5 (a) (B3, M3) | Red | `Pick.newest` (upgrade) gives `0.26.0`, not the newer rc |
| L0 | `tests/unit/PickTest.roc:287` | R-C1, R-C9, R-I4, R-UP10, R-PH10, R-EC10, Q281-3 (a) | Red | Freed `0.26.0-rc1` with range `>=0.26.0-rc1, <0.27.0`: moves to `0.26.0`; with no final: exit 10, `no tuple works: json has no release that satisfies >=0.26.0-rc1, <0.27.0 (1 releases, 1 outside the ranges, 0 too new)` |
| L2 | `tests/commands/cases/add/q662-add-skips-rc` | R-DI6, R-DI3, R-DI5, R-C1, R-AD25, Q281-6 (T5, M2) | Red | Direct: writes `acme/json 0.26.0`; today downloads the rc URL (exit 15 in the fake) |
| L2 | `tests/commands/cases/add/q662-add-skips-rc-registry` | R-AD35, R-DI6, R-DI14, R-AP49, R-C1 (T6) | Red | Registry serves a `1.2.0-rc1` row in `{v}`: `+ known: acme/known 1.1.0`; today `1.2.0` (the rc) |
| L2 | `tests/commands/cases/add/q662-add-named-rc-none` | R-SL3, R-SL12, R-AD25, R-EC2, Q281-8 (a) | Red | `add acme/json@0.27.0-rc1`: exit 2, `acme/json has no release that the range '=0.27.0-rc1' admits. Pre-releases are not chosen unless named: 0.27.0-rc1.` |
| L2 | `tests/commands/cases/update/q662-held-rc-moves` | R-I4, R-C1, R-C9, R-UP10, Q281-3 (a) | Red | Header `0.26.0-rc1`: `~ json: acme/json 0.26.0-rc1 -> 0.26.1`; today `nothing to change` |

Staged (need a new or changed signature, so they cannot compile now; move them in when the stub exists, text unchanged):

| File | Signature | Test |
| --- | --- | --- |
| `research/slice-281a/IdentTagKind.roc.txt` | `Ident.tag_kind : Str -> [Final, PreRelease(Str), Refused]` (new; tln copy of `Ingest.tag_kind`, Q281-11 (b)) | The TT-274-1 table, plus `0.26.0-01` Refused (B2, M5) |
| `research/slice-281a/IndexNewEntryRange.roc.txt` | `Index.new_entry : { name, list, range : Str } -> ...` (changed: `range`; Q281-6 (a)); no admitted candidate: `Err(NoCandidate)` | A newer `v0.27.0-rc1` in another prefix form does not give the form; `=0.25.0` gives `v{v}`; `^5` gives `Err(NoCandidate)`. On the move, the 2 `new_entry` calls of IndexTest.roc get `range: "*"` |

How the L2 expected files were made: UPDATE=1 on the same case with no rc (or the rc replaced by a final with the same hash), files read, then the rc added by hand (fx/http, the kept page in tree.diff, the stdout line, or the stderr text). No expected file has a `/home/` or `/tmp` path.

Run 2026-12-02 (capped scopes): `scripts/test.sh l0 fmt`: 13 red expects, all in the table above, all others pass; fmt pass. The 4 new L2 cases fail as described; selftest passes.

Questions of the test agent (for the review, TW17 and TW24):

| Id | Question | What the tests do |
| --- | --- | --- |
| Q281-12 | Section 7 text for a named pre-release (Q281-8 (a)): "Pre-releases are not chosen unless named: 0.27.0-rc1" reads wrong when the user named it. Keep, or a 281a text such as "A pre-release cannot be named yet"? | The text of section 7 as written |
| Q281-13 | `Add.no_release` with a mix of finals and pre-releases and a selector that is not a pre-release (`@9.9.9`, `@^5`): old text with close versions, or the section 7 text? Are pre-releases in "Close versions"? | Not tested. Only: no selector or `latest` with only pre-releases, and an exact pre-release |
| Q281-14 | `Index.new_entry` note: does it name a URL form that has only pre-releases? | Not asserted (the staged Q281-6 test checks the form and the list only) |

## Disputes (from the code agent)

## Disputes (code agent 281a)

None.

## Code (281a, code agent, 2026-12-02)

| File:line | Change | Rule |
| --- | --- | --- |
| `cli/lib/Ident.roc:38-53` | `of_url`: a semver pre-release after the run goes into the version (`X.Y.Z-<pre>`) and out of the group form. Other text stays in the group (roc rule) | R-ID2, R-ID4, R-DI5, Q281-7 (a) |
| `cli/lib/Ident.roc:55-84` (`tag_kind` 59, `url_kind` 67, `tag_rest` 77) | New: `tag_kind` (the tln copy of `Ingest.tag_kind`), `url_kind` (the kind of the run text of a URL), `tag_rest` (the text after the run of a tag) | B2, Q281-11 (b) |
| `cli/lib/Ident.roc:128-152` | Private `form_kind`, `suffix_kind` (the one classifier) | B2 |
| `cli/lib/Index.roc:153` | `candidates`: a `Refused` tag is no candidate, no warning | R-DI5, B2 |
| `cli/lib/Index.roc:69-80` | `new_entry` takes `range`: the form of the newest candidate that the range admits; none: `Err(NoCandidate)` | R-DI6, Q281-6 (a), B5 |
| `cli/lib/Index.roc:102-109, 241-247` | `order`: semver precedence (`Semver.order_relative_to`) | R-DI9, B4 |
| `cli/lib/ClosureIndex.roc:50` | `candidates`: a row whose URL is `Refused` is no candidate | R-DI5, R-PU6, B2 |
| `cli/lib/Ranges.roc:31` | `admits`: a pre-release is never admitted, also by the empty list | R-C1, Q281-5 (a), B3 |
| `cli/lib/Publish.roc:154-157` | `asset`: a `Refused` tag is exit 2 with the section 7 text | R-PUB2, B7 |
| `cli/lib/Add.roc:142-163, 330-336` | `no_release`: the section 7 text (see TW24 below) | Q281-8 (a) |
| `cli/lib/FullName.roc:115-118` | `closure_item`: no selector, `latest` and an exact version keep no pre-release row (so the closure item never takes the group of a newer rc) | R-AD35, T6, Q281-6 (a), Q281-8 (a) |
| `cli/lib/PickIndex.roc:140, 191` | `new_entry` gets the range of the want and of the new name | R-DI6, B5 |
| `cli/lib/Init.roc:94-96, 114-115` | `start`: no pre-release, range `*`. `named`: range `=<version>` (a named pre-release is `NoVersion`) | R-IN9, B5, Q281-8 (a) |
| `cli/lib/ToolInstall.roc:142-146, 167` | `pick`: no selector, `latest` and an exact version keep no pre-release; range `*` for `new_entry` | R-PT4, B5, Q281-8 (a) |

Staged blocks: the code has `Ident.tag_kind` and the new `Index.new_entry` signature (real code, not a stub). The test agent moves the 2 blocks of `research/slice-281a/` in. Until then `tests/unit/l0-5.roc` (IndexTest) does not compile: the `new_entry` calls at `tests/unit/IndexTest.roc:186-210` (7 records of the R-DI6 expect, called at line 212) and `:370` need `range: "*"`. Checked on a copy in `.tmp/v281/` (blocks moved in, `range: "*"` added): all 108 expects of the 9 changed files pass.

TW24 (output texts, proposals for the review):

| Case | Text | Note |
| --- | --- | --- |
| `Add.no_release` when pre-releases are left | `<name> has no release that the range '<range>' admits. Pre-releases are not chosen unless named: <v1>, <v2>, <v3>.` | As section 7 and the tests (Q281-12 open) |
| When that text is used (Q281-13, open) | The candidates have a pre-release, and the selector is none, `latest`, an exact pre-release, or a range with no final candidate. Else the old text with close versions (close versions can include a pre-release) | Proposal |
| `tln publish` of a `Refused` tag | `the release <tag> of <owner>/<repo> has the text '<rest>' after its version. Only a semver pre-release (-rc1, -beta.2) can follow X.Y.Z.` | Section 7 |
| `Index.new_entry` note (Q281-14, open) | The note names each other URL form of `list`, also a form with only pre-releases (unchanged) | Proposal |
| `tln tool install x@<pre>`, `tln init --platform x@<pre>` | The old texts `<name> has no release <v>` (no new text) | Q281-8 (a) applied to these 2 commands: for the review |

## Verify results

Code agent 281a, 2026-12-02, capped scopes:

| Run | Result |
| --- | --- |
| Copy of the 9 changed unit files with the staged blocks moved in (`.tmp/v281/d.roc`) | 108 passed |
| `tests/commands/run.sh q662` (the 4 L2 cases) | 4 passed |
| `JOBS=2 scripts/test.sh check fmt l0 l2` | check, fmt, l2 pass. l0: l0-5 does not compile (IndexTest `new_entry` without `range`, see above); the other 8 drivers pass |
| `JOBS=1 scripts/test.sh l3` | pass |
