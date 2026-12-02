# 277 The `-safe` compiler twins, client side

Phase: P2. Status: scope, 2026-12-02. No tests, no code.
Design question: Q657 (G-C287). Questions of this file: Q277-1 to Q277-17 (section 8). Registry side: slice 278 (not this file).
Evidence: `research/roc-0.1.0/AUDIT.md` section 4, F14, F19, F29, F31; `research/roc-0.1.0/RELEASE.md` section 8 (X11); `docs/slices/267-roc-releases-registry.md` sections 8 and 9; `docs/slices/269a-release-lines-and-ids.md` (B10, RQ11, RQ19); `research/slice-269a/frozen-safe/`.

## 1. Decided (the user, 2026-12-02) and facts

| # | Item | Value | Source |
| --- | --- | --- | --- |
| U1 | In `tln` 0.0.2 | Yes | the user |
| U2 | Registry id | Code 2 (nightly-safe) or 3 (stable-safe) of R-IK9. Twin id = plain id + (2 << 59) | Registry R-IK9 (uncommitted) |
| U3 | Registry rows, leaves | Own rows. Leaf group `roc-lang/nightlies:<target>`, version = the tag with `-safe` | 267 section 9 |
| U4 | Facts | Own facts. A plain fact never counts for a twin, and the reverse | the user |
| U5 | Bot | Runs no twin in 0.0.2. The client probes a twin itself | the user |
| U6 | Automatic choices | Never a twin, except through a machine setting | the user |
| F1 | Upstream tag | `<plain tag>-safe`, its own final GitHub release, about 10 s after the plain one, since `nightly-2026-11-07-ad3a5d2-safe` | RELEASE.md 8 |
| F2 | Upstream assets | `roc_nightly-<target>-<date>-<sha>-safe.tar.gz`, `.zip` for `windows_x86_64`. 5 targets, no `windows_arm64`, no source, no wasm. Each has a digest | RELEASE.md 8 |
| F3 | `roc version` of a twin | Prints the PLAIN id, on purpose: one header pin works with both builds | X11 |
| F4 | roc header grammar | Refuses a `-safe` pin. So a `-safe` text can never be a `roc:` pin | the user, X11 |
| F5 | 0.1.0 and its RCs | No twin | RELEASE.md 8 |
| F6 | Purpose | Zig `ReleaseSafe`: a compiler memory bug panics, so crafted "pure" code cannot make the compiler emit malicious code. Slower than plain | upstream body |
| F7 | A `roc` on `PATH` that is a twin | Talon cannot tell it from the plain build (F31) | AUDIT F31 |

Terms in this file: "plain" is the normal build (code 0 or 1). "Twin" is its `-safe` build (code 2 or 3). "The setting" is the machine setting of section 3 (name: Q277-1).

## 2. Rules that change

| Rule | Today | Change | Part |
| --- | --- | --- | --- |
| Q612 last line, CLI 6.8 table row `...-safe` "skipped" | Official `-safe` releases are not used | A twin of the built-in `nightly` channel | 277a |
| Q650 D11 | A `-safe` tag is refused with one clear text | Kept only for the places of Q277-11 (header pin, project files). Named places accept it | 277a |
| R-CV1 | A nightly is a tag of 2 forms | Also a twin: a nightly tag + `-safe` (Q277-15). A twin is never the plain nightly | 277a |
| R-CV2 | Asset prefix `roc_nightly-<target>-`, end `.tar.gz`/`.zip` | Twin: the same prefix, end `-safe.tar.gz`/`-safe.zip`. A plain id never takes an asset that ends with `-safe.<ext>` | 277a |
| R-CV6 | First-seen row by tag and target | No rule change: the twin tag is its own key. A test only | 277a |
| R-LY1 | `toolchains/<id>/` | `<id>` can be a twin id | 277a |
| R-LY3, R-LY4 | `config.toml` keys, priority | The setting key, and its environment variable (Q277-1) | 277b |
| R-NS1, R-NS3, R-NS4 | Lines, the switch, named compilers | A twin is its own line (R-IK9). Automatic choices never pick it (U6). The switch: Q277-12 | 277b |
| R-SO1 to R-SO7, R-SO9, R-SO10 | Selection ranks | The setting maps the selected compiler to its twin (Q277-2, Q277-3, Q277-4, Q277-5) | 277b |
| R-SO12 to R-SO15, R-SO19, R-SO24 | Downloads, held compiler, default | The twin download is required. Default: Q277-8, Q277-9. Held compiler: Q277-6 | 277b |
| R-SC10 to R-SC13 | Prefixes | Q277-10 | 277a |
| R-SL7, R-CH8 | `@latest`, `@-N`, `@+N` | Never a twin (U6). Under the setting: Q277-13 | 277b |
| R-RU1, R-RU2, R-RR1, R-ST16, R-CS2 | `update`, `remove`, `setup`, `default` | Q277-8, Q277-9, Q277-13 | 277b |
| R-CS1, R-U1 | `tln roc use` | Never writes a twin (F4): Q277-7 | 277a |
| R-GC5 | Toolchain keep rule | Q277-14 | 277c |
| R-C7 | `min-release-age` | Q277-12 | 277b |
| R-DL2 to R-DL4 | Consent | A twin is a compiler download. Named: R-DL4 as today. Mapped: required (R-DL2) | 277b |
| R-PX2, R-PX4 | Proxy dispatch | Applies the map, cost target kept | 277b |
| R-PUB3, R-SH3, R-AP71 | What is shared and published | Q277-16 | 277c |
| R-EP1, R-EP6, R-MX16 (client), `Matrix`, `Epochs` | One line at a time (269a3) | The twin line is its own line: no run, epoch or inference across plain and twin | 277c |
| R-TF8 | Unknown values | A test of the older `tln` cases (section 6) | 277c |

New rule group (proposed name, the human decides): R-SF1 to R-SFn, one row for each answered question of section 8.

## 3. The setting (proposal of the lead, put as the recommended option of Q277-1 to Q277-5)

```mermaid
flowchart LR
  R["Resolution 13 selects id X (ranks 1 to 7)"] --> S{"setting on?"}
  S -->|no| P["run X"]
  S -->|yes| K{"kind of X"}
  K -->|"nightly or release (code 0, 1)"| T{"twin X-safe exists for host?"}
  K -->|"git, link, copy, user channel"| L["Q277-4"]
  K -->|"already a twin"| P2["run X"]
  T -->|yes| D["run X-safe (download: required, R-DL2)"]
  T -->|no| E["stop (Q277-3), never the plain build"]
```

| Item | Proposal |
| --- | --- |
| Where | `config.toml` only (machine). Projects and header pins do not change |
| What | Runs the twin of whatever compiler Resolution 13 selects |
| Named one-off | `roc +<tag>-safe`, `ROC_TOOLCHAIN=<tag>-safe`, `tln roc install <tag>-safe`, `tln roc remove <tag>-safe` |
| No twin | A stop with a clear text. Never the plain build in silence |
| Pins | The setting never writes a `-safe` text (F4). A pin that Talon writes is the plain id |

## 4. Scope by area

| # | Area | Behaviour (recommended reading; a question id where the design must decide) | Part | Start |
| --- | --- | --- | --- | --- |
| A1 | Id parse | `Pin.twin_of(plain) -> Str` and `Pin.plain_of(id) -> Try(Str, [NotTwin])`. A twin id is a plain nightly tag + `-safe` (Q277-15). `X.Y.Z-safe`: Q277-17. `Pin.line` (staged in 269a2) gets `NightlySafe` and `StableSafe`; ids of 2 lines have the order `Apart` | 277a | NOW after 269a2 |
| A2 | Id print | The id text is the tag text, as for a plain nightly. The numeric R-IK9 id is in D1 only and never in the client | 277a | NOW |
| A3 | Dir name | `toolchains/<plain tag>-safe/`, lock `<id>.lock`, `.talon.json` as a plain nightly (sha256 source `github-digest` or `registry`). No new `.talon.json` field | 277a | NOW |
| A4 | List, `direct` | The GitHub list of `roc-lang/nightlies` gives a twin row for each `-safe` tag. A `-safe` tag is never the row of the plain id (the active guard in `NightliesTest` stays) | 277a | NOW after 269b1 |
| A5 | List, registry | A row of `GET /v1/toolchains` with tag `X-safe` is the row of the twin. It is never a target of `X`. A plain row with no twin row, or the reverse, is as it is (267 section 9). "Not listed" (Q647, Q651 D) is per id: a twin not listed while its plain is listed is "not listed" for the twin | 277a | after 269d1 and slice 278 |
| A6 | Asset rule | R-CV2 change of section 2. Exactly one asset per host, else not a candidate | 277a | NOW |
| A7 | First seen (R-CV6) | Keyed by the twin tag and target. A plain row and a twin row never conflict | 277a | NOW |
| A8 | Install | `tln roc install X-safe`: named download (R-DL4), digest check (R-CV4), log check when listed (Q647). Default: Q277-9 | 277a | NOW |
| A9 | Remove | `tln roc remove X-safe` removes only the twin. R-RR1 does not apply when the default is a plain id (Q277-8) | 277a | NOW |
| A10 | Prefixes | Q277-10 | 277a | Q |
| A11 | Bad places | Header pin `X-safe`: exit 19 in `tln` and in the proxy (F4, 269a B8). `.roc-version` and `[toolchain] roc`: Q277-11. `tln roc use X-safe`: Q277-7. `tln roc default X-safe`: Q277-8 | 277a | partly NOW (header pin) |
| A12 | Selection with the setting | Section 3, Q277-2 to Q277-5 | 277b | Q |
| A13 | `@latest`, steps, `update`, `upgrade`, `init`, `setup`, R-SO14 | Choose a plain id, as today (U6). With the setting the run maps it; `update` installs: Q277-13 | 277b | Q |
| A14 | Held compiler, probes | Q277-6 | 277b | Q |
| A15 | Age, switch, snapshot | Q277-12 | 277b | Q |
| A16 | Consent | A mapped twin that is not installed is a required download (R-DL2). Prompt R-NI5 names the twin id. `TALON_AUTO_INSTALL` as today. The setting is no consent | 277b | after Q277-2 |
| A17 | Proxy | Map in the pure selection step (no file read more than today: one `list_dirs` of `toolchains/` is already done). `.last-use` of the twin. R-PX5 patches as today | 277b | after Q277-2 |
| A18 | Facts, `compat.db` | Keyed by the twin id. Evidence of a twin reads twin facts only (U4). Twin line apart from the plain line in `Matrix` and `Epochs` (269a3) | 277c | after 269a3 |
| A19 | Share, publish | Q277-16 | 277c | Q |
| A20 | GC | Q277-14 | 277c | Q |
| A21 | Output | `tln roc list`, `tln why`, notes: section 5 (TW24) | 277c | review |
| A22 | Older `tln` | Section 6 | 277c | test only |
| A23 | User channels | The setting and a user channel: Q277-4. A channel build has no twin. RQ19 (refuse `roc channel add x roc-lang/nightlies`, F29) stays open in 269 | 277b | Q |
| A24 | `roc` on `PATH` | Q277-5 (setting on), Q277-6b (F31, setting off) | 277b | Q |

## 5. Output (proposed, R-OUT2: human text and `data` fields, TW24)

| Case | Text or field |
| --- | --- |
| `tln roc list`, KIND column | `nightly-safe` (`stable-safe` later). `--json`: `"kind":"nightly"` stays (R-TF2: no new enum word) and a new member `"twin_of":"<plain id>"` |
| `tln roc list`, with the setting | One line before the table: `safe-roc = true (config.toml): runs use the -safe twin of the selected compiler` |
| `tln why` (compiler part) | `roc: nightly-2026-11-30-67e986d-safe, the -safe twin of nightly-2026-11-30-67e986d (header pin, main.roc:3); safe-roc = true in config.toml` |
| No twin (Q277-3, exit 10) | `nightly-2026-10-14-38a3029 has no -safe build for linux_x86_64, and safe-roc = true (config.toml). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0.` |
| Header pin `X-safe` (exit 19) | `<file>:<line>: the roc pin X-safe names a -safe build, and roc reads only the plain id. Pin X. To run the -safe build, set safe-roc = true in config.toml.` |
| `tln roc use X-safe` (exit 2, if Q277-7 (a)) | `X-safe is a -safe build, and a header pin cannot name it. Run: tln roc use X, and set safe-roc = true in config.toml.` |
| `tln roc default X-safe` (exit 2, if Q277-8 (a)) | `X-safe is a -safe build, and default-roc names a plain compiler. Run: tln roc default X, and set safe-roc = true in config.toml.` |
| Named twin install, no default (if Q277-9 (a)) | `note: X-safe is installed and is not the default. To run -safe builds, set safe-roc = true in config.toml.` |
| Local build under the setting (if Q277-4 (b)) | `note: link-mine has no -safe build; it runs as it is (safe-roc = true)`. `tln` commands only, never the proxy |

All names (`safe-roc`, `TALON_SAFE_ROC`, `twin_of`) follow Q277-1.

## 6. What an older `tln` does

| Item | v0.0.1 | 0.0.2 before 277 (HEAD) | Source |
| --- | --- | --- | --- |
| Dir `toolchains/X-safe/` | Not a compiler dir (`Pin.is_id` false): not listed, not selected, not removed by GC | Same (R-GC5: unknown form) | `git show v0.0.1:cli/lib/Compiler.roc:246` |
| The setting key in `config.toml` | Warning `unknown key safe-roc`, and the PLAIN build runs | Same (R-TF4) | `v0.0.1 ConfigToml.roc:16` |
| `TALON_SAFE_ROC` | Ignored, no warning | Same | |
| `default-roc = "X-safe"` (only if Q277-8 (b)) | Exit 19 for each command (bad form) | Exit 19 with the R-TF8 hint | |
| `compat.db` rows with a twin id | Never read for a plain id | Same | |
| A repair to an older `tln` (R-S4) | Runs the plain build with one warning: a silent loss of the protection except for that warning. Release note line (proposal): `tln 0.0.2 can run the -safe compiler builds (safe-roc). An older tln ignores the setting and runs the plain build.` | | |

## 7. Frozen tests (`research/slice-269a/frozen-safe/`) that can be revived

| Frozen item | Revive as | Change |
| --- | --- | --- |
| `rl2-project-p5` (header pin `...-safe`) and its calls | `proxy/rl2-bad-pin` p5 | Exit 19, the new text of section 5. Nothing runs, also with the setting on |
| `rl2-project-p11` (`.roc-version` `...-safe`) and its calls | `proxy/rl2-bad-pin` p11 | Only if Q277-11 (a): exit 19 with the new text |
| `rl3-bad-pin-outranked` `-safe` parts | `proxy/rl3-bad-pin-outranked` | `roc +X-safe` and `ROC_TOOLCHAIN=X-safe` now RUN the twin (named), and outrank a bad pin |
| `rl6-safe` (install, default, remove of `X-safe`: exit 2) | `roc/sf1-named-twin` (new name) | `install` works (a list with plain and twin, the twin dir, `.talon.json`, first-seen row); `remove` works; `default` per Q277-8; the plain default guard stays |
| `L0-safe-rows.roc.txt`: `Pin.is_id("X-safe")` false | `PinTest` | Splits: a twin is a name (ranks 1, 2, install) and never a pin. Needs a function pair (`Pin.is_name`, `Pin.is_pin`, names proposed) |
| `L0-safe-rows.roc.txt`: `Pin.line("X-safe") == Other` | `PinApart.roc.txt` | `NightlySafe` |
| `L0-safe-rows.roc.txt`: `version_file`, `toolchain_of`, `LockedTest` texts | `CompilerTest`, `LockedTest` | New texts of section 5; `ROC_TOOLCHAIN` now accepts |
| Active guard `NightliesTest` (a `-safe` row or asset is never the plain id's) | stays | none |

## 8. Questions (TW17: stop that part until answered)

| Id | Question | Options | Recommendation | Blocks |
| --- | --- | --- | --- | --- |
| Q277-1 | Name and sources of the setting | (a) `safe-roc = true` in `config.toml`, environment `TALON_SAFE_ROC=0/1` above it (as R-NS8 over R-NS10); `talon.toml` never sets it. (b) `safe = true`. (c) `roc-build = "safe"` (a word, open for later flavors). (d) as (a) and also `talon.toml` | (a). The name sits next to `default-roc`. The variable gives a one-run way out (the no-twin text names it). A project must not turn the protection off for a machine, and a team gets a twin per machine | 277b |
| Q277-2 | Which ranks the setting maps | (a) All 7. (b) Ranks 3 to 7; ranks 1 and 2 (`roc +X`, `ROC_TOOLCHAIN=X`) are named and run exactly X (as R-NS4). (c) All 7, and `TALON_SAFE_ROC=0` is the only way to the plain build | (b): a typed id is the user's choice for one run, as R-NS4. A header pin (rank 3) is the text of other people, so it is mapped | 277b |
| Q277-3 | Setting on, the selected compiler has no twin for the host (0.1.0, a nightly before 2026-11-07, a twin not yet listed or published, `--snapshot log:N` hides it, no asset) | (a) Stop, exit 10 (`no_tuple`, as R-NS2), nothing runs; the text names the id, the host, the setting and its source, and 2 fixes. (b) The plain build with a warning. (c) Exit 13 | (a). The lead's proposal: never the plain build in silence. Exit 10 is the code of "no compiler that the settings admit" | 277b |
| Q277-4 | Setting on, the selected compiler is a local build (`git-*`, `link-*`, `copy-*`) or a user-channel build: there is no twin | (a) Stop as Q277-3. (b) It runs as it is; a note in `tln` commands, none in the proxy. (c) (b) for `git-*`, `link-*`, `copy-*`; (a) for a user channel | (b): the user made or chose that build by name; the setting is about the official lines (R-IK9 codes 0 and 1) | 277b |
| Q277-5 | Setting on, rank 7 selects a `roc` on `PATH` (id X) | (a) The `PATH` file never runs; Talon runs `X-safe` from `toolchains/` (a required download). (b) The `PATH` file runs, with a warning. (c) (a), but the `PATH` file runs when its sha256 is the sha256 of the `roc` of an installed `X-safe` | (a) for 0.0.2. (c) later: it needs the binary sha256 in `.talon.json` (the registry has the archive sha256 only) | 277b |
| Q277-6 | Setting on: which compiler does a command hold and probe (R-SO19: `install`, `add`, `update`, `upgrade`, `verify`, `probe`, `outdated`)? | (a) The twin: probes run on `X-safe`, facts go to the twin id, evidence is twin facts only (U4), a candidate needs a twin for the host; the pin that Talon writes is the plain id. (b) The plain build: commands check and probe X; only runs (proxy, `run`, `x`) use the twin. (c) (b), and a fail on the twin at run time is the user's report | (a): U5 says that the client probes a twin itself, and the run compiler must be the checked one. Cost: no bot facts for twins, so each pick probes locally, on a slower build | 277b |
| Q277-6b | Setting off, F31: a twin on `PATH` reports the plain id, so its facts go to the plain key (a twin panic is a crash that the plain build does not have) | (a) Accept and document (269a RQ11 (a)). (b) Facts of a rank-7 `PATH` compiler are never shared or published (needs a source column in `compat.db`). (c) Record the binary sha256 of each install and compare | (a) for 0.0.2, as RQ11 | none (doc) |
| Q277-7 | `tln roc use X-safe` | (a) Exit 2, nothing written, the text names `tln roc use X` and the setting. (b) Write the plain pin X with a note | (a): (b) writes something the user did not type | 277a |
| Q277-8 | `tln roc default X-safe`, and a twin as `default-roc` | (a) Exit 2 with a hint to the setting; `default-roc` is always a plain id. (b) Allowed: the default can be a twin, and R-RU2, R-RR1, R-SO24 and GC follow it | (a): one way to run twins for the machine; an older `tln` gives exit 19 on a twin default for every command (section 6) | 277a |
| Q277-9 | Does a twin install set the default when none is set (R-SO15, R-SO24)? | (a) A named install (`tln roc install X-safe`) sets none, with a note (as R-CH15). An install for a run under the setting sets `default-roc` to the plain id X (not installed: R-SO24 case 4). A twin does not count as "a nightly or release is installed" for R-SO24. (b) Both set the plain id. (c) Both set the twin (needs Q277-8 (b)) | (a) | 277a, 277b |
| Q277-10 | Prefixes (R-SC10, R-SC11): `nightly-2026-11-30` with X and X-safe installed | (a) A prefix matches plain ids only; a twin needs its full id. (b) Both match: an ambiguous-prefix error. (c) A prefix that ends with `-safe` matches twins only | (a): the twin is a named choice, so it is always typed in full. The exact id X stays exact (it is a prefix of X-safe) | 277a |
| Q277-11 | `.roc-version` and `[toolchain] roc` (`=X-safe`, `>=X-safe`) with a twin id | (a) Exit 19 with one text that names the setting, as a header pin. (b) `.roc-version` allowed (roc does not read it) | (a): both are project files that travel with the code, as a pin; the twin is a machine choice (U6) | 277a |
| Q277-12 | A mapped twin and the gates: `min-release-age`, the `nightly` switch, the class "named or automatic" of Q647 (GitHub with a note, or registry only) | (a) The twin takes the decision of its plain (age, switch, class); only its own row decides "listed" and `--snapshot`. (b) Own age (10 s younger), and always "automatic" (registry only) | (a): the map is no new choice; the 10 s gap must not hide a twin for 2 days after its plain one | 277b |
| Q277-13 | Setting on: `tln roc update`, `upgrade roc`, `init`, `setup`, R-SO14 | (a) They choose and write plain ids as today; a download for the work of the command is the twin only (not the plain one); `roc update` installs the twin of the new newest plain and moves the default to the plain id. A plain candidate with no twin for the host is skipped. (b) They install both builds. (c) As today; the twin comes at the first run | (a) | 277b |
| Q277-14 | GC (R-GC5) of a twin | (a) A twin is kept when its plain id is kept (the default, a project pin) or by its own last use, whatever the setting is now. (b) Only when the setting is on | (a): a toggle of the setting must not cost a 95 MB download | 277c |
| Q277-15 | The plain part of a twin id | (a) Any nightly tag that R-CV1 reads (2 forms) + `-safe`. (b) The ISO form only (every upstream twin has it) | (a): one parse (the plain parse + the suffix); no month-name twin exists, so both give the same list | 277a |
| Q277-16 | Facts of a twin: share (`probe --share`, hints) and `tln publish` | (a) Local only in 0.0.2 (as R-CH16). (b) Sent when the list of this run has the twin row (269a RQ16 (a)) and the Worker accepts twin facts (slice 278); else local. (c) Always sent | (b), with (a) until slice 278 is deployed. U3 and U4 say the registry keeps twin facts, and with no bot (U5) only clients give them | 277c |
| Q277-17 | `X.Y.Z-safe` (a stable twin text, code 3; no upstream form, F5) | (a) Refuse with one clear text in 0.0.2 (exit 2 or 19 by place). (b) A stable twin id now, listed from `roc-lang/roc` when one appears (asset form unknown). (c) A prerelease of 269a B9 (`-safe` is semver pre text) | (a): (c) gives a prerelease that the registry P field (alpha, beta, rc) cannot hold; (b) guesses an upstream form | 277a |

## 9. Tests (red), for the test agent

| Layer | Case | Checks | Part |
| --- | --- | --- | --- |
| L0 | `PinTest`: `twin_of`, `plain_of`, both nightly forms (Q277-15), `X.Y.Z-safe` (Q277-17), `X-safe-safe` and `Xsafe` are not twins; `Pin.line` of a twin; `order` of X and X-safe is `Apart` | A1 | 277a |
| L0 | `NightliesTest`: GitHub rows and registry rows with X and X-safe: 2 ids, 2 assets; a twin with no plain row; a plain row with no twin; a twin release with 2 `-safe` assets for a host is no candidate; a plain release never takes a `-safe` asset (guard, active) | A4 to A6 | 277a |
| L0 | `NightliesTest` prefix: X and X-safe installed (Q277-10) | A10 | 277a |
| L0 | `LockedTest`, `CompilerTest`: header pin, `.roc-version`, `[toolchain] roc`, `ROC_TOOLCHAIN`, `roc +` with a twin (revived rows, new texts) | A11 | 277a |
| L0 | `CompilerTest` `select` with the setting: each rank (Q277-2), no twin (Q277-3), a local build (Q277-4), `PATH` (Q277-5), `TALON_SAFE_ROC=0` over `config.toml` | A12 | 277b |
| L0 | `CompilerTest`, `ManageTest`: `newest_installed`, R-RR1, R-SO24 case 3 never give a twin; `@latest`, `@-1` never give a twin | A13, U6 | 277b |
| L0 | `MatrixTest`, `EpochsTest`: a pass on X never gives a fact on X-safe, and the reverse; an epoch never covers both lines | A18, U4 | 277c |
| L0 | `PublishTest`, share filter: twin facts per Q277-16 | A19 | 277c |
| L0 | `GcTest`: the twin of the default and of a pinned plain id is kept (Q277-14) | A20 | 277c |
| L2 | `roc/sf1-named-twin` (revived `rl6-safe`): `install X-safe` (`direct` list with both), the dir, `.talon.json`, the first-seen row of the twin tag; `remove X-safe`; `default X-safe` (Q277-8); `use X-safe` (Q277-7) | A3, A7 to A9, A11 | 277a |
| L2 | `proxy/rl2-bad-pin` p5, p11; `proxy/rl3-bad-pin-outranked` twin rows (revived) | A11 | 277a |
| L2 | `proxy/sf2-setting-maps`: setting on, pin X, X-safe installed: the twin runs (the exec path in `calls.log`), `.last-use` of the twin | A12, A17 | 277b |
| L2 | `proxy/sf3-no-twin`: setting on, pin of a nightly before 2026-11-07: exit 10, no child; `TALON_SAFE_ROC=0` runs X | Q277-3 | 277b |
| L2 | `proxy/sf4-twin-download`: setting on, X-safe not installed, `TALON_AUTO_INSTALL=no`: exit 13, the text names X-safe; `=yes`: the twin is downloaded, never X | A16 | 277b |
| L2 | `roc/sf5-update-safe`: setting on, `roc update`: installs the twin, the default is the plain id (Q277-13) | A13 | 277b |
| L2 | `registry/sf6-twin-rows`: rows of X and X-safe; the twin not listed under an automatic choice | A5, Q277-12 | 277b |
| L2 | `publish/sf7-twin-facts` | Q277-16 | 277c |
| L2 | `roc/sf8-list-why`: `roc list` (text and `--json`), `why` (section 5) | A21 | 277c |
| L3 | `compilers/sf9-safe-setting` (2 fake `roc` binaries that print the same plain id and a different marker): with the setting the twin runs; without it the plain one | A12 | 277b |

Old tests that assert the old rule: `ChannelreleaseTest.roc:63`, `:162` (`parts_of` of a `-safe` tag is `Err(NotNightly)`: stays for `parts_of`, a new twin parse is added), `ChannelidTest.roc:45` (stays: a user-channel id with `-safe` is not an id). The test agent searches `-safe` in `tests/` before the hand-off.

## 10. Mutation targets (about 8, TW: tricky only)

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | A plain fact counts for its twin (or the reverse) | `MatrixTest`, `EpochsTest` |
| M2 | A twin row of the list is taken as the plain id | `NightliesTest`, sf6 |
| M3 | A plain id takes the `-safe` asset | `NightliesTest` |
| M4 | Setting on, no twin: the plain build runs | sf3 |
| M5 | The setting maps ranks 1 and 2 (or not, by Q277-2) | `CompilerTest`, sf2 |
| M6 | A prefix selects a twin | `NightliesTest` prefix |
| M7 | `@latest`, `update` or R-SO24 picks a twin with the setting off | `CompilerTest`, `ManageTest` |
| M8 | Talon writes a `-safe` pin (`use`, `upgrade` under the setting) | sf1, sf5 |
| M9 | GC removes the twin of the default | `GcTest` |
| M10 | Twin facts are sent when the list of the run has no twin row | sf7 |

## 11. Size and order

| Part | What | Size | Waits for |
| --- | --- | --- | --- |
| 277a | Id, list, asset, first seen, install, remove, prefixes, bad places, revived frozen tests | M (about 250 lines) | 269a2 (`Pin.line`), 269b1 (list reader); Q277-7, -8, -9 (named part), -10, -11, -15, -17; registry rows: 269d1 and slice 278 |
| 277b | The setting, selection, proxy, consent, held compiler, `update` | M (about 300 lines) | 277a; Q277-1 to -6, -9, -12, -13 |
| 277c | Facts, share and publish, GC, output, older `tln` checks | S to M (about 200 lines) | 277b, 269a3, slice 278; Q277-14, -16 |

Each part is under the TW19 limit. 277a can start on the `direct` path when its questions are answered; the registry rows wait for registry slice 271 (the Worker lists release tags and twins, and must not count a twin row as a missing target of the plain tag, 267 section 8) and slice 278 (Design Q663: a publish skips a twin fact with no toolchains row and counts it; a bot row for a twin is allowed, only the sweep list keeps the bot from building twins).

## Disputes (from the code agent)

## Verify results

## Answer of the user (2026-12-02): plain rows for a twin

Design Q663 parts 4 and 5: a twin uses its own evidence where present, else the rows of its plain compiler. The user wants the twin window and the plain window in ONE registry request ("batched into one, one way or another"): a list of windows in `compilers` (an additive /v1 change, registry slice, TalonRegistry). The registry path of 277 waits for it.

User, 2026-12-02 (Design Q667): no fallback to two requests and no backward compatibility with an older Worker ("there should not be an older server"). tln sends one request with a list of windows; registry slice 283 must be live before tln 0.0.2.
