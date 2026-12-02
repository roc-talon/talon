# 279 Hash text and prefixed bundle names, client side

Phase: P2. Status: 279a tests (red), 2026-12-02 (section 9a). 279b: scope.
Design question: Q658 (G-C288), parts 1 to 3 and the prefix grammar. Questions of this file: Q279-1 to Q279-11 (section 8; the lead gives the Q numbers). Registry side: slice 273a, 273b (`docs/slices/272-274-index-fixes.md`).
Evidence: `research/zero-hash/RESULT.md` (marks RUN, SOURCE, READ, GUESS), `research/index-missing/RESULT.md`, `docs/slices/272-274-index-fixes.md` section 273, `research/slice-273a/gen_vectors.py` (vectors). Code lines are at `de8b5dab` plus the working tree of 2026-12-02.

Marks in this file: READ = read in the code here. RUN = from a run in the evidence files. GUESS = not checked.

## 1. Decided (the user, 2026-12-02) and facts

| # | Item | Value | Source |
| --- | --- | --- | --- |
| U1 | Hash text | Only the text of `roc bundle`: base58 of the 32-byte number, no leading `1`. Hash 0 is `1` | Q658 (1) |
| U2 | Padded text (`13vAU...`) | Refused, with a clear text | Q658 (1) |
| U3 | Length | At least 32 characters, checked BEFORE `decode_hash` (it does not check it). No other length rule (2 zero bytes: 41 characters) | Q658 (3) |
| U4 | Library | roc-base58 0.2.0, `Base58.encode_hash`, `Base58.decode_hash`, by release URL only (R-GP1 to R-GP7) | Q658 (2), R-PK3 |
| U5 | Prefix | Part of the identity. Group = `.../releases/download/{v}/<prefix>`. Bare and prefixed assets of one release are separate packages | Q658 part 2, R-ID2, R-DI4 |
| U6 | `roc-` | Kept in the identity. `tln` drops a leading `roc-` only in displayed names | Q658 part 2, R-DI5 |
| U7 | Prefix grammar (decided 2026-12-02, "as roc accepts") | The hash is the trailing run of base58 characters of the file name before `.tar.zst`. The prefix is the whole text before it: empty, or its last character is not base58 (`engine-`, `roc_x_`, `a.b.`, `-`). `zz<H>.tar.zst` has no prefix, its hash text is `zz<H>` | Q658, R-DI4 (working tree) |
| F1 | roc cache dir | `packages/<hash text>`, never with the prefix | RESULT 4, RUN |
| F2 | `roc unbundle <prefix><H>.tar.zst` | Refused, `Invalid filename format`. It also leaves an empty dir `<stem>/` | RESULT 4, 2, RUN |
| F3 | roc conflict key | Group (with prefix) + version, compares the hash TEXT. A bare and a prefixed asset of one release in one closure: no conflict, two groups | RESULT 2, 4, RUN |
| F4 | Real data | 53 of 446 GitHub assets have a prefix, all `[a-z0-9-]` ending in `-`. 1 zero-byte asset in the 50 indexed repositories (`kai machine-2i4a...`, prefixed AND zero byte), 1 outside (`rocsat 3vAU...`). 0 padded names | RESULT 6, RUN |
| F5 | roc-base58 0.2.0 | Release `.../roc-base58/releases/download/0.2.0/Et5PLHREoFdP2utHnW6UKQUo9F1bfcNZKj6AeP5wTAGP.tar.zst`. Its CI and release run `nightly-2026-11-13-03dce41` (the CLI compiler, `scripts/env.sh:6`). The Worker (`nightly-2026-11-27-f79ae91`) already pins it in 4 files (working tree) | `roc-base58/.github/workflows/*.yml`, READ |
| F6 | roc-app-header 0.1.1 | `PackageUrl.hash` is the WHOLE stem of the last segment (`engine-<H>`); `url_form` and `group` stop before the last segment, so they have NO prefix (`roc-app-header/package/PackageUrl.roc:93-96`, `:101`). `Mvs.select` groups by that form | READ |

## 2. Where the CLI handles a hash text or a bundle name (re-checked at the current code)

| # | Place | Today | Fault | Part |
| --- | --- | --- | --- | --- |
| C1 | `cli/lib/main.roc:276` | `base58` pinned to roc-base58 0.1.0 | no `encode_hash`, `decode_hash` | a |
| C2 | `cli/lib/Index.roc:230-231` `is_package_name` (direct mode `read_assets` `:161-189`, `tln publish` through `assets_of` `:63-64`, `Publish.roc:144`) | `Base58.decode(stem)` must give 32 bytes | drops a zero-byte asset (`3vAU`), takes a padded one, drops every prefixed asset | a, b |
| C3 | `cli/lib/Index.roc:205-228` `package_assets` | `hash = name.drop_suffix(".tar.zst")` | keeps the prefix in `hash` | b |
| C4 | `cli/lib/Index.roc:161-189` `read_assets` | one package asset per release, 2 or more: no candidate + warning | R-DI4 now allows one per prefix and one bare | b |
| C5 | `cli/lib/Ident.roc:30-45` `of_url` | `hash = PackageUrl.hash()`, check only `safe_part`; `group = PackageUrl.group()` | hash keeps the prefix; group has no prefix; padded and short hashes are accepted | a, b |
| C6 | `cli/lib/Ident.roc:63-67` `github_name` | needs the form to end with `/` | a form with a prefix (`.../{v}/engine-`) gives `NoName` once the prefix moves into the form | b |
| C7 | `cli/lib/Fetch.roc:36-51` `plan` | temp `packages/<ident.hash>.<hex>.tmp`, archive `<temp>/<ident.hash>.tar.zst`, `roc unbundle` | with the prefix in `ident.hash`: roc refuses the file name (F2), and the dir is not roc's dir (F1) | b (fixed by C5) |
| C8 | `Roots.roc:80` `Package(hash)`, `PackageDeps(hash)` | `packages/<hash>`, `packages/<hash>.deps.json` | as C7 | b (fixed by C5) |
| C9 | Readers of `packages/<hash>/main.roc`: `Gather.roc:96`, `PathCmd.roc:44`, `Init.roc:261`, `ToolFlow.roc:391`, `:406`, `ToolTry.roc:67`, `ProbeBundle.roc:29`, `ProbeSmokeFlow.roc:96`, `PatchApply.roc:81` (`copy_tree!` of `packages/<new hash>`) | the dir of `Ident.hash` | as C7 | b (fixed by C5) |
| C10 | `cli/lib/Gc.roc:215` `protected` (R-GC2, R-GC4) | keep set = `ident.hash` of each edge | keeps `engine-<H>`; roc's `packages/<H>` is not kept (READ; removal GUESS) | b (fixed by C5) |
| C11 | Text compares: `Closure.roc:312`, `ClosureIndex.roc:55`, `:79`, `:114`, `:131`, `AuditCheck.roc:136`, `:138`, `:154`, `AuditResolve.roc:152`, `Evidence.roc:55`, `:71`, `:156`, `EvidenceFlow.roc:58`, `:72`, `:73`, `:155`, `BuildSkip.roc:82`, `Index.roc:236` (R-DI15) | `==` on the hash text | a prefixed hash never equals the registry hash `<H>` | b (fixed by C5) |
| C12 | `cli/lib/Closure.roc:191`, `:200`, `:312` | `PackageUrl.parse` directly, then `Mvs.select` (`:93`) | Mvs sees bare and prefixed URLs of one release as ONE group: two hashes give `ContentConflict`, where roc passes (F3). Example: the roc-signals 0.8.0 platform (bare) has the dep `engine-<H'>` of the same version. And a padded URL is a `Release` here but would be foreign in `Ident` | a, b |
| C13 | `cli/lib/Fetch.roc:187` `name_of` (no GitHub name) | form with `{v}` replaced, `drop_suffix("/")` | with a prefix the shown text ends in `engine-` | b |
| C14 | `Publish.roc:100-150` `asset` (R-PUB2) | 2 or more package assets: stop, exit 2 | R-DI4 now allows one per prefix | b |
| C15 | `tools.json` `build.hashes` (`ToolsJson.roc:19`, R-T4), `XCache` digest, `compat.db` rows (hash column) | hash text of `Ident.hash` | old rows of a prefixed entry carry `engine-<H>` (section 6) | b |
| C16 | `Registry.roc:116` (`/v1/artifacts/<hash>`) | the text of the URL | with C5 it sends `<H>`; with a padded entry: no call (foreign) | a, b |

Each module that reads a release URL goes through `Ident.of_url` (55 modules, READ: `grep -l Ident.of_url cli/lib`), except `Closure.roc` (C12). So C5 and C12 are the two fix points; C7 to C11 and C16 follow from C5.

## 3. Rules that change (design text by TalonRegistry; checked in the working tree)

| Rule | Today (code) | Change | Part |
| --- | --- | --- | --- |
| R-PK3 | 0.1.0, `decode`, `encode` | 0.2.0, `decode_hash`, `encode_hash` for each hash | a |
| R-ID5, Design 8 table row `hash` (`DESIGN.md:599`) | hash = stem; only "safe path part" | hash = trailing base58 run; must be the roc text, at least 32 characters; else the URL is foreign (R-H4) | a (rule), b (split) |
| R-DI4 | one asset `<hash>.tar.zst` | one asset for each prefix and one bare; the hash rule of R-ID5 | a (hash), b (prefix) |
| R-DI5 | group from the URL with no file name | group form ends with the prefix | b |
| R-ID2 | as R-DI5 | as R-DI5 | b |
| R-ID3, R-ID4 (name, label) | `owner/repo`, `owner/repo@v` | not changed by Q658. Bare and prefixed packages of one repo then have one name and one label: see Q279-5, Q279-6 | b |
| R-AD8 (default alias) | repo name minus `roc-` | silent for a prefix: Q279-7 | b |
| R-PUB2 | "2 or more such assets" stops | conflicts with R-DI4: Q279-8 | b |
| R-DI6 (new entry) | URL form of the newest candidate by `published_at` | the packages of one release tie: Q279-4 | b |
| R-SE18 | hash must be a safe part | the prefix never enters a path (section 5) | b |

Design text gaps to send to TalonRegistry (not questions, the text only): R-DI5 still writes the candidate URL as `.../<tag>/<hash>.tar.zst` (no `<prefix>`); R-PUB2 still says "2 or more such assets" stop.

## 4. Scope by area

### 4.1 Slice 279a: hash text (no prefix logic)

| # | Area | Change | Rules |
| --- | --- | --- | --- |
| A1 | Pin | `cli/lib/main.roc:276`: roc-base58 0.1.0 to 0.2.0 (U4 URL). No other CLI file pins it (READ: only `cli/lib/main.roc`; tests import `lib`). Check: `scripts/test.sh l0 l2 l3` on `nightly-2026-11-13-03dce41` builds | R-PK3, R-GP1 |
| A2 | One hash rule | New pure `Ident.hash_text : Str -> Try(Str, [Short, Padded(Str), NotHash])`: under 32 characters is `Short` (before any decode); `decode_hash` Ok is the hash; `NotCanonical` is `Padded(<encode_hash of the bytes>)`; else `NotHash`. All 3 refusals make the URL foreign | R-ID5, R-PK3, Q658 (3) |
| A3 | `Ident.of_url` | uses A2 on `PackageUrl.hash()`. Under 279a alone, a prefixed URL (`engine-<H>`) fails A2 (`-` is no base58 character) and is foreign until 279b (Q279-3) | R-ID5, R-H4 |
| A4 | Direct mode, publish | `is_package_name` uses A2 (on the stem until 279b). A zero-byte asset (`3vAU`) is a package; a padded or short stem is not (`docs.tar.zst` is not) | R-DI4, R-PUB2 |
| A5 | Closure | `Closure.roc:191` takes `Release` only when `Ident.of_url` is Ok, so a padded entry is `Foreign` in Mvs too | R-H4 |
| A6 | Refuse texts | Typed URL (`probe --smoke <url>`, R-PB10; any other command that takes a release URL as an operand; `[tools]` url) with a padded hash: P1. Header entry with a padded hash: foreign, one warning P2 (Q279-2). Short hash: the old texts (`<url> is not a package release URL`, `tools.<key>.url: ...`) | TW24, R-OUT2 |
| A7 | Registry rows | A row with a padded or short `hash`/`url` is not a candidate (`ClosureIndex.roc:52` `Ident.of_url` Err, rule 3 of its doc). No new text | R-AP28 |

### 4.2 Slice 279b: prefixed bundle names

| # | Area | Change | Rules |
| --- | --- | --- | --- |
| B1 | URL split | `PackageUrl` gives the hash as the trailing base58 run, a `prefix`, and a form that ends with the prefix; `Mvs` then groups by it. Where: Q279-1 (recommended: roc-app-header 0.2.0, its own slice in its own repo, used by the CLI and the Worker 273b) | R-ID2, R-ID5, R-DI5, R-PK5 |
| B2 | `Ident` | `hash` = `<H>` (no prefix), `group.form` ends with the prefix, new field `prefix : Str` (empty for bare). `github_name` accepts `.../download/<tag>/<prefix>` (C6) | R-ID2, R-ID3, R-ID5 |
| B3 | Cache dir and unbundle name | Follow B2 with no new code: temp `packages/<H>.<hex>.tmp`, download the prefixed URL to `<temp>/<H>.tar.zst` (the rename), `roc unbundle <H>.tar.zst`, dir `packages/<H>` = roc's dir (F1). Two prefixes of one hash share one dir, as in roc (RESULT 4 case 22) | R-FE3, R-FE4, R-DI7 |
| B4 | GC keep set | Follows B2: `Gc.protected` keeps `<H>` | R-GC2, R-GC4 |
| B5 | Direct mode candidates | `package_assets` gives `{ name, prefix, hash, size }`; `read_assets` makes one candidate for each prefix with exactly one asset; 2 or more assets of one prefix (or 2 bare): no candidate of that prefix, warning P4 that names the release and the prefix. The other prefixes of that release stay candidates | R-DI4, R-DI5, R-DI15 |
| B6 | Header entries in `add`, `install`, `update`, `upgrade`, `outdated` | A held entry picks only candidates of its own group (B2), so an `engine-` entry never moves to the bare package and the reverse. The written URL keeps the prefix (it is the candidate URL). `add` of a repo whose newest release has several packages: Q279-4, Q279-5 | R-DI6, R-H3, R-C9 |
| B7 | Display | Names, labels and table rows of a prefixed package show the prefix by P5 (Q279-6). `roc-` is dropped only there, never in a group, a key, a `--json` `group` field or a written URL | U6, R-OUT2 |
| B8 | Default alias | Q279-7 | R-AD8 |
| B9 | `tln publish` | Q279-8 | R-PUB2 |
| B10 | Registry rows (after Worker 273a/b) | `group` field ends with the prefix (R-AP15); `IndexQuery.roc:77` sends `variable.group.form`, which then has the prefix too: equal by bytes. `hash` is `<H>`, `url` keeps the prefix | R-AP15, R-AP16 |
| B11 | Percent-encoding | Q279-9 | R-DI5 |

## 5. The prefix and local paths (R-SE18)

Fact (READ): with B2, the only URL-derived parts that become a path are `owner`, `repo` (index pages, `talon/index/github/<owner>/<repo>/`), `tag` (hint file, R-DI8) and the hash (`packages/<H>`, `<H>.tar.zst`, `<H>.deps.json`, temp names). No `Item` takes a group form (`Item.roc`; `grep group.form cli/lib`: only `AuditResolve`, `IndexQuery`, `Fetch.name_of`, `Closure`, `Index`, none in a path). So the prefix is kept OUT of every path. The hash is at least 32 base58 characters (A2), so it is always a safe part; `safe_part` stays as a guard.

| Prefix | roc | What tln does | Test |
| --- | --- | --- | --- |
| `engine-`, `roc_x_`, `-` | accepted (RUN) | package; path `packages/<H>` | L0-B1 |
| `a.b.` | accepted (RUN) | package; no path has `a.b.` | L0-B1 |
| `..` (`..<H>.tar.zst`) | accepted (SOURCE: ends in `.`) | package, group `.../{v}/..`; no path has `..` | L0-B9 |
| `%41` or `engine%2D` | taken as bytes | header entry: a package, prefix bytes as written (a second group to roc too). Direct mode: Q279-9 | L0-B9 |
| `/` | can not be in the last URL segment | the text before the last `/` is the tag; no case | none |
| `\` | not base58, so it can end a prefix | package; never in a path | L0-B9 |
| NUL | in a TOML or header string only by an escape | package; never in a path | L0-B9 |
| Upper case (`Engine-` and `engine-`) | two groups (byte compare) | two groups, byte compare as today (Resolution R-NS compare rule 1 is for patterns, not groups). The cache dir has no prefix, so a case-insensitive file system sees no clash | L0-B9 |
| Very long (1000 bytes) | no limit in roc | no limit; no path; the shown name (P5) is not cut | L0-B9 |
| A prefix that ends in a base58 character (`zz<H>`) | not a prefix; hash text `zz<H>` | hash rule A2: `Overflow` or `Padded`/`NotHash`: foreign | L0-A3 |

## 5a. Proposed output (TW24, R-OUT2; the human accepts or changes)

| Id | Where | Text |
| --- | --- | --- |
| P1 | typed URL with a padded hash, exit 2 | `<url>: the hash <padded> has leading 1 characters that roc does not write; the text of this hash is <roc text>` |
| P2 | header entry with a padded hash (warning, once for each entry) | `warning: <file>: <alias>: the hash <padded> has leading 1 characters that roc does not write; the text of this hash is <roc text>. Talon does not change this entry.` |
| P3 | short hash | the old texts (`<url> is not a package release URL`; `tools.<key>.url: '<url>' is not a release URL with a version and a hash`) |
| P4 | direct mode, 2 assets of one prefix | `<owner>/<repo> <tag>: the release has 2 package assets with the prefix <prefix> (<hash>, <hash>). They are not candidates.`; bare: `... with no prefix ...` |
| P5 | shown name of a prefixed package | `<owner>/<repo>/<shown>` where `<shown>` is the prefix with its trailing non-alphanumeric characters cut and a leading `roc-` dropped (`lukewilliamboswell/roc-signals/engine`, `lukewilliamboswell/roc-blueprint/blueprint-core`); when `<shown>` is empty (prefix `-`) it is the prefix as is. Label: `<shown name>@<version>` |
| P6 | `--json` `data` | no new field: `group` already ends with the prefix. Proposal: add `prefix` (text, empty for bare) to the rows of `ls`, `outdated`, `why` |

## 6. Old data on disk and an older `tln` (0.0.1)

| Data | How it can exist | After 279 | Mark |
| --- | --- | --- | --- |
| `packages/13vAU...` (padded dir) | roc made it for a header entry with a padded text (0 seen in real data) | the entry is foreign, so the dir is not in the keep set; the age rule may remove it; roc downloads it again | READ |
| `compat.db` row, `tools.json` `build.hashes` with a padded text | the same entry, probed by old tln | never matches a hash again; stays until `tln cache clean` (Q279-10) | READ |
| `packages/engine-<H>/` | never: old tln's unbundle of `engine-<H>.tar.zst` failed (F2) | none | READ, RUN (F2) |
| `packages/engine-<H>.<hex>.tmp/` with an empty `engine-<H>/` | old tln fetch that failed at unbundle | R-GC6 / R-CC2 temp rule removes it after 1 day (GUESS: `Temp.old` matches `<anything>.<16hex>.tmp`) | GUESS |
| `packages/<H>/` of a prefixed entry | made by roc itself | kept (B4). Old tln's GC did not keep it | READ, GUESS |
| `compat.db` rows or `tools.json` hashes under `engine-<H>` | only after a probe or a tool build of a prefixed entry, which needs the fetch that failed | none expected; if any: as the padded row | READ |
| `talon/index/github/...` pages | raw GitHub JSON | parsed again with the new rules; no change | READ |
| `talon.toml` `[tools]` url with a prefix | written by hand | read with B2; the build id hashes change from `engine-<H>` to `<H>`: one rebuild | READ |

Registry rows after Worker 273a/b, and tln 0.0.1:

| Row | tln 0.0.1 | Mark |
| --- | --- | --- |
| hash `3vAU...` (zero byte), url `.../3vAU....tar.zst` | `Ident.of_url` Ok, hash `3vAU`, dir `packages/3vAU` = roc's dir. Works | READ |
| group `.../{v}/engine-`, url `.../engine-<H>.tar.zst` | 0.0.1 reads the row URL with the hash `engine-<H>` and a group with no prefix; fetch fails at `roc unbundle` (F2). A held `engine-` entry: 0.0.1 asks the group with no prefix and gets the BARE package rows, the same as its direct mode today: `update` could offer the bare package for an `engine-` entry (GUESS: it probably fails at the fetch of the entry before). Q279-11 | READ, GUESS |

## 7. Mutation targets (TW: tricky only, about 8)

| # | Mutant | Killed by |
| --- | --- | --- |
| M1 | A2: the 32-character check after the decode, or none | L0-A2 (t31 `Short`, `docs`) |
| M2 | A2: `decode` + pad to 32 bytes (accept the padded text) | L0-A2 (padded `NotCanonical`), L0-A4 |
| M3 | A2: a length rule (43 or 44 characters means a zero byte) | L0-A2 (z0_43 with no zero byte, z2 with 41) |
| M4 | A5: `Closure` keeps `PackageUrl.parse` for the shape | L0-A6 |
| M5 | B2: `hash` keeps the prefix (old `PackageUrl.hash`) | L0-B2, L2-B1 (archive name, dir) |
| M6 | B2: form without the prefix | L0-B3 (two groups), L0-B6 (Mvs no conflict), L2-B3 |
| M7 | B5: 2 assets of one prefix drop the whole release | L0-B4 |
| M8 | B7: `roc-` dropped in the group or the written URL | L0-B7, L2-B2 (written URL) |
| M9 | B3: unbundle file name from the URL stem | L2-B1 |

## 8. Questions (TW17: stop that part until answered)

| Id | Question | Options | Recommendation |
| --- | --- | --- | --- |
| Q279-1 | Where does the prefix split live? | (A) roc-app-header 0.2.0: `PackageUrl.hash` = trailing base58 run, new `prefix`, `url_form`/`group` end with the prefix, `Mvs` follows; own slice in its repo (R-GP5), used by CLI and Worker 273b. (B) Talon only: `Ident` splits, `Closure` wraps `Mvs` | (A). With (B), `Mvs.select` still sees one group for `pf` (bare) and `engine-` of roc-signals 0.8.0 and gives `ContentConflict` where roc passes (C12, F3); the Worker would need the same split again. Ask TalonRegistry for the slice id (shared ids) |
| Q279-2 | A header entry with a padded hash: what happens? | (A) foreign (R-H4) + warning P2. (B) exit 19 for each command that reads the header. (C) foreign, silent | (A): roc itself builds it (RESULT 2), so a stop is too hard; the warning names the roc text |
| Q279-3 | Between 279a and 279b, a prefixed URL fails A2 and is foreign (today it is a release with a wrong hash). Accept? | (A) yes, both ship in 0.0.2. (B) 279a splits the stem itself | (A): today a prefixed entry can not be fetched at all (F2), so foreign loses nothing that works |
| Q279-4 | `tln add owner/repo` when the newest release has several packages (same `published_at`: R-DI6 ties) | (A) the bare package when there is one; with only prefixed packages, exit 2 that lists the shown names (P5). (B) the first asset. (C) a prompt | (A) |
| Q279-5 | How does a user name a prefixed package in `add`, `install`, `why`, `outdated`? | (A) `owner/repo/<shown>` (P5) as a name form (changes R-ID3, R-SC8). (B) a flag `--asset <prefix>`. (C) by URL only | (A); a URL works in each option |
| Q279-6 | Shown name and label of a prefixed package | (A) P5. (B) `owner/repo (engine-)` | (A) |
| Q279-7 | Default alias of a prefixed package (R-AD8) | (A) `<shown>` with `-` to `_` (`engine`, `blueprint_core`). (B) repo alias + `_` + shown. (C) `--as` required | (A) |
| Q279-8 | `tln publish` of a release with several packages (R-PUB2 stops; R-DI4 allows) | (A) publish each package in asset order, one OIDC token, one result line each; a failure stops with its exit code after the earlier ones. (B) `--asset <prefix>`. (C) stop as today | (A), if the Registry publish route (R-AP75) takes one request for each package; ask TalonRegistry |
| Q279-9 | Direct mode: an asset name with bytes that a URL must percent-encode (space, `%`, `?`, `#`, non-ASCII); `base/<name>` then differs from `browser_download_url` | (A) not a package asset, one warning. (B) use `browser_download_url` as the candidate URL. (C) as today, `base/<name>` | (A): 0 such names in 446 assets (F4); the header path still takes any text that roc takes |
| Q279-10 | Old `compat.db` rows and `tools.json` hashes under a padded or prefixed text | (A) no migration: they never match, `tln cache clean` removes them. (B) a one-time rewrite | (A) |
| Q279-11 | tln 0.0.1 with a prefixed entry asks the group with no prefix (section 6) | (A) a known limit, one line in the README and the release notes of 0.0.2. (B) a Worker change for old clients | (A): 0.0.1 can not fetch such an entry (F2) |

## 9. Tests (red), for the test agent

Vectors from `research/slice-273a/gen_vectors.py` (python, no value from the Roc code): z0 (44), z0_43 (43, no zero byte), z1 (42), z2 (41), sat (`3vAU...`, 43), padded forms, t32 (32 times `2`), t31. Prefixed URLs: `engine-`, `roc-blueprint-core-`, `roc_x_`, `a.b.`, `-`, `..`, `%41`, `Engine-`, a 1000-byte prefix, `zz<H>`. Real fixtures: `research/index-missing/fixtures` (roc-signals 0.8.0 `main.roc` with `engine-`).

### 279a (L0 in `tests/unit/`, L2 in `tests/commands/cases/`)

| Id | Test | Rules | Red reason now |
| --- | --- | --- | --- |
| L0-A1 | `IdentTest`: `of_url` takes the roc text of z0, z0_43, z1, z2, sat; `hash` is that text | R-ID5, R-PK3 | green today (a guard: a fix with a length rule or a pad fails it) |
| L0-A2 | `IdentTest`: `hash_text` gives `Short` for t31, `docs`, `x`; `Padded(<roc text>)` for each padded form; `NotHash` for `0x`, over 256 bits; Ok for t32 and the 5 vectors; hash 0 is `1` and 32 times `1` is `Padded("1")` | R-ID5, Q658 (1), (3) | function does not exist (stub `crash "todo"`) |
| L0-A3 | `IdentTest`: `of_url` is `Err(Foreign)` for padded, short, `zz<H>` | R-ID5, R-H4 | accepted today |
| L0-A4 | `IndexTest`: direct candidates: a `3vAU` asset is a candidate; a padded asset and `docs.tar.zst` are not | R-DI4, R-DI5 | `3vAU` dropped (C2), padded taken |
| L0-A5 | `PublishTest`: `asset` takes the `3vAU` asset | R-PUB2, R-DI4 | "has no <hash>.tar.zst asset" |
| L0-A6 | `ClosureTest`: a padded header entry has shape `Foreign` | R-H4 | shape `Release` |
| L0-A7 | `FetchTest`: `plan` of a padded URL is `Usage` with P1 | R-ID5, Design 8 row `hash`, TW24 | accepted |
| L2-A1 | `probe`: `tln probe --smoke <padded url>` (a typed URL, R-PB10) exits 2 with P1, no download | R-ID5, R-PB10, R-E1 | download runs |
| L2-A2 | `install`: header with a padded `pf` entry: warning P2, entry not changed, the rest runs | R-H4, R-OUT2 | no warning |
| L2-A3 | `add` (direct, fake GitHub): release with only `3vAU....tar.zst` is added; `packages/3vAU...` | R-DI4, R-FE3 | "no candidate" |

### 279b

| Id | Test | Rules | Red reason now |
| --- | --- | --- | --- |
| L0-B1 | `IdentTest`: `engine-<H>`, `roc_x_<H>`, `a.b.<H>`, `-<H>`: `hash` = `<H>`, `prefix` = the prefix, `group.form` = `.../{v}/<prefix>` | R-ID2, R-ID5 | hash keeps the prefix, form has none |
| L0-B2 | `IdentTest`: `name` of a prefixed GitHub URL is `Ok(owner/repo)` (C6) | R-ID3 | `NoName` after the form change (guard for the fix) |
| L0-B3 | `IdentTest`: bare and `engine-` URL of one release: groups differ, labels by P5 differ | R-DI4, R-ID2 | one group |
| L0-B4 | `IndexTest`: release with bare + `engine-` + `signals-`: 3 candidates; with 2 `engine-` assets: no `engine-` candidate, warning P4, bare stays | R-DI4 | prefixed assets dropped |
| L0-B5 | `IndexTest`: R-DI15 re-release compares within the prefix group only | R-DI15 | group without prefix |
| L0-B6 | `ClosureTest`: header with `pf` = bare 0.8.0 (hash A) and a dep `engine-` 0.8.0 (hash B): no `ContentConflict` (real signals 0.8.0 header) | R-ID2, Design 2 | `ContentConflict` (C12) |
| L0-B7 | `IdentTest` or display module: P5 names; `roc-` dropped only in the shown name, never in `group.form` | U6, R-OUT2 | no function |
| L0-B8 | `GcTest`: `protected` of a project with `engine-<H>` keeps `<H>` | R-GC2, R-GC4 | keeps `engine-<H>` |
| L0-B9 | `FetchTest`: for each prefix of section 5 (`..`, `%41`, `\`, `Engine-`, 1000 bytes), `plan` paths (`temp`, `archive`, `extracted`, `item`) contain `<H>` and not the prefix | R-SE18, R-FE3 | paths have the prefix |
| L0-B10 | `PublishTest`: per Q279-8 | R-PUB2 | stop "2 package assets" |
| L2-B1 | `install`: header entry `.../engine-<H>.tar.zst`: archive `<H>.tar.zst`, fake `roc unbundle` gets `<H>.tar.zst`, dir `packages/<H>` | R-FE3, R-FE4 | file `engine-<H>.tar.zst` |
| L2-B2 | `update` (direct): header `pf` bare 0.7.0 and `engine` `engine-` 0.7.0; release 0.8.0 has both: each entry moves in its own group, URL keeps `engine-` | R-DI6, R-H3 | engine entry gets no candidate or the bare URL |
| L2-B3 | `add` (direct) per Q279-4 | R-DI6 | tie: first asset |
| L2-B4 | `gc`: `packages/<H>` of a prefixed entry stays | R-GC2 | removed (GUESS today) |
| L2-B5 | registry (fake): closure answer rows with `group` `.../{v}/engine-`: the `engine` entry gets them, the bare entry does not | R-AP15, R-AP16 | form compare fails |

Close run: `scripts/test.sh l0 l2 l3` (memory: L3 at each slice close), with `JOB_TIER` capped jobs.

## 9a. Tests written (279a, test agent, 2026-12-02)

Status of 279a: tests (red). Vectors: `research/slice-273a/gen_vectors.py`; the oracle of the rule in Python: `research/slice-279a/rule.py`.

### New tests

| Id | File:line | Rules | Red now because | Green on the prototype (`.tmp/279a-probe`) |
| --- | --- | --- | --- | --- |
| L0-A1 | `tests/unit/IdentTest.roc:145` | R-ID5 R-PK3 Q658 | green (guard: no length rule, no pad) | yes |
| L0-A2 | `tests/unit/IdentTest.roc:204` (moved from the staged `research/slice-279a/IdentHashText.roc.txt` after the code, D2) | R-ID5 R-PK3 Q658 | `Ident.hash_text` does not exist (TW18: the test agent does not edit `cli/`) | not run |
| L0-A3 | `tests/unit/IdentTest.roc:167` | R-ID5 R-H4 Q658 | padded, short, over 2^256, 45 characters: all accepted | yes |
| (guard) | `tests/unit/IdentTest.roc:194` | R-ID5 U7 | green (`zz<41-char H>` is a hash text of its own) | yes |
| L0-A4 | `tests/unit/IndexTest.roc:281` | R-DI4 R-DI5 R-PUB2 Q658 | `3vAU` and the 41-char text dropped, `13vAU` taken | yes |
| L0-A5 | `tests/unit/PublishTest.roc:108` | R-PUB2 R-DI4 Q658 | `3vAU`: "has no <hash>.tar.zst asset" | yes |
| L0-A6 | `tests/unit/ClosureTest.roc:324` | R-H4 R-ID5 Q658 | the padded and the short entry are `Release` (`Need`) | yes |
| L0-A7 | `tests/unit/FetchTest.roc:200` | R-ID5 R-DA4 R-FE3 Q658 TW24 | padded and short accepted | no: only the text P1 (the prototype has no P1) |
| L2-A1 | `tests/commands/cases/probe/sm9-hash-text/` | R-ID5 R-PB10 R-E1 R-DI5 Q658 TW24 | the URLs are accepted: the cache is read, `has no target to build` | no: only the text P1 |
| L2-A2 | staged: `research/slice-279a/staged-l2/README.md` | R-H4 R-ID5 R-OUT2 | waits for Q279-2 (P2) | not run |
| L2-A3 | `tests/commands/cases/index/ht1-zero-byte-asset/` | R-DI4 R-DI5 R-FE2 R-FE3 Q658 | no candidate (the asset is dropped) | yes (expected files made with `UPDATE=1` on the prototype, then read: no `/home/`, no `/tmp`, exit 0) |

Note on L0-A2 (scope row "`NotHash` for `0x`"): `0x` has 2 characters, so by the order of A2 (length first) it is `Short`. The staged rows follow A2.

Disputes D1 and D2 (test agent, 2026-12-02): D1, the local `hash` of `u` and `p` shadowed the top-level `hash` in `OracledomainTest` and `OracleprobeTest` (a warning, exit 2): the local is `fixture_hash` in all 14 migrated files. D2: L0-A2 is active. `scripts/test.sh fmt l0` passes with no warning.

### Staged signatures (`research/slice-279a/`)

| File | Signature | For |
| --- | --- | --- |
| `IdentHashText.roc.txt` | `Ident.hash_text : Str -> Try(Str, [Short, Padded(Str), NotHash])`. Under 32 UTF-8 bytes: `Short` (before any decode). `Base58.decode_hash` Ok: `Ok(text)`. `NotCanonical`: `Padded(<encode_hash of the bytes>)`. Other errors: `NotHash`. The test agent adds the stub `hash_text = \|_text\| crash "todo"` and moves the block into `IdentTest.roc` before the code step | A2 |

### Old tests changed (they use the old rule; no row is deleted without a successor)

The prototype (`.tmp/279a-probe`: roc-base58 0.2.0, `Ident.of_url` and `Index.is_package_name` with the rule of A2) made 66 old `expect`s of 22 L0 files red, and 0 L2 and 0 L3 cases. After the changes below, the prototype has 0 old failures (only L0-A7 and L2-A1, for P1).

| File | Old | New |
| --- | --- | --- |
| `IdentTest.roc` first expect | hashes `Aaa`, `Bbb`, `Ddd` (accepted) | real 44-char texts, same rows |
| `IdentTest.roc` "dots inside owner, repo and hash" | hash `x..y` accepted | "dots inside owner and repo" with a real hash; `x..y` is a row of L0-A3 (`Err(Foreign)`) |
| `IndexTest.roc` `too_short` | 38 characters: not a package asset | 31 characters (a 38-char text is a hash text under A2) |
| `LockedTest.roc` "a value that needs an escape" | `$` in the hash `a$b` | `$` in the owner (`some$one`), real hash |
| `ClosureTest`, `ClosuregapsTest`, `OracleTest`, `OracledomainTest`, `OraclefreeTest`, `OracleprobeTest`, `OutdatedTest`, `PickclosureTest`, `PickmovesTest`, `SolverformTest`, `SolverifaceTest`, `UpgradeTest`, `UnitsTest`, `UsesTest`, `MatrixTest`, `InitTest` | fixture hash `<repo>x<version with x>` (short, with `0` and `l`) | `fake_hash(<the same name>)`: `0` as `o`, `l` as `L`, `2` characters before it up to 32. One helper in each file; the literal texts of expected values changed by `research/slice-279a/migrate_fixtures.py` (same rule) |
| `ClosureTest`, `PickclosureTest` | `otherhash` | `otherhashotherhashotherhashotherhash` |
| `AddTest`, `AliasTest` | `Hhash` | `HhashHhashHhashHhashHhashHhashHhash` |

`research/slice-279a/scan_hashes.py` lists the L2 and L3 fixtures with a short text (105 files). The prototype run shows that none of them goes red (their URLs are foreign in a place where the result does not change, or never read by `Ident`), so they are not changed.

### Questions and notes for the lead

| # | Item |
| --- | --- |
| N1 | Scope section 5 row `zz<H>`: with a 41-char `<H>`, `zz<H>` is a valid hash text (43 chars, below 2^256), not foreign. The guard test pins that (U7: "its hash text is `zz<H>`"). |
| N2 | P1 for `probe --smoke`: the run stops in `ProbeSmoke.read` with no call after the prelude (as the run "URL with no version" of `sm5-usage`). |

## 9b. Code (279a, code agent, 2026-12-02)

### Changes

| File:line | Change | Rules |
| --- | --- | --- |
| `cli/lib/main.roc:276` | `base58` pin: roc-base58 0.1.0 to 0.2.0 (release URL, U4) | R-PK3, R-GP1 |
| `cli/lib/Ident.roc:52` | New pure `hash_text : Str -> Try(Str, [Short, Padded(Str), NotHash])` (A2). `Padded` text: `Base58.decode`, drop the leading zero bytes, pad to 32, `encode_hash` | R-ID5, Q658 (1) (3) |
| `cli/lib/Ident.roc:69` | New pure `padded_message : Str -> Try(Str, [NotPadded])`: the text P1 for a URL with a padded hash | TW24 P1 |
| `cli/lib/Ident.roc:34` | `of_url`: a hash that `hash_text` refuses makes the URL `Foreign` (A3). `safe_part` stays as a guard | R-ID5, R-H4 |
| `cli/lib/Index.roc:231` | `is_package_name` uses `Ident.hash_text` on the stem (A4); the `base58` import is gone | R-DI4, R-PUB2 |
| `cli/lib/Fetch.roc:40`, `cli/lib/Init.roc:254`, `cli/lib/ProbeSmoke.roc:54`, `cli/lib/ProbeSmokeFlow.roc:76` | Typed URL refused: P1 for a padded hash, else the old text (P3) | A6 |
| `cli/lib/ToolsToml.roc:199`, `cli/lib/ToolsStep.roc:561`, `cli/lib/RunTools.roc:96` | `[tools]` url: P1 after the `tools.<key>.url: ` start, else the old text | A6 |

A5 (Closure) needs no code: `Closure.shape_of` (`cli/lib/Closure.roc:171`) is `Release` only when `Ident.of_url` is `Ok`. A7 needs no code (`ClosureIndex` uses `Ident.of_url`). P2 is not done (Q279-2 open).

### TW24 texts (proposal, the human accepts or changes)

| Id | Where | Text |
| --- | --- | --- |
| P1 | `[tools]` url with a padded hash (scope A6 names it, P1 gives no form for it) | `tools.<key>.url: <url>: the hash <padded> has leading 1 characters that roc does not write; the text of this hash is <roc text>` (no quotes around `<url>`, as in P1) |

### Verify results

| Run | Result |
| --- | --- |
| `IdentTest`, `IndexTest`, `PublishTest`, `ClosureTest`, `FetchTest` (in `l0`) | all `expect`s pass |
| Staged L0-A2 (`research/slice-279a/IdentHashText.roc.txt`, in a scratch driver, not in `tests/`) | pass |
| L2 `probe/sm9-hash-text`, `index/ht1-zero-byte-asset` | pass |
| `JOBS=2 scripts/test.sh check fmt l0 l2` | check, fmt, l2 pass. l0: every `expect` passes, but 2 drivers exit 2 on a warning: D1 |
| `JOBS=1 scripts/test.sh l3` | pass |

## Disputes (code agent 279a)

| # | File:line | Fault | Proposal |
| --- | --- | --- | --- |
| D1 | `tests/unit/OracledomainTest.roc:83`, `tests/unit/OracleprobeTest.roc:73` | The fixture migration adds `hash = fake_hash("jsonx${ver}")` in a body; the module has a top-level `hash` (`OracledomainTest.roc:44`, `OracleprobeTest.roc:31`). `roc test` gives the warning "duplicate definition", so the drivers `tests/unit/l0-4.roc` and `tests/unit/l0-8.roc` exit 2 and the `l0` step fails, with all `expect`s green. Not caused by the code of 279a | The test agent renames the local value (for example `json_hash`) |
| D2 | `research/slice-279a/IdentHashText.roc.txt` | L0-A2 is staged and not yet in `IdentTest.roc`. `Ident.hash_text` exists now, so the test agent can move the block | The test agent moves it (TW18) |

## 10. Size and order

| Slice | Depends on | Code (guess) | Tests | Size |
| --- | --- | --- | --- | --- |
| 279a | roc-base58 0.2.0 (released) | 1 pin, `Ident.hash_text`, 4 call sites (Ident, Index, Closure, Fetch texts), P1, P2: about 120 lines | 7 L0, 3 L2 | S (1 day) |
| roc-app-header 0.2.0 (own repo, own slice id: Q279-1) | none | `PackageUrl` split, `Mvs` group key, L0 + fuzz there; shared with Worker 273b | in that repo | S to M |
| 279b | 279a, roc-app-header 0.2.0, answers Q279-4 to Q279-9 | `Ident` (prefix, name), `Index` (per-prefix candidates), display P5, alias, publish: about 350 to 500 lines | 10 L0, 5 L2 | M (2 to 3 days) |

279a can start now: it needs no answer except Q279-2 (P2 warning; A1 to A5 and A7 do not wait). 279b needs Q279-1 first (the library), then Q279-4 to Q279-9 for B5 to B11; B1 to B4 (the cache dir, unbundle name, GC, update in its group) need only Q279-1.
