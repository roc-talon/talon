# How roc names a hash with leading zero bytes, and prefixed bundle names

Date: 2026-12-02. Measure only. No fix, no product code or test changed. Compilers: `nightly-2026-11-13-03dce41` (n1113), `nightly-2026-11-27-f79ae91` (n1127), `0.1.0` (r010), copies in `.tmp/zero-hash/bin/`. All runs used HOME and XDG dirs under `.tmp/zero-hash/`, and a local HTTP server on `127.0.0.1:18765`. Only GET requests to the registry and to GitHub.

Marks: RUN = a run gave the output. SOURCE = read in the roc source at the commit. READ = read in Talon code, not run. GUESS = not checked.

## Answer to the claim

The claim is correct, with one change in scope.

| Part of the claim | Result | Mark |
| --- | --- | --- |
| roc writes base58 of the NUMBER, no leading `1` | Yes. `roc bundle` wrote `4LaiHG...28pn` (43 chars) for BLAKE3 `00dae20c...`. All 3 compilers wrote the same bytes and the same name. | RUN |
| roc-base58 reads the 43 chars as 31 bytes | Yes (`ProbeWorker.roc`) | RUN |
| registry and `Index.roc:231` refuse it | Yes (`ProbeWorker.roc`, `ProbeCli.roc`) | RUN |
| rocsat 0.0.2 | The GitHub asset is `3vAUWAX...Hhu.tar.zst`. Its BLAKE3 (downloaded file) is `00bf460b...`. roc-base58 gives `13vAUWAX...` | RUN |
| SURPRISE 1: "43 chars" is not "zero byte" | roc names have 43 chars for each hash below 58^43 = `0x0edbafda...`: 5.8 % of all hashes. Only the hashes below 2^248 (0.39 %) have a zero byte. In the brute run, 7 of 64 names had 43 chars, first bytes `00 03 07 09 0b 0c 0d`. A length check is wrong; only the number tells. | RUN |
| SURPRISE 2: roc accepts more than one name for one hash | Each text of 32 to 44 base58 chars that has the same number. So `1` + name is a second name for EACH 43-char name (5.8 % of hashes, also with no zero byte), and more for shorter names. Each name gets its own cache dir. | RUN |
| SURPRISE 3: roc refuses two names of one hash only in one URL group | Same URL id and version, other hash text: "Conflicting Package Contents". Other URL id (for example a prefix): no error, two cache dirs. | RUN |

## 1. What `roc bundle` writes

| BLAKE3 | roc name (all 3 compilers) | Length | Standard base58 (roc-base58) | Mark |
| --- | --- | --- | --- | --- |
| `00dae20c6ed4...` (1 zero byte, try 64 of `brute1.sh`) | `4LaiHGS8qsmwD2BoCzQ8axZhAknh56U8w6CrYwA28pn` | 43 | `14LaiHGS8...` (44) | RUN |
| `00006a300396...` (2 zero bytes, try 5485 of `mk2zero.mjs`) | `NH5EiEz8BWQmpwjqFRaZKMPAoQ3XW4qHrvYnKRhLE` | 41 | `11NH5EiEz8...` (43) | RUN for the hash, SOURCE for the name (the encoder is the same function; the archive was made outside roc) |
| `038a...` (no zero byte, try 28) | `EpRBig42u4tccyXJNxecatKVxKJttpkvjcgzKUPSnqx` | 43 | the same text | RUN |

Method. 1 zero byte: `roc bundle` in a loop with a comment `# try N` (limit 4000 tries, 280 s); the hit came at try 64 on each compiler, with identical logs. 2 zero bytes: `mk2zero.mjs` writes the tar that roc made, changes 7 digits in `main.roc`, fixes the tar checksum, and puts the tar in one zstd frame with one raw block (limit 2,000,000 tries, 500 s). roc accepts such an archive (`roc unbundle`, header URL: RUN).

Length of the roc name (SOURCE, `base58.zig` encode, checked with Python):

| Hash range | roc name length | Share |
| --- | --- | --- |
| >= 58^43 (`0x0edbafda...`) | 44 | 94.2 % |
| 58^42 to 58^43 | 43 | 5.7 % (zero byte only below 2^248) |
| 58^41 to 58^42 (`0x004194af...`) | 42 | 0.1 % (all have a zero byte) |

## 2. What roc accepts (header URL and `roc unbundle`)

Same result on n1113, n1127 and r010 (`q2-*.out`, `q2b-*.out`, `q2c.out`, `q2d.out`: diff is empty except times).

| Text | Header URL (`roc check`) | Cache dir | `roc unbundle <text>.tar.zst` | Mark |
| --- | --- | --- | --- | --- |
| `4Lai...` (roc name, 43) | Accepted | `packages/4Lai...` | Accepted, dir `4Lai...` | RUN |
| `14Lai...` (44) | Accepted | `packages/14Lai...` | Accepted, dir `14Lai...` | RUN |
| `114Lai...` (45) | Refused (`DownloadFailed`) | none | `Invalid filename format` | RUN |
| `NH5E...` (41), `1NH5E...`, `11NH5E...`, `111NH5E...` (44) | All 4 accepted | one dir for each text | all 4 accepted | RUN |
| `1111NH5E...` (45) | not tried | | `Invalid filename format` | RUN |
| `EpRB...` (43, no zero byte) and `1EpRB...` (44) | Both accepted | two dirs | not tried | RUN |
| `24Lai...`, `z4Lai...` (other number) | Refused (hash mismatch or overflow) | none | | RUN |

Two names of one hash:

| Case | Result | Mark |
| --- | --- | --- |
| `4Lai` then `14Lai` in two runs, one cache | Both pass. Two cache dirs, two downloads | RUN (cases 11, 12) |
| `4Lai` and `14Lai` in one header, same URL id and version | `Conflicting Package Contents`: "appears with hash 4Lai... and also with hash 14Lai..." | RUN (case 10, q2c) |
| `.../4Lai` and `.../engine-14Lai` (other URL id) in one header | Passes. Two cache dirs | RUN (cases 101, 102) |

Side finding: `roc unbundle` with a refused name makes the empty dir `<stem>/` before it checks the name (`src/cli/main.zig:8256` at f79ae91, SOURCE; RUN on all 3).

## 3. The roc source

The files are the same at 03dce41, f79ae91 and in the 0.1.0 source (`cmp`), except `package_resolution.zig` (21 lines moved; the parts below are the same).

| Role | File:lines (both commits) | What it does | Mark |
| --- | --- | --- | --- |
| Encoder | `src/base58/base58.zig:39-55` | Reads 32 bytes as one big-endian u256 and writes its base58 digits. Leading zero bytes give no `1`. Hash 0 is `"1"`. | SOURCE |
| Name of the bundle | `src/bundle/bundle.zig:231-240` | `base58.encode(hash)` + `.tar.zst` | SOURCE |
| Decoder | `src/base58/base58.zig:59-75` | At most 44 chars. Each char: `result = result*58 + digit`, overflow is an error. A leading `1` is digit 0, so it adds nothing. Writes 32 bytes big-endian. | SOURCE |
| Length gate | `src/unbundle/unbundle.zig:813-820` (`validateBase58Hash`) | 32 to 44 chars, then `decode` | SOURCE |
| `roc unbundle` name | `src/unbundle/unbundle.zig:834-838` | The whole stem must be the hash. No prefix. | SOURCE, RUN |
| Hash in a URL | `src/base/url.zig:238-280` (`parseUrlPath`), the loop at `:250-254` | The hash is the trailing run of base58 chars in the last path segment (after `.tar.zst` is cut) | SOURCE, RUN |
| Download check | `src/unbundle/download.zig:141-152`, verify in `unbundle.zig:655-679` | Decodes the hash text, checks BLAKE3 of the file, keeps the file as `<hash text>.tar.zst` | SOURCE |
| Cache dir | `src/compile/package_resolution.zig:2531` (03dce41), `:2584` (f79ae91) | `cache_dir/<hash text>` | SOURCE, RUN |
| Conflict | `package_resolution.zig:1122-1150` (03dce41), `:1143-1171` (f79ae91), `recordSeenUrlEdge` | Key = group + version; compares the hash TEXT | SOURCE, RUN |
| Group key | `package_resolution.zig:1559` (03dce41), `:1580` (f79ae91), `urlGroupKey` | The URL id with the text before the hash, so a prefix makes another group | SOURCE |
| Package nodes | `package_resolution.zig:1055` (03dce41), `:1076` (f79ae91) | `url_nodes` keyed by the hash TEXT | SOURCE |

Can the short form be ambiguous? In roc, no: the decoder reads a number and pads to 32 bytes, and the encoder writes the one form with no leading `1`. But the decoder also accepts each form with leading `1`s up to 44 chars, and roc keys the cache, the nodes and the conflict check by the TEXT, not the bytes. For a standard base58 reader (roc-base58), the roc name is ambiguous in length only: it gives 31 bytes, and only a reader that pads to 32 bytes gets the hash. The mapping is fixed: standard text = `1` x (zero bytes) + roc name, for each hash except 0.

## 4. Prefixed bundle names

roc (all 3 compilers, `q2-*.out`):

| Prefix | Header URL | Cache dir | Mark |
| --- | --- | --- | --- |
| `engine-`, `roc_x_`, `a.b.`, `-`, `roc-blueprint-core-`, `v9-`, `x9-` | Accepted | `packages/<hash>` (no prefix) | RUN |
| `zz` (ends with a base58 char) | Refused: the run takes `zz` into the hash | none | RUN |
| A prefix that ends with `1`..`9` or a base58 letter | Refused or wrong hash, same rule | | SOURCE |
| A prefix that ends with `0`, `O`, `I`, `l` or any non-base58 char | Accepted | | SOURCE (`url.zig:137`, the alphabet) |
| empty | Accepted (the normal form) | | RUN |
| `engine-4Lai...`, `v9-4Lai...` (prefix + short zero hash) | Accepted, dir `4Lai...` | | RUN |
| `engine-14Lai...`, `x9-14Lai...` | Accepted, dir `14Lai...` | | RUN |
| Two prefixes of one hash (`engine-C`, `roc_x_C`), two runs | One cache dir, no second download | | RUN (case 22) |
| `C` and `engine-C` in one header | Passes, one cache dir (two groups) | | RUN (case 21) |
| `roc unbundle engine-<hash>.tar.zst` | `Invalid filename format` | | RUN |

roc verifies the hash for a prefixed name: the hash is the base58 run, and the download check of 2 applies (`download.zig:145`, SOURCE). What writes the prefix: not `roc bundle` (it has only `--output-dir` and `--compression`, RUN `roc bundle --help`; name SOURCE `bundle.zig:239`). The repositories rename the file in their release scripts (SOURCE, bare clones at HEAD): roc-signals `scripts/src/ToolRelease.roc:93` (`signals-${archive}`), roc-blueprint `scripts/src/Bundle.roc:260`, `:454`.

Real forms (GitHub assets, `gh api`, all releases):

| Repository | Prefixed asset forms | Releases | Next to a plain `<hash>.tar.zst`? |
| --- | --- | --- | --- |
| lukewilliamboswell/roc-signals | `signals-<H>`, `engine-<H>` | `signals-` 0.4.0 to 0.8.0 (8, with 3 rc); `engine-` 0.8.0, rc1, rc2 | Yes, each release |
| lukewilliamboswell/roc-blueprint | `roc-blueprint-core-<H>`, `roc-blueprint-sbom-<H>` | core 0.5.0 to 0.15.0-rc.1 (13); sbom 0.7.0 to 0.15.0-rc.1 (10) | Yes, each release |
| lukewilliamboswell/roc-ray | `default-<H>`, `wayland-<H>` | 0.12.3, 0.13.0, 0.13.1 | No (only prefixed) |
| lukewilliamboswell/roc-graph-layout | `layout-<H>`, `mermaid-<H>` | 0.3.0-rc3, 0.3.0, 0.3.1, 0.4.0 | No |
| thebrandonlucas/kai | `std-`, `guix-`, `machine-`, `nixos-`, `sbom-` | v0.0.8 to v0.0.13 | (from q6) |
| niclas-ahden/joy | none (7 plain assets) | | `lukewilliamboswell/joy` is a fork with no release |

Header deps with a prefix (known): roc-signals 0.8.0 `engine-AEVCB1...` (research/index-missing, RUN there), roc-blueprint 0.5.0 to 0.14.1 `roc-blueprint-core-<H>` (index-missing), and in git at roc-blueprint 0.11.0 `roc-blueprint-core-3mh7nR...` and `roc-blueprint-sbom-8t4wEX...` (RUN, `git grep` of all tags). Other repos: only test strings.

The `<hash>.tar.zst` pairs: in roc-signals and roc-blueprint, the plain `<H>` is the main package (platform, 1.4 to 6 MB) and each prefixed `<word>-<H'>` is ANOTHER package of the same release, with another hash and size (engine, SDK, core, sbom). They are not copies of one file. The same core hash is uploaded again in later releases (blueprint core `3mh7nR...` in 0.9.0 to 0.12.0, `DrVNWd...` in 0.14.0 to 0.15.0-rc.1; graph-layout `layout-A3CBTb...` in 3 releases).

## 5. Places in Talon that handle a hash text or a bundle name

Short = the roc name of a zero-byte hash (`4Lai`, 43). Long = `14Lai`. Prefixed = `engine-<H>`.

| # | Place | What it does | Short | Long | Prefixed | Mark |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `cli/lib/Index.roc:231` `is_package_name` (direct mode, `tln publish` via `assets_of`, `Publish.roc:144`) | asset must decode to 32 bytes | dropped | accepted (but GitHub never has this name) | dropped | RUN (`ProbeCli.roc`) |
| 2 | `cli/lib/Ident.roc:31-44` `of_url` | hash = `PackageUrl.hash()`, only `safe_part` | accepted, hash `4Lai` | accepted, hash `14Lai` | accepted, hash `engine-<H>` | RUN |
| 3 | `cli/lib/Fetch.roc:35-52` plan, `Roots.roc:79` | cache dir `packages/<ident.hash>`, archive `<ident.hash>.tar.zst`, then `roc unbundle` | dir `packages/4Lai` = roc's dir | dir `packages/14Lai` = roc's dir for that text | file `engine-<H>.tar.zst`: `roc unbundle` refuses it (RUN), and roc's own dir is `packages/<H>`, not `packages/engine-<H>` | READ (roc part RUN) |
| 4 | Other users of `Item.Package(ident.hash)`: `Gather.roc:96`, `PathCmd.roc:44`, `Init.roc:261`, `ToolFlow.roc:391`, `:406`, `PatchFlow.roc:145`, `PatchApply.roc:186`, `ProbeBundle.roc:29`, `ProbeSmokeFlow.roc:96`, `Uses.roc:81` | read `packages/<hash>/main.roc` | same as roc | same as roc | `packages/engine-<H>`: not the dir roc fills | READ |
| 5 | `cli/lib/Gc.roc:215` | keep set = `ident.hash` of the edges | | | keeps `engine-<H>`, so roc's `packages/<H>` is not in the set; GUESS: removed by gc | READ, GUESS |
| 6 | Hash compares by text: `Closure.roc:337`, `ClosureIndex.roc:79`, `:114`, `:131`, `AuditCheck.roc:128-154`, `AuditDirect.roc:45`, `Evidence*.roc`, `BuildSkip.roc:39`, `Db.roc` lines | `==` on hash text | `4Lai` and `14Lai` are two hashes | | `engine-<H>` never equals the registry hash `<H>` | READ |
| 7 | `worker/lib/Ingest.roc:118-119`, `:135-138` `hash_bytes`, `:239-240` `is_package_asset` | asset stem must decode to 32 bytes | refused | accepted | not a package asset | RUN (`ProbeWorker.roc`) |
| 8 | `worker/lib/Ingest.roc:299` id, `sql/0001_init.sql:8-14` `names` | id from the 32 raw bytes (kind 1 blob) | n/a (refused) | | | READ |
| 9 | `worker/lib/Ingest.roc:323` leaf `hash: t.hash`, `sql/0001_init.sql:85-91` `log.hash TEXT` | leaf stores the URL TEXT (permanent) | would store `4Lai` if 7 passed | | | READ |
| 10 | `worker/lib/Ingest.roc:377` `name_text`, `Reads.roc:376` `base58_of_bytes` (used by `Reads.roc:225`, `:291`, `:301`, `ClosureQuery.roc:284`, `:301`, `:312`, `CompatReads.roc:80`) | text made from the 32 bytes with roc-base58 | gives `14Lai` | `14Lai` | | RUN (`ProbeWorker.roc`) |
| 11 | `worker/lib/Reads.roc:34` `artifact_id` (`GET /v1/artifacts/<hash>`) | decode, 32 bytes | `Err` (404) | Ok | `Err` | RUN |
| 12 | `worker/lib/ArchiveRead.roc:232` `finish` | `Base58.encode(digest) != hash` is `HashMismatch` | encode gives `14Lai`: mismatch with the URL text `4Lai` | match | | RUN (encode), READ (call) |
| 13 | `worker/lib/ArchiveRead.roc:146-150` `url_hash`, `:400-420` `dep_of` | dep hash = `PackageUrl.hash()` or file stem, then 32 bytes | `BadDep` | accepted | `BadDep` (hash `engine-<H>`) | RUN (here and index-missing) |
| 14 | `bot/lib/Bot.roc:32`, `:65` | `/v1/artifacts/<hash>`, `curl --output <dir>/<hash>.tar.zst <url>` | text as the registry gives it | | | READ |
| 15 | `packages/records/Artifact.roc:10`, `:25`, `Release.roc:11`, `:29` | `hash : Str` on the wire, no check | | | | READ |
| 16 | `talon.toml` and lock text | not checked in this run | | | | not checked |

Places where `3vAU..` and `13vAU..` can become two names of one hash:

| Place | How | Mark |
| --- | --- | --- |
| Leaf (9) against reads (10) | The leaf keeps the URL text (`3vAU`), each read re-encodes the bytes (`13vAU`) | READ |
| `ArchiveRead.finish` (12) | Its own encode (`13vAU`) against the URL text (`3vAU`) | RUN |
| CLI cache dir (3, 4) | `packages/<text>`: a header with `13vAU` and one with `3vAU` make two dirs, as roc does | READ, roc RUN |
| Text compares (6) | two hash texts, so two artifacts | READ |
| A URL built from a registry hash text | `13vAU.tar.zst` is not on GitHub (asset is `3vAU`). Talon uses the `url` field, not a built URL, in the places read | GUESS for other places |
| roc itself | one header with both: conflict error; two headers or two URL ids: two cache dirs | RUN |

Design rules that refuse a prefixed name or tie the hash to a form:

| Rule | Text (short) | File |
| --- | --- | --- |
| R-DI4 | the package asset is named `<hash>.tar.zst`, `<hash>` base58 of 32 bytes | `DESIGN-CLI.md:1790` |
| R-DI5 | candidate URL is `.../<tag>/<hash>.tar.zst` | `DESIGN-CLI.md:1791` |
| R-ID5, R-H4 | content id = hash in the URL; unsafe hash makes the URL foreign | `DESIGN.md:143`, `:164` |
| Design 2 | the hash is base58(BLAKE3), cites `bundle.zig:231-240` | `DESIGN.md:52` |
| R-PK3 | roc-base58: "The hash form of roc (section 2)" | `DESIGN.md:413` |
| Q129 / R-PU38 row 14 | dep hash must be base58 of 32 bytes | `DESIGN.md:740` |
| Q91 / R-AP56, Q115 / R-AP59, Q141 / R-AP66 | a text that is not base58 of 32 bytes: 404, `unknown`, 400 | `DESIGN.md:702`, `:726`, `:749` |
| R-FE3, R-DA4 | `packages/<hash>`, BLAKE3 check by `roc unbundle` | `DESIGN-CLI.md:1754`, `:1875` |

R-PK3 says roc-base58 is "the hash form of roc". It is not, for 0.39 % of hashes (the zero byte) (RUN).

## 6. Counts (read-only, `q6.py`, 316 requests at 0.4 s)

| Source | Names | Prefixed | Zero-byte roc name | 43 chars, no zero byte |
| --- | --- | --- | --- | --- |
| Registry releases (`/v1/releases?after=0`, 295 rows) | 266 | 0 | 0 | 12 |
| Registry deps (`/v1/artifacts/<hash>`, 196 rows) | 57 | 0 | 0 | 2 |
| GitHub `.tar.zst` assets of the 50 indexed repositories (all releases, also pre and draft) | 446 | 53 | 1: `thebrandonlucas/kai v0.0.13 machine-2i4asMSM...hVc` (prefixed AND zero byte, BLAKE3 `0070...` from the name) | 20 |
| Not in the 50: `lukewilliamboswell/rocsat` | 2 | 0 | 1: `0.0.2 3vAUWAX...` | 0 |

The registry has no zero-byte and no prefixed name: both are refused at ingest, so this is expected. The 14 + 20 names of 43 chars with no zero byte are indexed or indexable today; roc also accepts `1` + each of them (2).

## What was not checked

| Item | Why |
| --- | --- |
| `roc bundle` writing a 2-zero-byte name | 65536 tries of `roc bundle`; the archive was made outside roc. The encoder is the same code (SOURCE). |
| `roc build` or `roc run` of an app (only `roc check` of a package) | The fetch code is shared (SOURCE), not run for an app |
| `talon.toml`, the lock text, `tln` end to end (L2) with these names | Not run: only pure functions (`ProbeCli.roc`) |
| `Gc.roc` effect on `packages/<H>` | READ only |
| Local indexes in the user's cache | The rule: do not touch the real cache. `.tmp/idx/all.json` (another session) has the same 295 releases |
| Header deps in the archives of releases that are not indexed (other than signals, blueprint, star) | Archives not downloaded |
| macOS or Windows | Linux x86_64 only |

## Files

| File | Content |
| --- | --- |
| `b3.mjs` | BLAKE3, roc name and standard base58 of files (uses `worker/tests/tools/blake3.mjs`) |
| `brute1.sh` | `roc bundle` loop to a zero byte (try and time limit) |
| `mk2zero.mjs` | archive with N zero bytes outside roc (tar + raw zstd block, try and time limit) |
| `q2check.sh`, `q2all.sh`, `q2b.sh` | header URL and `roc unbundle` cases; outputs `q2-*.out`, `q2b-*.out`, `q2c.out`, `q2d.out` |
| `ProbeWorker.roc`, `ProbeCli.roc` | `roc test` of roc-base58, Worker and CLI functions (24 and 7 tests pass; one CLI expect was changed to check that it fails) |
| `q6.py`, `q6-rows.tsv` | counts of question 6, one row per name |
| `.tmp/zero-hash/` | compilers, archives, server dir, clones, roc source files (`src/<commit>/`) |
