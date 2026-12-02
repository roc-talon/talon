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

## 9a. 277a tests (test agent, 2026-12-02)

State: tests (red). All Q277-1 to Q277-18 take the recommended option. Plain rows for a twin (Q663, Q667) are 277b/277c and not tested here. Prototype tool: `research/slice-277a/` (`gen_cases.py`, `README.txt`).

### Signatures for the code agent (new, in `cli/lib/Pin.roc`)

| Function | Signature | Meaning |
| --- | --- | --- |
| `Pin.twin_of` | `Str -> Try(Str, [NoTwin])` | A plain nightly id (both tag forms, R-CV1) gives `Ok(id-safe)`. A release, a prerelease, a user build, a local build, a twin, a prefix and the empty text give `Err(NoTwin)` (Q277a-1 (b)) |
| `Pin.plain_of` | `Str -> Try(Str, [NotTwin])` | A twin id (a nightly tag of Q277-15 (a) and `-safe`, in either tag form) gives the plain id with the same form. A plain id, `X-safe-safe`, `Xsafe`, `X-Safe`, a prefix or a date with no sha plus `-safe`, `X.Y.Z-safe` (Q277-17 (a)), a user build, a local build and the empty text give `Err(NotTwin)` |
| `Pin.is_name` | `Str -> Bool` | A text a user can type as a full compiler id: `Pin.is_id` or a twin id. `Pin.is_id` stays false for a twin (F4: a twin is never a pin) |
| `Pin.line` | `Str -> [Nightly, Stable, User(Str), NightlySafe, StableSafe, Other]` | A twin id is `NightlySafe`. `StableSafe` is made by no text in 0.0.2 (Q277-17 (a)). `X.Y.Z-safe` is `Other` and `Pin.is_id`, `Pin.is_name`, `Pin.has_source` are false for it |
| existing | `Pin.is_nightly`, `Pin.selectable` | False for a twin. `Pin.has_source`, `Nightlies.repo_of`: true, `roc-lang/nightlies` for a twin |
| existing | `Pin.order`, `Pin.same_id` | Twin against plain: `Apart`, not the same id. A twin in the 2 tag forms: `Same`, one id. 2 twins: the order of their plain nightlies (Q277a-2 (a)) |

Other behaviour the tests demand:

| Area | Behaviour |
| --- | --- |
| `Nightlies.releases` | A `-safe` tag is the row of the twin id. Its asset: the host prefix `roc_nightly-<target>-` and the end `-safe.tar.gz` (`-safe.zip` for Windows). A plain id never takes an asset that ends with `-safe.<ext>`. A twin with 2 assets of the host: `Several(2)`. A twin with only a plain-named asset: `NoAsset`. A draft twin and `X-safe-safe` are skipped. The row of a twin has its own `published_at`, size and digest |
| `Nightlies.tag_release` | The answer of the plain tag for the name `X-safe` (and the reverse) is `BadAnswer` |
| `Nightlies.pick` (prefix, Q277-10 (a)) | A prefix matches plain ids only. The exact id of X stays exact. The exact twin id and the other tag form of a twin give the twin. `X-`, `X-s`, `X-saf` match nothing. With only the twin installed, a date prefix and the plain id match nothing |
| Header pin, `.roc-version`, `[toolchain] roc` (`=X-safe`, `>=X-safe`) | Exit 19, one text that names the setting (section 5 and 9a texts below). `X-safe-safe` and `X.Y.Z-safe` keep the text "is not a full compiler id" |
| `ROC_TOOLCHAIN=X-safe`, `roc +X-safe` | A name: accepted, the twin runs, outranks a bad header pin. `X-safe-safe` and `X.Y.Z-safe`: exit 2 "is not a full compiler id" |
| `roc install X-safe` | Reads the GitHub list, downloads `...-safe.tar.gz`, installs `toolchains/X-safe/`, writes the first-seen row of the twin tag, sets no default, prints a note |
| `roc remove X-safe` | Removes only the twin. The plain X and the default stay |
| `roc default X-safe`, `roc use X-safe` | Exit 2 before any list or project read (as the frozen `rl6-safe`, and as `roc use link-dev`), nothing written |
| `X.Y.Z-safe` at `install`, `default`, `remove` | Exit 2, one text, before any list or request |

### Tests

| # | Level | Test | Rules | State |
| --- | --- | --- | --- | --- |
| T1 | L0 | `SafeTwinTest` 1: `twin_of`, `plain_of` (25 rows, `twin_of` gives `Try`) | A1, R-CV1, R-IK9, Q277-15, Q277-17 | red (missing functions) |
| T2 | L0 | `SafeTwinTest` 2: `Pin.line`, `is_nightly`, `is_id`, `is_name`, `has_source`, `selectable` of a twin | A1, R-CH5, F4, U6, Q277-17 | red |
| T3 | L0 | `SafeTwinTest` 3: `Pin.order`, `Pin.same_id` plain against twin, twin in 2 forms, 2 twins in order (Q277a-2) | A1, R-NS1, R-CV1 | red (2 rows: twin in 2 forms) |
| T4 | L0 | `SafeTwinTest` 4: `Nightlies.releases`, 14 rows (2 ids, 2 assets, windows zip, no windows arm64, twin only, plain only, 2 assets, plain-named asset, no host asset, plain with twin asset (guard), plain with only a twin asset (guard), month name, draft, `-safe-safe`) | A4, A6, R-CV2, R-DI3 | red (rows for the twin), guard rows green |
| T5 | L0 | `SafeTwinTest` 5: digest and size of twin and plain apart, twin with no digest | A4, R-CV3, R-CV4 | red |
| T6 | L0 | `SafeTwinTest` 6: `tag_release` of a named twin, wrong-tag answers, `repo_of` | A4, A8, Q647, R-CV1, U3 | red |
| T7 | L0 | `SafeTwinTest` 7: `Nightlies.pick` with X and X-safe (12 rows) | A10, R-SC10, R-SC11, R-CV1, Q277-10 | red (8 rows) |
| T8 | L0 | `SafeTwinTest` 8: `Locked.read` header pin | A11, F4, Q650 D11, Q277-11, Q277-17 | red |
| T9 | L0 | `SafeTwinTest` 9: `Compiler.version_file`, `Compiler.toolchain_of` | A11, R-SO2, R-SO5, Q277-11, Q277-17 | red |
| T10 | L0 | `SafeTwinTest` 10: `Intent.read` `[toolchain] roc` `=X-safe`, `>=X-safe` | A11, Q277-11, R-TF8 | red |
| T11 | L0 | `NightliesTest` (269a4 guard, line 552): `picked_safe` looks only at rows of the plain id, because the twin row has the `-safe` asset on purpose. The meaning of the guard is the same | A6 | green |
| T12 | L2 | `roc/sf1-named-twin`: install X-safe (list with both), second install, remove X-safe; X and the default stay | A3, A8, A9, R-CV2, R-RR1, Q277-8, Q277-9 | red |
| T13 | L2 | `roc/sf2-twin-default-use`: `default X-safe`, `use X-safe` exit 2 with the texts; the date prefix gives the plain id | A9, A10, A11, Q277-7, Q277-8, Q277-10 | red |
| T14 | L2 | `roc/sf3-twin-no-default`: named install with no default sets none, note | A8, Q277-9, R-SO24 | red |
| T15 | L2 | `roc/sf4-auto-never-twin`: the list has X-safe as the newest tag: `@latest` installs X, the date prefix names X | A4, A10, U6 | green (guard: must stay green) |
| T16 | L2 | `roc/sf5-first-seen-twin`: first-seen row of the twin tag with another sha256 gives exit 16 for the twin; a plain row with another sha256 does not stop the twin | A7, R-CV6, U4 | red |
| T17 | L2 | `roc/sf6-release-twin-text`: `X.Y.Z-safe` at install, default, remove: exit 2, one text, no request | A11, Q277-17 | red |
| T18 | L2 | `proxy/sf7-bad-pin-twin`: header pin and `.roc-version` with a twin: exit 19, nothing runs; guard p3: the plain pin runs | A11, F4, Q277-11 | red (p1, p2), p3 green |
| T19 | L2 | `proxy/sf8-named-twin-runs`: `roc +X-safe` and `ROC_TOOLCHAIN=X-safe` run the twin and outrank a bad pin; a plain pin runs the plain compiler | A11, R-SO1, R-SO2 | red (exit 13 and exit 2 today) |

Revived frozen tests (section 7): `rl2-project-p5` and `p11` are `sf7` (a new case, so the `rl2-bad-pin` of 269a4 stays untouched); `rl3-bad-pin-outranked` twin rows are `sf8`; `rl6-safe` is `sf1`, `sf2`, `sf6`; `L0-safe-rows` rows are T1, T2, T8, T9. Case ids: section 9 names `sf2` to `sf9` for 277b and 277c. The 277a cases took `sf1` to `sf8`; 277b and 277c start at `sf11` (the user, 2026-12-02: the ids `sf2` to `sf9` in section 9 are renamed to `sf11` and up). The old `rl2-bad-pin` and `rl3-bad-pin-outranked` are not edited.

The expected files of T12, T14, T16, T19 were made with a plain stand-in nightly and changed to the twin form (`research/slice-277a/README.txt`). T13, T17, T18 are written by hand from the design. T15 is baked from the code of today.

Mutation check of 277a: 10 mutants, 8 killed, gap tests G2 (2 twins of one day follow the times, Q277a-2, Q648) and G3 (`Pin.admits` with `Any` never admits a twin, U6, A1) are in `SafeTwinTest`.

### Deferred

| Row | Why | Needs |
| --- | --- | --- |
| A5 (registry list, "not listed" per id) | The registry client does not read `GET /v1/toolchains` for the twin tags yet | slice 269d1 and registry slice 278 |
| A8 "log check when listed (Q647)" for a twin | Same | 269d1, 278 |
| A2 (the numeric R-IK9 id is never in the client) | Nothing to test: no function makes it. The L0 rows show that the id is the tag text | none |
| `--json` of the refusals | The envelope of an error is as for each exit 2 or 19 today | none |

### Questions (TW17), all answered by the user 2026-12-02 (see the end of this file: Q277a-1 (b), Q277a-2 (a), Q277a-3 (a))

| Id | Question | Options | Recommendation | Blocks |
| --- | --- | --- | --- | --- |
| Q277a-1 | `Pin.twin_of(id)` for an id with no twin (a release, a user build, a local build, a twin) | (a) The id and `-safe` for any text (a pure string function). (b) `Try(Str, [NoTwin])` | (b) is safer, but the doc (A1) gives `-> Str`. Pick (a) and let the caller check `Pin.line(id) == Nightly` | not tested, the code agent waits for the answer |
| Q277a-2 | The order of 2 twins (one line `NightlySafe`) | (a) As 2 plain nightlies (date, times, sha). (b) `Apart` | (a): a line has its own order (Q648). Needed by 277c (`Matrix`, `Epochs`) | not tested here |
| Q277a-3 | When does the note of Q277-9 (a) print? | (a) After each named twin install that downloads (also when a default is set). (b) Only when no default is set. (c) Also for "already installed" | (a). The tests sf1, sf3, sf5 expect it after each download, never at "already installed" | T12, T14, T16 follow (a) |

### Proposed texts (TW24), added to section 5

| Case | Text |
| --- | --- |
| Header pin `X-safe` (exit 19) | As section 5, with the id: `<file>:<line>: the roc pin X-safe names a -safe build, and roc reads only the plain id. Pin X. To run the -safe build, set safe-roc = true in config.toml.` (tested in T8, T18) |
| `.roc-version` with a twin (exit 19) | `<file>: .roc-version names the -safe build X-safe, and roc reads only the plain id. Use X. To run the -safe build, set safe-roc = true in config.toml.` (T9, T18) |
| `[toolchain] roc` with a twin (exit 19) | `tln: error[input]: <file>:<line>: toolchain.roc: '=X-safe' names a -safe build, and roc reads only the plain id. Use X. To run the -safe build, set safe-roc = true in config.toml.` No "A newer tln" line (T10) |
| `roc use X-safe`, `roc default X-safe` (exit 2) | As section 5 (T13). The check is before any list or project read |
| `X.Y.Z-safe` at install, default, remove (exit 2, Q277-17 (a)) | `tln: error[usage]: 0.1.0-safe is not a compiler id: a release has no -safe build. Use 0.1.0, or a -safe nightly.` (T17). A header pin, `.roc-version`, `ROC_TOOLCHAIN` and `[toolchain] roc` with such a text keep the text "is not a full compiler id" (T8, T9, T10) |
| Named twin install (Q277-9 (a)) | Stderr, after the download lines: `note: X-safe is installed and is not the default. To run -safe builds, set safe-roc = true in config.toml.` (T12, T14, T16) |
| Twin install, compat id | As a plain nightly (A3): `warning: the compat id of X-safe is not known: roc check touched no compat dir` when the fake check touches no dir |

Proposed rule group (human decides the name): R-SF1 header pin, R-SF2 `.roc-version`, R-SF3 `[toolchain] roc`, R-SF4 `use` and `default`, R-SF5 release twin text, R-SF6 named install and note, R-SF7 prefixes, R-SF8 asset rule.

### Coverage (`MISSING=1 scripts/rules.sh R-CV R-LY R-SC R-CS R-U`)

No row is missing: the output is the header line only (the groups of the 277a rows of section 2 have a test; the new tests name R-CV1, R-CV2, R-CV6, R-LY1 (through the `toolchains/X-safe/` rows), R-SC10 to R-SC12, R-CS1, R-U1 as well). Run results are in section "Verify results" after the code step.

## 9b. 277b tests (test agent, 2026-12-02)

State: tests (red). All Q277-1 to Q277-17 and Q277a-1 to Q277a-3 take the recommended or answered option. Q663 part 5 and Q667 (twin and plain evidence in ONE closure request, a list of 2 windows, no fallback) are read as: the window of a held twin is the list `[twin window, plain window]`. Slice 283 is in the code (`Closure.Request.compilers` is a list of windows). Prototype tools: `research/slice-277b/` (`gen_cases.py`, `fix.py`, `README.txt`). The L2 case ids are `sf11` to `sf16`, the L3 case is `sf17` (the ids `sf2` to `sf9` of section 9 are renamed, section 9a).

### Signatures for the code agent (new)

| Where | Signature | Meaning |
| --- | --- | --- |
| `cli/lib/SafeRoc.roc` (new module, exposed in `cli/lib/main.roc`) | `SafeRoc.Source : [Env, Config, Default]` | Where the setting comes from (for the texts) |
| `SafeRoc.env_of` | `List((Str, Str)) -> Try(Bool, [Unset])` | `TALON_SAFE_ROC`: `0`, `false` give `Ok(False)`; `1`, `true` give `Ok(True)`; any other value, an empty value and no variable give `Err(Unset)`; the first variable counts (as `Common.nightly_of`, R-EV4) |
| `SafeRoc.switch` | `{ env : Try(Bool, [Unset]), config : Try(Bool, [Unset]) } -> { on : Bool, source : SafeRoc.Source }` | Environment over `config.toml` over off (`Default`). `talon.toml` has no part |
| `ConfigToml.Config.safe_roc` | field `Try(Bool, [Unset])` | The key `safe-roc` of `config.toml`: a boolean, no unknown-key warning. Another type: exit 19, `<path>:<line>: safe-roc: must be true or false` and the R-TF8 hint. The literals of `Config` in `Base.roc` and `ResolveLoad.roc` get `safe_roc: Err(Unset)` |
| `SafeRoc.map` | `{ on : Bool, source : SafeRoc.Source, host : Str, selected : Base.Selected, installed : List(Str) } -> Try({ selected : Base.Selected, note : Try(Str, [None]) }, Fail)` | The pure selection step. Setting off, rank `Argument` or `Env`, an id that is a twin already: as it is. Else a nightly (`Pin.twin_of` is `Ok`) gives the twin: `state` `Installed` with the id of `installed` (`Pin.same_id`, so the other tag form is found) or `Missing` with the twin id (a required download, R-DL2). A rank-7 `PATH` compiler is mapped as the others: the file never runs. A local build (`git-`, `link-`, `copy-`) and a user-channel build run as they are, with `note` `<id> has no -safe build; it runs as it is (safe-roc = true)` (the proxy drops the note). A release or a prerelease (`Pin.has_source`, no nightly, no twin): `Err(SafeRoc.no_twin(...))` |
| `SafeRoc.no_twin` | `{ id : Str, host : Str, source : SafeRoc.Source } -> Fail` | Kind `NoTuple` (exit 10). Text in "Proposed texts". `id` is the PLAIN id. Also the failure of the download step when the list has no twin row for the host |
| `SafeRoc.missing` | `{ id : Str, rank : Base.Rank } -> Fail` | Kind `Consent` (exit 13), the refusal of a mapped twin that is not installed. As `Proxy.missing` with the words `, mapped by safe-roc` after the source |
| `SafeRoc.written` | `Str -> Str` | The pin that Talon writes: the plain id of a twin, any other id as it is |
| `SafeRoc.default_to_set` | `{ installed : Str, default : Try(Str, [Unset]) } -> Try(Str, [Keep])` | Q277-9 (a): the install for a run sets `default-roc` to the PLAIN id when none is set; a default that is set is `Err(Keep)` |
| `SafeRoc.update_pick` | `{ on : Bool, rows : List({ id : Str, published_at : U64 }), twins : List(Str) } -> Try({ default : Str, install : Str }, [NoCandidate, NoTwin(Str)])` | Q277-13 (a), Q277b-2 (a). `rows` are the allowed PLAIN rows. On: the newest row whose twin id is in `twins`; `install` is the twin, `default` the plain id. Off: the newest row for both. No row: `Err(NoCandidate)`. Rows, and none has a twin: `Err(NoTwin(<newest plain id>))`: exit 10 with `SafeRoc.no_twin` |
| `SafeRoc.gate_id` | `Str -> Str` | Q277-12 (a): the id whose gates (age, switch, class) decide for `id`: the plain id of a twin, else the id |
| `SafeRoc.age_time` | `{ id : Str, rows : List({ id : Str, published_at : U64 }) } -> Try(U64, [NoRow])` | The `published_at` that `Age.hides` reads: the row of `gate_id(id)`. A twin whose plain has no row: `Err(NoRow)` |
| `ClosureRequest.request`, `body` | unchanged signature | `window: Held(<twin id>)` gives `compilers: Ok([twin window, plain window])` (Q667: one request, 2 windows, the twin first). A plain or release id: one window as today |

Other behaviour the tests demand:

| Area | Behaviour |
| --- | --- |
| Proxy, setting on | Ranks 3 to 7 (and the pick of R-SO14) run the twin of the selected nightly; `.last-use` of the twin is written, never of X. Ranks 1 and 2 run X. `TALON_SAFE_ROC=0` runs X. The proxy reads no file beyond today's: the calls of a mapped run equal the calls of a plain run with the twin dir (`sf11`) |
| Download of a mapped twin | The twin is not on the first page of the direct list: ask `GET /repos/roc-lang/nightlies/releases/tags/<twin tag>`; exit 10 with `SafeRoc.no_twin` only when that answer is 404 or has no `-safe` asset for the host (Q277b-3 b) |
| Proxy, twin missing | `Proxy.want` as for any nightly (no consent from the setting): ask in a non-interactive run and `TALON_AUTO_INSTALL=no` give exit 13 with `SafeRoc.missing`; `yes` downloads the twin only. The list has no twin row: exit 10 with `SafeRoc.no_twin` (the calls are those of a pin that the list does not have: the list is read, then the failure) |
| Proxy, install for a run | When no default is set, `default-roc` becomes the plain id, not installed (R-SO24 case 4). The next run maps the default and needs no list |
| `tln roc update`, setting on | Installs the twin of the newest allowed plain nightly that has a twin; the default moves to the plain id; the lines are `installed <twin>` and `the default compiler moved from <old> to <plain>`; no `-safe` text is written; no note of Q277-9 (the install is not named) |
| Local build, `PATH` | `copy-*`, `git-*`, `link-*` run as they are (a guard, green today). The `PATH` file never runs under the setting (Q277-5 (a)) |

### Tests

| # | Level | Test | Rules | State |
| --- | --- | --- | --- | --- |
| T20 | L0 | `SafeRocTest` 1: `env_of` (8 rows) | Q277-1, R-EV4 | red (missing module) |
| T21 | L0 | `SafeRocTest` 2: `switch` (5 rows: env over config, config, default off) | Q277-1, R-LY4 | red |
| T22 | L0 | `SafeRocTest` 3: `ConfigToml.read` key `safe-roc` (true, false, unset, wrong type, line number, no warning) | Q277-1, R-LY3, R-LY4, R-TF4, R-TF8 | red (missing field) |
| T23 | L0 | `SafeRocTest` 4: `map` with the setting on, 15 rows: each rank, the other tag form, `Missing`, `PATH` (twin installed or not), the pick of R-SO14, a twin already | Q277-2 (b), Q277-5 (a), Q277-9, A12, A14, A24, R-SO1 to R-SO7, R-SO12, R-DL2 | red |
| T24 | L0 | `SafeRocTest` 5: `map` of local builds and a user-channel build (note text) | Q277-4 (b), A23, R-NS6 | red |
| T25 | L0 | `SafeRocTest` 6: `map` of a release and a prerelease: `NoTuple`; ranks 1 and 2 never stop; the source in the text; the setting off | Q277-3 (a), R-NS2, R-NS4 | red |
| T26 | L0 | `SafeRocTest` 7: `map` with the setting off, 5 rows (M5) | Q277-2, U6 | red |
| T27 | L0 | `SafeRocTest` 8: `no_twin` text, source `config.toml` and `TALON_SAFE_ROC=1` | Q277-3, A16 | red |
| T28 | L0 | `SafeRocTest` 9: `missing` text for 3 ranks | A16, R-DL2, R-NI5, R-DL10 | red |
| T29 | L0 | `SafeRocTest` 10: `Proxy.want` with a twin id (4 rows) | A16, R-DL8, R-DL9, R-DL10 | green guard (the module is red as a whole, the rows pass with the reference code) |
| T30 | L0 | `SafeRocTest` 11: `written` (5 rows) | Q277-6 (a), R-H6, M8 | red |
| T31 | L0 | `SafeRocTest` 12: `default_to_set` (4 rows) | Q277-9 (a), R-SO15, R-SO24 | red |
| T32 | L0 | `SafeRocTest` 13: `newest_installed`, `select` with only a twin installed, and a twin beside an older plain nightly | Q277-9 (a), R-SO24, U6 | green guard |
| T33 | L0 | `SafeRocTest` 14: `update_pick` (6 rows: the newest has no twin, has one, only the oldest, off, no row) | Q277-13 (a), R-RU1, R-RU2 | red |
| T34 | L0 | `SafeRocTest` 15: `gate_id`, and the class for the switch | Q277-12 (a), R-NS3 | red |
| T35 | L0 | `SafeRocTest` 16: `age_time` with `Age.hides` and the 10 s gap | Q277-12 (a), R-C7 | red |
| T36 | L0 | `SafeRocTest` 17: `ClosureRequest.request` and `body` of `Held(twin)`, a month name twin, a plain id, a release | Q663 part 5, Q667, R-AP16, R-AP83, R-IK9 | red (one window today) |
| T37 | L2 | `proxy/sf11-setting-maps`: pin X and default X run the twin and write its `.last-use`; `roc +X`, `ROC_TOOLCHAIN=X` and `TALON_SAFE_ROC=0` run X | A12, A17, Q277-1, Q277-2, R-PX2, R-SO1 to R-SO3, R-SO6, R-LY4 | red (X runs) |
| T38 | L2 | `proxy/sf12-no-twin` (Q277b-3 b): the first page has X and no twin: list read, then `GET releases/tags/X-safe` (404), exit 10, the text, nothing runs; `TALON_SAFE_ROC=0` runs X | A12, Q277-3, Q277-12, R-NS2 | red (X runs) |
| T39 | L2 | `proxy/sf13-twin-download`: ask (CI) and `no` give exit 13 with the twin id; `yes` downloads the twin only | A16, R-DL2, R-DL8 to R-DL10, R-NI5 | red |
| T40 | L2 | `proxy/sf14-twin-default`: nothing installed, no default: the twin is downloaded, `default-roc` is the plain id; the next run needs no download | Q277-9 (a), R-SO15, R-SO24 | red |
| T41 | L2 | `proxy/sf15-local-and-path`: run 1 a copy build runs as it is (guard, green); run 2 the `PATH` roc is X, only X-safe installed: the twin runs from `toolchains/` | Q277-4 (b), Q277-5 (a), A23, A24, R-SO7, R-NS6 | run 1 green, run 2 red |
| T42 | L2 | `roc/sf16-update-safe`: `roc update` installs the twin only and moves the default to the plain id | A13, Q277-13 (a), R-RU1, R-RU2, M8 | red |
| T44 | L2 | `proxy/sf18-twin-by-tag` (Q277b-3 b): the twin is not on the first page; `GET releases/tags/X-safe` has it: it is downloaded (X never) and runs. Calls: list (pinned=2), tag request, pinned=1 rows, then the baked download flow (the tag lines are by hand) | A16, Q277b-3, R-DL9 | red |
| T45 | L2 | `roc/sf19-install-latest-plain` (Q277b-1 a): setting on, `roc install @latest` installs X (the twin is the newest tag), default X | A13, Q277b-1, U6, R-SL7 | green guard (baked from today's code) |
| T46 | L0 | `SafeRocTest` 14 (extended): `update_pick` with candidates and no twin gives `Err(NoTwin(newest plain id))` (Q277b-2 a: exit 10 with `SafeRoc.no_twin`); 3 new rows | Q277b-2, Q277-3, R-RU1 | red |
| T43 | L3 | `compilers/sf17-safe-setting`: the real proxy, 2 fake compilers that print the same plain id for `version` and another marker; setting on, `TALON_SAFE_ROC=0`, no config, `roc +X`, `ROC_TOOLCHAIN=X`, `roc +X-safe version` | A12, F3, Q277-1, Q277-2 | red (X runs for the first run only) |

How the expected files were made: `research/slice-277b/README.txt`. `sf11`, `sf13`, `sf14`, `sf16` were baked from the code of today with a plain stand-in for the twin (S, the setting key as a comment), then `fix.py` renamed S to the twin and edited the by-hand parts. `sf12` has the calls of an id that the list does not have (baked) and the exit and text by hand. `sf15` run 1 is baked, run 2 is by hand (from `proxy/px1-flow` run 8). `sf17` is by hand. All of them fail on today's code for the right reason (X runs, the setting is ignored), and were read for `/home/` and `/tmp/` paths: none (the walk-up lines of `calls.log` were removed). The mutation check of the L0 module: 8 mutants of a reference `SafeRoc` (in `.tmp/s277b`, not in the repo) were all killed: ranks 1 and 2 mapped, the plain build runs when there is no twin, the default is the twin, the age reads the twin row, the window order, the `PATH` file runs, `update` does not skip a plain with no twin, a `-safe` pin is written.

### Deferred

| Row | Why | Needs |
| --- | --- | --- |
| A5, Q277-12 class ("named or automatic" of Q647) and the `--snapshot` hide of a twin row in the REGISTRY list | The registry client does not read twin rows yet | slice 269d1, registry slice 278 |
| Q277-6 (a), a free window of a twin ("a candidate needs a twin for the host", twin rows else plain rows in the domain) | The domain rows come from the list; twin rows in it need the list readers above | 269d1, 278 |
| `registry/sf6-twin-rows` (section 9) | Same | 269d1, 278 |
| Q277-6 (a) L2 case: a command (`verify`, `probe`) under the setting probes on the twin and writes the plain pin | A `verify` fixture has a `calls.log` of 400 lines. It cannot be baked without the code, and a hand written one would be a guess. L0 (`map`, `written`, the window) and L3 `sf17` pin the parts. Open: the code agent adds the L2 case at the close of the slice (TW18: a new test by the test agent) | the code |
| Facts recorded by the twin id, evidence of a twin (A18) | Part 277c | 277c |
| A21 output (`tln roc list`, `why`) | Part 277c | 277c |

### Questions (TW17), 277b

| Id | Question | Options | Recommendation | Blocks |
| --- | --- | --- | --- | --- |
| Q277b-1 (answered: a, T45) | `tln roc install @latest`, `@-N`, `@+N` with the setting on (the user names a selector, not an id). Q277-13 lists `update`, `upgrade roc`, `init`, `setup` and R-SO14 only | (a) The plain build, as today (a selector is a named install of a plain id, U6). (b) The twin only. (c) Both | (a): the selector picks a plain id (R-SL7: never a twin) and the setting maps runs, not installs. The user runs `tln roc update` or the first run for the twin | not tested |
| Q277b-2 (answered: a, T46) | `tln roc update` with the setting on, candidates exist and none has a twin for the host | (a) Exit 10 with `SafeRoc.no_twin` of the newest plain. (b) Install the newest plain with a warning. (c) No change, exit 0 with a note | (a): as Q277-3, never the plain build in silence | not tested (`update_pick` has no row for it) |
| Q277b-3 (answered: b, NOT the recommendation: ask by tag; T38, T44) | A mapped twin that the direct first-page list does not show (setting on, `direct`): does the download step ask `GET /releases/tags/<twin tag>` (the named class of Q647) or stop at the list? `sf12` expects the calls of an unlisted id today (list read, no tag request) | (a) Stop at the list: the twin takes the class of its plain (Q277-12 (a)) and a header pin of the plain id is "automatic". (b) Ask for the tag | (a) | `sf12` run 1 calls, `sf18` |
| Q277b-4 (answered: a, no change, T40) | Does the proxy install for a run write `default-roc` (the plain id) when none is set (`sf14`)? Q277-9 (a) says "an install for a run under the setting"; `proxy/px2-install` run 1 shows that today the proxy writes the default when none is set (R-SO24) | (a) Yes, as today, with the plain id. (b) No | (a) | `sf14` |

### Proposed texts (TW24), added to section 5

| Case | Text |
| --- | --- |
| No twin, setting from `config.toml` (exit 10) | As section 5: `<plain id> has no -safe build for <host>, and safe-roc = true (config.toml). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0.` The `<id>` in `tln roc use <id>` stays as the text `<id>` (tested) |
| No twin, setting from the environment | The part in the brackets is `(TALON_SAFE_ROC=1)` |
| Mapped twin not installed, refused (exit 13) | `the compiler X-safe (<source>, mapped by safe-roc) is not installed. Run: tln roc install X-safe, or set TALON_AUTO_INSTALL=yes.` `<source>` is the one of `Proxy.missing` (`the roc: entry of the header`, `the global default`, `the roc on PATH`, ...) |
| Local or user build under the setting | As section 5: `<id> has no -safe build; it runs as it is (safe-roc = true)` (for `tln` commands; the proxy prints none) |
| `config.toml` `safe-roc` of the wrong type (exit 19) | `<path>:<line>: safe-roc: must be true or false` and the R-TF8 hint |
| `TALON_SAFE_ROC` with another value | No value (the key of `config.toml` decides), no error, as `TALON_NIGHTLY` (R-EV4) |
| `tln roc update`, setting on | `installed X-safe` and `the default compiler moved from <old> to X` (the plain id). The download and warning lines are those of a plain install of the twin |
| Window list of a held twin | `compilers: [{twin}, {plain}]`, the twin first (the design does not give the order; the answer does not depend on it, R-AP83) |

Proposed rule rows (the human decides the ids; no row exists for `safe-roc` today, so `scripts/rules.sh` cannot count the new tests): R-SF9 the setting and its sources, R-SF10 the mapping of the ranks, R-SF11 no twin, R-SF12 local builds and `PATH`, R-SF13 consent for a mapped twin, R-SF14 `update`, R-SF15 the gates of a twin, R-SF16 the window list.

### Coverage (`MISSING=1 scripts/rules.sh R-LY R-NS R-SO R-DL R-SL R-CH R-RU R-RR R-ST R-CS R-C R-PX R-EV`)

The output is the header line and `R-EV27` (DESIGN-CLI.md section 1, 0 tests: not a rule of this slice, it was missing before). Every 277b rule of section 2 (R-LY3, R-LY4, R-NS1, R-NS3, R-NS4, R-SO1 to R-SO7, R-SO9, R-SO10, R-SO12 to R-SO15, R-SO19, R-SO24, R-SL7, R-CH8, R-RU1, R-RU2, R-RR1, R-ST16, R-CS2, R-C7, R-DL2 to R-DL4, R-PX2, R-PX4) has tests.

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

Section "277a code". The code agent did not edit any test (TW18). 3 tests stay red on purpose, 1 L0 test.

| # | Test | Rule | Why the test looks wrong |
| --- | --- | --- | --- |
| D1 | `tests/unit/ChannelreleaseTest.roc:155` (the `-safe` tag with a PLAIN-named asset, list of `nightly` through `releases` and `releases_of`) | A4, R-CV2 | It expects no row for the tag `nightly-2026-11-09-9e85de7-safe`. `SafeTwinTest` 4 (row "a twin with a plain asset name has no asset") expects a twin row with `Err(NoAsset)` for the same input. Both cannot pass. The code follows `SafeTwinTest` (a `-safe` tag is the row of the twin). Fix: the `ids` of line 170 must contain the twin id, or the plain-named twin asset must be dropped in `SafeTwinTest` |
| D2 | `roc/sf4-auto-never-twin` calls.log and `compat.tsv` | A7, R-CV6 | The list has 3 tags (X-safe, X, Y) as in `sf1` and `sf5`. `sf4` expects `pinned=2` and no first-seen row for the twin. `sf1` and `sf5` expect `pinned=3` and a twin row for the same list. The code pins each row that has an asset and a digest, so `pinned=3` for `sf4` too. Fix: `sf4` expects `pinned=3` and the row `pinned nightly-2026-10-14-38a3029-safe ...` in `compat.tsv` (stdout and stderr of `sf4` pass: `@latest` gives X, the prefix gives X) |
| D3 | `roc/sf1-named-twin` and `roc/sf5-first-seen-twin` calls.log | A8, Q277-9 (a) | They expect `lock/read_files/unlock` of `config.toml` around the rename of a twin install, and in `sf1` also at "already installed". `sf3` (no default file) expects no such calls. A twin install sets no default (Q277-9 (a)), so the code does not touch `config.toml` at all. The lines in `sf1` and `sf5` look like the leftover of the plain stand-in (the default X is set). Fix: remove these 3 lines at 2 places in `sf1` and 1 place in `sf5` (stdout, stderr, tree of both pass) |

## Verify results

| Step | Result |
| --- | --- |
| `scripts/test.sh check fmt` | pass |
| `scripts/test.sh l0` | 1 file fails: `l0-9` (`ChannelreleaseTest:155`, D1). `l0-11` (`SafeTwinTest`, 10 tests) passes |
| L2 `roc/sf1..sf6`, `proxy/sf7`, `proxy/sf8` | `sf2`, `sf3`, `sf6`, `sf7`, `sf8` pass. `sf1`, `sf4`, `sf5` fail on calls.log and `compat.tsv` only (D2, D3) |
| L2 `roc/`, `proxy/`, `consent/` (66 cases) | 63 pass, 3 fail (`sf1`, `sf4`, `sf5`) |

## Answer of the user (2026-12-02): plain rows for a twin

Design Q663 parts 4 and 5: a twin uses its own evidence where present, else the rows of its plain compiler. The user wants the twin window and the plain window in ONE registry request ("batched into one, one way or another"): a list of windows in `compilers` (an additive /v1 change, registry slice, TalonRegistry). The registry path of 277 waits for it.

User, 2026-12-02 (Design Q667): no fallback to two requests and no backward compatibility with an older Worker ("there should not be an older server"). tln sends one request with a list of windows; registry slice 283 must be live before tln 0.0.2.

### Answers (the user, 2026-12-02)

| Id | Answer |
| --- | --- |
| Q277a-1 | (b) `Pin.twin_of : Str -> Try(Str, [NoTwin])`. Only a plain nightly id (both tag forms) has a twin. A release, a user build, a local build, a twin and any other text give `Err(NoTwin)` |
| Q277a-2 | (a) Two twins have the order of their 2 plain nightlies (date, times, sha). A twin and a plain id are `Apart` |
| Q277a-3 | (a) The note prints after each named twin install that downloads, also when a default is set. Never at "already installed" |
| Case ids | 277a uses `sf1` to `sf8`. 277b and 277c start at `sf11` |

### Rulings on D1 to D3 (the lead, 2026-12-02)

| Id | Ruling | Why |
| --- | --- | --- |
| D1 | Code is right. `ChannelreleaseTest.roc:155` changes: the `-safe` tag is the twin row (with `Err(NoAsset)` for a plain-named asset); the plain id never takes it | A4: a `-safe` tag gives a twin row. The old 269a guard was "a `-safe` tag is not the plain row", not "no row" |
| D2 | Code is right. `roc/sf4` expects `pinned=3` and the twin first-seen row | A7, R-CV6: first seen is per tag and target; sf1 and sf5 already expect 3 for the same list. sf4 still checks that no automatic choice gives a twin |
| D3 | Code is right. `sf1` and `sf5` expect no `config.toml` lock, read or unlock for a twin install or "already installed" | Q277-9 (a): a twin install sets no default; sf3 already expects no config.toml access |

### Answers 277b (the user, 2026-12-02)

| Id | Answer |
| --- | --- |
| Q277b-1 | (a) `tln roc install @latest`, `@-N`, `@+N` with the setting on install the plain id, as today. A later run maps it |
| Q277b-2 | (a) `tln roc update` with the setting on, candidates but none with a twin for the host: exit 10 with the no-twin text |
| Q277b-3 | (b) NOT the recommendation: a mapped twin that is not on the first page of the direct list is asked by tag (`GET /repos/roc-lang/nightlies/releases/tags/X-safe`, as R-SO14 for a named id). Exit 10 with the no-twin text only when that tag is not there or has no `-safe` asset for the host |
| Q277b-4 | (a) The proxy install of a mapped twin writes `default-roc = X` (the plain id) when none is set, as `proxy/px2-install` |

## 9c. 277b2 tests

State: tests (red), 2026-12-02. Questions Q277b2-1 (a) and Q277b2-2 (a) are answered (end of this file). Tools: `research/slice-277b2/` (`gen.py`, `fix.py`). Recipe: `gen.py <root> stand` writes the given and fx files with a stand-in nightly S (`nightly-2026-10-14-38a302a`, pins are S, the setting is a comment). Bake with `UPDATE=1 CASES=<root> tests/commands/run.sh` (from a worktree of HEAD). `gen.py tests/commands/cases final` writes the final given and fx files. `fix.py <stand root> tests/commands/cases` turns S into `X-safe` (the header pin `roc: "S"` becomes the plain X) and does the by-hand parts (sf23 body, sf25 tag request and text, sf26 text).

| Case | Checks | Rules | State |
| --- | --- | --- | --- |
| L2 `verify/sf20-verify-twin` | probes on `toolchains/X-safe/roc`, `.last-use` and facts of the twin, pins stay X, run 2 skips the build by twin facts | Q277-6 (a), U4, R-SO19, R-SO21 | red |
| L2 `verify/sf21-twin-facts-not-plain` | setting off, twin facts never count for X | U4 | green guard |
| L2 `verify/sf22-plain-facts-fallback-twin` (renamed in 277c, Q277c-2 b) | setting on, plain local facts count for X-safe when it has none | U4, Q277-6 (a), Q277c-2 | red |
| L2 `registry/sf23-verify-closure-twin` | one POST, `compilers` list, twin first, then plain | Q667, Q663, R-AP16 | red |
| L2 `probe/sf24-probe-twin` | `probe json` and `probe` on the twin, twin fact | Q277-6 (a), R-PB1 | red |
| L2 `verify/sf25-no-twin` | list has X, no X-safe: tag request, exit 10, no-twin text; `TALON_SAFE_ROC=0` runs X | Q277-3 (a), Q277b-3 (b) | red |
| L2 `verify/sf26-twin-refused` | `verify`, `probe`, `update`, twin not installed, `TALON_AUTO_INSTALL=no`: exit 13, text names X-safe and `, mapped by safe-roc` | Q277b2-1 (a), R-DL2, R-DL10, R-NI5 | red |
| L2 `update/sf27-update-twin` | `update` and `upgrade` probe on the twin, facts of the twin, header keeps `roc: X`; `outdated` probes nothing | Q277-6 (a), R-SO19, R-H6, R-RU1 | red |
| L2 `add/sf28-add-twin` | `add` ladder probes on the twin, header keeps `roc: X` | Q277-6 (a), R-SO19, R-H1, R-H6 | red |
| L0 `SafeAgeTest` (driver `l0-14.roc`) | `Nightlies.visible`: a twin 10 s younger than its plain is visible at the age edge, hidden one second before, shown by a snapshot at the plain time | Q277-12 (a), Q277b2-2 (a), R-C7 | red |

Q277b2-2 (a) is also tested by `SafeAgeTest` only, not by an L2 case (the case would need a registry list with twin rows: deferred, 269d1 and 278). Q277-12 class and switch: not tested (deferred as in 9b). The code agent wires `SafeRoc.age_time` or `gate_id` into `Nightlies.visible` (and `ClosureRequest` line 88, `Pick`, if they see twin rows).

Mutation check (research/slice-277b2-revert/RESULT.md): 11 mutants, 6 killed, 2 equivalent, 2 gap tests added to `SafeAgeTest` (a twin with no plain row keeps its own time; the plain row in the other tag form), M9 waits for 269d1.

Gaps, said plainly: `install` has no case, because with nothing to change it holds no compiler (`nothing to change`, no probe). The refusal of `upgrade` is not tested, because the list read of `upgrade roc` is another path (note `the compiler list could not be read; roc stays X`, the plain id in the note: sf27 expects it). `outdated` shows no twin evidence difference in sf27 (the output is the same). All expected files were read: no `/home/` path and no baked failure (the paths `talon/tmp/<id>` are under `$HOME`).

Proposed text (TW24), sf26: `tln: error[consent]: the compiler X-safe (the roc: entry of the header, mapped by safe-roc) is not installed. TALON_AUTO_INSTALL=no refuses the download. Run: tln roc install X-safe, pass --allow-downloads, or set TALON_AUTO_INSTALL=yes.` Other proposed texts: as 9b and sf25 (section 5 no-twin text; the `note: platform changes` line comes before it).

### Answers 277b2 (the user, 2026-12-02)

| Id | Answer |
| --- | --- |
| Q277b2-1 | (a) A command (verify, probe, install, ...) that holds a mapped twin that is not installed, download refused: exit 13 with the command's own consent text, naming `X-safe` and `, mapped by safe-roc` (as `SafeRoc.missing`) |
| Q277b2-2 | (a) The age gate of a twin uses its plain row (`SafeRoc.age_time`, Q277-12 (a)). Wire it into the list readers; an L0 row at the age edge |

## 9d. 277b2 code

No dispute: the code agent did not edit a test (TW18), and every 277b2 test is green.

| Where | Change |
| --- | --- |
| `Nightlies.visible` (`gate_time`) | A twin row reads the time of its plain row for the age and the snapshot; no plain row in the list: its own time (Q277-12 (a), Q277b2-2 (a)) |
| `SafeRoc.held` | The held compiler of a command under the setting (as `map`, no installed list); `mapped` is the source text for the consent text |
| `ResolveBase.safe_held!`, `probe_id`, `Request.safe`, `ladder_downloads` | After `check_pin` (the gate of the plain id), `decision.held` becomes the twin; `request.safe` is `Mapped` |
| `VerifyFlow`, `ProbeFlow.started!`, `InstallFlow.resolve!`, `InstallWrite.ladder!` | The probes, `.last-use`, facts and the `Held` window are of the twin. `decision.writes`, `NightlyFlow.plan!` and the pin of a move stay plain (`SafeRoc.written`) |
| `PickFlow.held_nightly!`, `roc_moves` | The nightly moves read the plain id of a held twin |
| `Start.Downloads.safe`, `Consent.mapped_refused` | Refused download of a mapped twin: exit 13 with `, mapped by safe-roc` (Q277b2-1 (a)). The offer asks the twin by tag, else exit 10 (Q277b-3 (b)) |

Gaps (not tested, not built): a free nightly candidate of `upgrade` and a held move probe on the plain candidate in the oracle loop (the domain has no twin rows: 269d1, 278); the pick of R-SO14 in a command (no compiler selected) is not mapped; the Q277-4 (b) note of a local build is not printed by `tln` commands.

| Step | Result |
| --- | --- |
| `scripts/test.sh check fmt l0` | pass (l0 over its time budget: WARN only) |
| L2 `sf20` to `sf28` | 10 of 10 pass |
| L2 full (933 cases) | 933 pass |
| L3 `compilers/sf17-safe-setting` | pass |

## 9e. 277c tests (test agent, 2026-12-02)

State: tests (red). Scope: the 277c rows A18 to A22 and the gaps (2) and (3) of 277b2 (section 9d). Gap (1) (free candidates and held moves probe the plain build: the domain has no twin rows) is deferred to 269d1 and slice 278. Q277-14 (a) and Q277-16 (b) take the recommended option. Q663 part 5 and Q667 as in 9b. L2 case ids: `sf30` to `sf34` and `sf36` (`sf35` was dropped, see Q277c-4). L0 drivers: `l0-15.roc` (`SafeEvidenceTest`, uses only functions that exist today) and `l0-16.roc` (`SafeEvidenceNewTest`, needs new functions and fields, so the whole module is red until the code).

### Findings that change the scope

| # | Finding | Effect |
| --- | --- | --- |
| F1 | A18 is mostly done: `Matrix`, `Epochs` and `PinOrder.order_of` already keep the 2 lines apart (269a3: a twin is `Apart`, a source is of the line of the target). `ProbeShareFlow` builds its domain from the stored facts, so there is no list in the share: "the list of this run has the twin row" is the first-seen row (`pinned`) of the twin tag for the host (it is made only by a list that has the twin row, U3) | The A18 rows are green guards. The new behaviour of A18 is Q663 part 5 (plain rows for a twin): `Matrix.twin_rows` |
| F2 | `tln publish` reads no compiler list, and the Worker (slice 278) does not take twin facts yet (R-AP71: a twin fact is 400 for the whole publish today) | Q277c-3 (TW17). Only the guard row is tested |
| F3 | Gap (2) of 277b2 (the R-SO14 pick of a command is not mapped) is only half true: with the setting on the pick of `update json` already runs on the twin (the pick is the plain id, the setting maps it). What is missing is `default-roc` (the plain id: the install is for a run, Q277-9 (a), Q277b-4 (a)) | `install/sf34-pick-twin` run 1 is red for that only. Run 2 (setting off: never a twin) is a green guard |
| F4 | `roc list` shows the kind of a twin as `release` (a bug of `Manage.kind_of`) | `roc/sf31-list-twin`, `SafeEvidenceTest` (A21) |
| F5 | `cache gc` removes the twin of the default when the plain default is not installed (R-SO24 case 4 leaves only the twin installed), because `Gc.toolchains` reads `is_default` of the rows only | New optional field `default` of `Gc.toolchains` |

### Signatures for the code agent (new)

| Where | Signature | Meaning |
| --- | --- | --- |
| `Matrix.twin_rows` | `{ held : Str, rows : List(Matrix.Row) } -> List(Matrix.Row)` | Q663 part 5, Q667. `held` is the held twin of a command (the first window of the closure request, 277b). The rows as they are, then one copy of each row of the plain id of `held` (`Pin.plain_of`, either tag form, `PinOrder.same_id`) with `nightly` = `held`, for each key (`hash`, `target`) that has no row on `held`, in the order of the rows. `held` that is no twin: the rows as they are. A row of another compiler is not copied. The command passes the result to `Matrix.real`, `rank2` (the bot row still wins, R-EF3; a local fact of the twin still wins, R-EF1). A local fact of the PLAIN id is never a fact of the twin (U4, `verify/sf22`; Q277c-2) |
| `Gc.toolchains` | adds the optional field `default ?: Try(Str, [Unset])` | The `default-roc` of `config.toml`. A twin whose plain id is the default (`Pin.same_id`) is `Keep(Default)`, also when the plain row is not installed. A twin whose plain id is `is_default` in `rows`, a pin of a live project (header or `pinned`) is `Keep(Default)` or `Keep(Pinned)`. No new `Why` word. Order of the table of R-GC5: after `Hand`, as the default row |
| `Manage.ls_report` | adds the optional field `safe ?: { on : Bool, source : SafeRoc.Source }` | With `on` true: the first `stdout` line is `safe-roc = true (<source>): runs use the -safe twin of the selected compiler` (`Config` and `Default`: `config.toml`, `Env`: `TALON_SAFE_ROC=1`). Else and with no field: as today |
| `Manage.kind_text`, `Manage.ls_report` | behaviour | The KIND word of a twin row is `nightly-safe`. `Manage.Row.kind` stays `Nightly` for the twin (R-TF2: no new enum word) |
| `Manage.ls_data` | behaviour | The row of a twin has the new member `twin_of` (the plain id) after `default`. A plain row has none. `kind` is `nightly` |
| `SafeRoc.held` | the result of `Ok` gets the member `note : Try(Str, [None])` | `Ok(<id> has no -safe build; it runs as it is (safe-roc = true))` for a local or user-channel build of ranks 3 to 7 under the setting. Else `Err(None)` (rank `Env` names the build and is never mapped) |
| `Manage.rows`, `Manage.kind_of` | behaviour | A twin id is kind `Nightly` (`Pin.counts_as_nightly` is false for it today) |
| `ProbeShare.rows`, `ShareQueue.admit` (filter 3), `ProbeShare.closure_request`, `ProbeShareFlow` | behaviour | A twin id passes filter 3 when it is `recorded` (`Compiler.kind` is `Local` for it today). The recorded keys (`pinned=N`) include the twins of the facts. The closure request has one window for each line of the facts that can go: a window never holds 2 lines (R-AP83). `domain` of `ProbeShareFlow` has the twin releases, so a bot row of the twin stops its fact (Q663 part 2) |

### Tests

| # | Level | Test | Rules | State |
| --- | --- | --- | --- | --- |
| T50 | L0 | `SafeEvidenceTest` 1: `Matrix.rows`: a run of the answer covers the releases of its line only (4 rows, with a twin between the ends) | A18, U4, R-AP17, R-AP83, R-IK9 | green guard |
| T51 | L0 | `SafeEvidenceTest` 2: `Matrix.real`: a local fact of X is no fact on X-safe and the reverse (2 keys) | A18, U4, R-EF1, R-CV1 | green guard |
| T52 | L0 | `SafeEvidenceTest` 3: `Matrix.intervals`: a plain epoch does not hold a twin between its ends, an epoch of each line, a twin between 2 plain releases ends the epoch | A18, U4, R-EP2 to R-EP4 | green guard |
| T53 | L0 | `SafeEvidenceTest` 4: `Epochs.infer`: no source of the other line (both directions); a twin line infers inside its line | A18, U4, R-EP6, Q648 | green guard |
| T54 | L0 | `SafeEvidenceTest` 5: `Gc.toolchains`, 9 rows: twin of the default, of a pin (month form), no keep, own use (age, last day), no time, the plain control | A20, Q277-14 (a), R-GC5, R-CC10 | red (Remove for the twin of the default and of the pin) |
| T55 | L0 | `SafeEvidenceTest` 6: `Gc.toolchains` with `pinned` (the toml pin keeps the twin) | A20, Q277-14, R-CH17 | red |
| T56 | L0 | `SafeEvidenceTest` 7: `Manage.rows`, `ls_report`: the twin kind `nightly-safe`, the star on the plain row | A21, R-LY1, R-OUT2 | red |
| T57 | L0 | `SafeEvidenceTest` 8: `Manage.ls_data`: `kind` `nightly`, `twin_of` | A21, R-TF2, R-OUT4 | red |
| T58 | L0 | `SafeEvidenceTest` 9: `ProbeShare.rows`: a twin fact goes when recorded, else kept back `Compiler` (also when the plain id is recorded); the other tag form | A19, Q277-16 (b), R-SH3 filter 3, R-CV6 | red |
| T59 | L0 | `SafeEvidenceTest` 10: `ProbeShare.rows`: a bot row on X does not stop the twin fact, a bot row on X-safe does (`BotRow`) | A18, A19, U4, Q663 (2), R-SH3 filter 5, R-EF3 | red (the twin is kept back `Compiler` first) |
| T60 | L0 | `SafeEvidenceTest` 11: `ProbeShare.closure_request`: one window for each line, as a set (5 rows) | A19, Q667, R-AP16, R-AP83, R-PB6 | red (twin rows: 2) |
| T61 | L0 | `SafeEvidenceTest` 12: `Publish.facts` with no list of the run: twin facts stay local (guard of Q277c-3 (a)); `units`, `skipped` count them | A19, Q277-16 (a), R-PUB3, R-AP71 | green guard |
| T62 | L0 | `SafeEvidenceNewTest` 1: `Matrix.twin_rows` (12 rows) | A18, Q663 (5), Q667, R-AP83, R-CV1 | red (missing function) |
| T63 | L0 | `SafeEvidenceNewTest` 2: `twin_rows` with `Matrix.real`: plain bot row gives a twin fact, the twin's local fact wins, a local plain fact is no twin fact, a bot row wins over an author row | A18, U4, R-EF1, R-EF3 | red |
| T64 | L0 | `SafeEvidenceNewTest` 3: `Gc.toolchains` with `default`: the default is the plain id, not installed (5 rows) | A20, Q277-14, R-SO24 case 4, Q277b-4 | red (missing field) |
| T65 | L0 | `SafeEvidenceNewTest` 4: `Manage.ls_report` with `safe` (source `Config`, `Env`, off) | A21, R-LY4 | red (missing field) |
| T66 | L0 | `SafeEvidenceNewTest` 5: `SafeRoc.held` gives `note` (7 rows: link, git, copy, user-channel, `Env`, off, a plain nightly) | A23, Q277-4 (b), gap 3 | red (missing member) |
| T67 | L2 | `gc/sf30-twin-kept`: `cache gc --dry-run` (text, `--json`): the twin of the default (not installed) and of a header pin stay, own use stays, the others go | A20, Q277-14, R-GC5, R-J3 | red |
| T68 | L2 | `roc/sf31-list-twin`: `roc ls`, `--json`, `TALON_SAFE_ROC=0`, env on, key on: the line, `nightly-safe`, `twin_of` | A21, R-TF2, R-OUT2, R-OUT4 | red |
| T69 | L2 | `evidence/sf32-why-twin`: `why` with the setting: the `roc:` line, `evidence on <twin>`, the twin's own row; `TALON_SAFE_ROC=0` the plain compiler | A21, A18, U4, Q277-6 (a) | red |
| T70 | L2 | `probe/sf33-share-twin` (from `ps2-share-send`): twin facts shared when recorded, 2 windows in one request | A19, Q277-16 (b), Q667, R-AP83 | red |
| T71 | L2 | `install/sf34-pick-twin`: the R-SO14 pick under the setting: twin download, plain pin, `default-roc` the plain id; run 2 (setting off) the plain download | A13, Q277-9 (a), Q277b-4, gap 2 | run 1 red (no `default-roc`), run 2 green |
| T72 | L2 | `roc/sf36-twin-default-in-file`: `default-roc = "X-safe"` in `config.toml`: exit 19 with the R-TF8 hint, setting on or off | A22, R-TF8, Q277-8 (a) | green guard |

How the expected files were made (read for `/home/` and `/tmp/` paths: none): `sf30`, `sf31`, `sf32`, `sf34`, `sf36` were baked from the code of today (worktree of HEAD, `UPDATE=1`) and edited by hand where the new behaviour differs (the edits are in each `rules` file). `sf33` is `ps2-share-send` with 3 compilers renamed to twins and the `compilers` member by hand. The tree diffs have no walk-up lines (the cases have `fx/gitdirs`).

### Proposed texts (TW24), added to section 5

| Case | Text |
| --- | --- |
| `roc list`, KIND of a twin | `nightly-safe` (section 5). `--json`: `"kind":"nightly"` and `"twin_of":"<plain id>"` after `default` |
| `roc list`, the setting (stdout, before the table) | `safe-roc = true (config.toml): runs use the -safe twin of the selected compiler`. The source is `TALON_SAFE_ROC=1` when the environment sets it. `--json` has no such line. An empty list: as today |
| `why`, compiler line (4 spaces, before `evidence on`) | `roc: <twin>, the -safe twin of <plain> (<source of the id>); safe-roc = true in config.toml`. `<source of the id>` is `Base.rank_text` (`the global default`, `the roc: entry of the header`, ...), not `header pin, main.roc:3` of section 5: the code has no file and line of the pin at this place. `evidence on <twin>:` follows. `why --json` is not tested (proposal: `compiler` is the twin id) |
| Local build under the setting, `tln` command (stderr) | `note: <id> has no -safe build; it runs as it is (safe-roc = true)`. Not tested in L2 (Q277c-4); the text of `SafeRoc.held` `note` is |
| `cache gc` | No new text. `Gc.Why` has no new word |

### Questions (TW17), 277c

| Id | Question | Options | Recommendation | Blocks |
| --- | --- | --- | --- | --- |
| Q277c-1 | Q663 part 5 says a twin is decided on "its own evidence when it has some, else the rows of its plain compiler". What is "some"? | (a) For each key (`hash`, `target`): a twin row for the key wins, else the plain row of the key. (b) For each `hash`: a hash with any twin row ignores all plain rows. (c) For the whole answer: any twin row ignores all plain rows | (a): a fact is keyed by (hash, compiler, target), and a new twin has facts only for the packages that someone probed on it | not tested: a hash that has twin rows for another key. The clear rows are tested (T62) |
| Q277c-2 | Q663 part 5 changes U4 "for the decision". Does a LOCAL plain fact (rank 1, `compat.db`) count for a twin that has none? `verify/sf22` (accepted in 277b2) says no | (a) No: Q663 part 5 is for registry rows (rank 2); a twin is probed locally (U5). (b) Yes, as a fallback of rank 1 | (a) | `Matrix.twin_rows` does not touch rank 1 (T63, `sf22`) |
| Q277c-3 | `tln publish` reads no compiler list, and the Worker answers 400 for the WHOLE publish with a twin fact until slice 278 is live (R-AP71). Q277-16 (b) says "sent when the list of this run has the twin row". Where does `publish` get the list, and what about an older Worker? | (a) Local only in 0.0.2 (Q277-16 (a)): `Publish.facts` never sends a twin fact. (b) `publish` reads `GET /v1/toolchains` when a twin fact is stored and sends the twin facts that the list has (needs slice 278 live, as Q667 needs 283). (c) Send all twin facts | (a) until slice 278 is deployed, then (b) | the L0 row T61 is only the guard of (a). No L2 case `publish/sf3x` |
| Q277c-4 | Q277-4 (b): the note of a local build prints in `tln` commands. Which commands and ranks hold a local build? A `probe` with `default-roc = "git-5a5a5a5a"` (installed) ran on the roc of `PATH`, with the setting on and off (the default was ignored), so no L2 case could be made | (a) The note prints wherever `SafeRoc.held` maps rank 3 to 7 to a local build (as the pure step says), and the code agent finds the command. (b) A command never holds a local build from `default-roc` (R-NS6: chosen by name), so there is no note and Q277-4 (b) is for the proxy only; `SafeRoc.held` has no `note` | (a) as T66 says; the test agent cannot tell whether (b) is the truth | the L2 case `probe/sf35-local-note` was not made |

### Deferred

| Row | Why | Needs |
| --- | --- | --- |
| Gap (1): free candidates and held moves probe the plain build; the free window of a twin ("twin rows else plain rows in the domain"); `Epochs` and `Matrix.intervals` with plain rows for a twin line | The domain has no twin rows | 269d1, slice 278 |
| `registry/sf3x` (a `verify` of a held twin with a closure answer that has plain rows only: the facts of the twin come from them) | A `verify` case has a `calls.log` of 400 lines that cannot be written without the code. T62 and T63 pin the function | the code |
| `publish/sf3x` (L2 of Q277-16) | Q277c-3 | the answer |
| `why --json` of a twin | Proposal only (above) | none |
| A22: the rows of section 6 about v0.0.1 (dir `X-safe` is no compiler dir, `safe-roc` is an unknown key, `TALON_SAFE_ROC` is ignored, the release note line) | This tln cannot test an older tln. `sf36` tests the one row that it can (exit 19 for a twin default) | none |
| A5, A8 log check, Q277-12 class (registry list, "listed" per id) | As 9a, 9b | 269d1, 278 |

### Coverage (`MISSING=1 scripts/rules.sh R-EP R-GC R-SH R-PUB R-PB R-MX R-TF R-OUT R-LY R-CS R-IK`)

The output is the header line and `R-MX2`, `R-MX3`, `R-MX14` (DESIGN-REGISTRY.md section 6) and `R-OUT3` (DESIGN-CLI.md section 3): none of them is a rule of this slice, they were missing before. Every rule of the 277c rows of section 2 (R-GC5, R-EP1, R-EP6, R-PUB3, R-SH3, R-AP71) has a test. The proposed rule rows (the human decides the ids): R-SF17 plain rows for a twin (Q663 part 5), R-SF18 the keep rule of GC for a twin, R-SF19 share and publish of twin facts, R-SF20 `roc list` and `why` output of a twin.

### How to run

L0: `roc test tests/unit/l0-15.roc` (12 tests, 5 pass: T50 to T53 and T61; 7 fail by value) and `roc test tests/unit/l0-16.roc` (does not compile: `Matrix.twin_rows`, the fields `default` and `safe`, the member `note`). L2: `tests/commands/run.sh gc/sf30 roc/sf31 evidence/sf32 probe/sf33 install/sf34 roc/sf36` (5 red, `sf36` green). `scripts/test.sh` checks that each unit module has one driver (`l0-15.roc`, `l0-16.roc`).

### Answers 277c (the user, 2026-12-02)

| Id | Answer |
| --- | --- |
| Q277c-1 | (a) Q663 part 5 per (hash, target): twin rows if the twin has any for that pair, else the plain rows |
| Q277c-2 | (b) NOT the recommendation: a local plain fact (rank 1) also counts for the twin when the twin has none. `verify/sf22-plain-facts-not-twin` changes |
| Q277c-3 | (b) NOT the recommendation: `tln publish` reads `GET /v1/toolchains` and sends the twin facts that the list has |
| Q277c-4 | (a) The local-build note prints in `tln` commands that hold and run the selected compiler (verify, probe, update, add, x, run), never in the proxy |
| Driver | `SafeEvidenceNewTest` lost its driver `l0-16` (269c2 took the number; 269d1 has `l0-17` and `l0-18`). It moves to `l0-19` |

### 9e addendum: after the answers of the user (Answers 277c, 2026-12-02)

Driver: `SafeEvidenceNewTest` has the driver `tests/unit/l0-19.roc` (`l0-16` is `LineWindowTest`, `l0-17` and `l0-18` are 269d1). `l0-15` stays for `SafeEvidenceTest`. The old text above that says `l0-16` means `l0-19`.

| Answer | Change in the tests |
| --- | --- |
| Q277c-1 (a) | One more row of `Matrix.twin_rows` where the 3 readings differ (the twin has a row for (H1, any); the plain rows of (H1, linux) and (H2, any) are copied) |
| Q277c-2 (b) | `verify/sf22-plain-facts-not-twin` is now `verify/sf22-plain-facts-fallback-twin`: the unit checks are recorded passes, the check of the app runs on X-safe, the build is `skipped (recorded pass)`, no fact is written. New function `Matrix.twin_local { held, local, rows } -> List(Db.Fact)` (`rows` are the registry rows: a key with a twin row gets no copy, Q277c-5 a; T73: the local facts, then a copy of each plain fact of `held` with `nightly` = `held` for each (hash, target) with no fact on `held`; a build fact keeps its `closure`; a decision input, never written). The row of T63 that mixed a plain local fact with a plain registry row was removed (Q277c-5) |
| Q277c-3 (b) | `Publish.facts` gets the optional field `listed : List(Str)` (the tags of the registry list of the run): a twin fact goes when `listed` has it (either tag form); no `listed`: no twin fact (T74, T61 stays green). `Publish.skipped` gets the optional field `unlisted : U64`: with it above 0 the reasons end `, or a -safe build that the registry list does not have` (T75). L2 `publish/sf37-twin-facts` (T76): 5 stored facts, the list has 2 of the 3 twin/plain pairs, the body has 3 facts, the call lines of the list read are those of `roc/ri15-snapshot-log`, placed after the read of `compat.db` (order not in the design: a dispute if the code differs) |
| Q277c-4 (a) | L2 `probe/sf35-local-note` (T77): `ROC_TOOLCHAIN=git-5a5a5a5a` with the setting on: stderr `note: git-5a5a5a5a has no -safe build; it runs as it is (safe-roc = true)`; with `TALON_SAFE_ROC=0` no note. `SafeRoc.held` row for rank `Env` and a local build now has the note (Q277c-6); a plain nightly named by `ROC_TOOLCHAIN` has none |

New questions (TW17):

| Id | Question | Options | Recommendation | Blocks |
| --- | --- | --- | --- | --- |
| Q277c-5 (answered: a, T79) | Order of the plain fallbacks: a twin registry row (rank 2) against a plain LOCAL fact (rank 1, copied by `twin_local`). Also: do the plain BUILD facts count for the twin (the answer of Q277c-2 says "a local plain fact"; `sf22` assumes yes, the build is skipped) | (a) The twin's own evidence first at any rank (twin local, twin registry), then the plain fallbacks (plain local, plain registry). (b) Rank 1 first, then rank 2 (a plain local fact beats a twin registry row). Build facts: (c) count, (d) never count (a twin build is its own build) | (a) and (c): "own evidence when it has some" (Q663 part 5) | no row mixes the 2 ranks; `sf22` has the build skipped (c) |
| Q277c-6 (answered: a, `sf35`) | Q277c-4 (a) names the commands that "hold and run the selected compiler". Is the note printed for a local build that `ROC_TOOLCHAIN` names (rank 2, named: the setting never maps it, Q277-2 b)? `probe` ignores `default-roc = git-...`, so `ROC_TOOLCHAIN` is the only way to hold a local build in L2 (the user: "pin it in a way it honours") | (a) Yes: any local build held under the setting gets the note. (b) Only ranks 3 to 7 (the build is not named by the user for this run) | (a), as the instruction of the user | `sf35` and the `held` row follow (a) |

Test table additions:

| # | Level | Test | Rules | State |
| --- | --- | --- | --- | --- |
| T73 | L0 | `SafeEvidenceNewTest`: `Matrix.twin_local` (9 rows) | A18, Q277c-2 (b), Q277c-1 (a), U4 | red (missing function) |
| T74 | L0 | `SafeEvidenceNewTest`: `Publish.facts` with `listed` (6 rows) | A19, Q277c-3 (b), R-AP71 | red (missing field) |
| T75 | L0 | `SafeEvidenceNewTest`: `Publish.skipped` with `unlisted` (4 rows) | A19, Q277c-3 (b), R-PUB3 | red (missing field) |
| T76 | L2 | `publish/sf37-twin-facts` | A19, Q277c-3 (b), Q277-16, R-AP71 | red |
| T77 | L2 | `probe/sf35-local-note` | Q277c-4 (a), A23, Q277-4 (b) | red |
| T78 | L2 | `verify/sf22-plain-facts-fallback-twin` (changed) | Q277c-2 (b), U4 | red |

The question Q277c-3 of the first part is answered (b), Q277c-4 (a), Q277c-1 (a), Q277c-2 (b); T61 and the `Publish.skipped` guard text stay. Run: `roc test tests/unit/l0-19.roc` does not compile (8 errors, the missing functions and fields); `roc test tests/unit/l0-15.roc`: 5 pass, 7 fail.
| Q277c-5 | (a) The twin's own evidence at any rank comes first; plain facts (local rank 1 and registry rows) only fill gaps per (hash, target). Plain build facts count too |
| Q277c-6 | (a) Yes: any local build that a `tln` command runs under the setting gets the note, also when `ROC_TOOLCHAIN` (rank 2) names it |

Q277c-5 (a) and Q277c-6 (a) are answered as recommended. T79 (L0, `SafeEvidenceNewTest`, 6 rows, red: missing function): the twin's own row first at any rank, then the plain local fact, then the plain registry row. `Matrix.twin_local` takes the new member `rows` (the T73 rows pass `rows: []`).

## 9f. 277c code

The code agent did not edit a test (TW18). Each red test below is red only by an expected file that cannot match any code (D4 to D7), or by the plain fallback of Q277c-2 (b) (D8).

### Disputes

| # | Test | Rule | Why the test looks wrong |
| --- | --- | --- | --- |
| D4 | `tests/unit/SafeEvidenceTest.roc:155` (T56, `Manage.rows` and `ls_report`) | R-TF1, R-TF6, R-LY1 | The `.talon.json` text of the fixture is `{"installed_at":"..."}` with no `format`. `Manage.rows` reads it with `TalonFile.fields_of`, and a file with no integer `format` does not parse (R-TF6), so `INSTALLED` is `-`. The kind `nightly-safe` and the star are right. Fix: `read` gives `{"format":1,"installed_at":"${when}"}` |
| D5 | `gc/sf30-twin-kept` `expect/calls.log` lines 13 and 26 | R-GC5 | The `read_files` line lost the 2 paths of `nightly-2026-10-14-38a3029-safe` (it is in `given/`, so GC reads it) and ends with the broken text `.last-use/.talon.json/.last-use`: a slip of the hand edit. stdout and `--json` pass. Fix: the 2 lines end `.../nightly-2026-10-05-eeeeeee-safe/.last-use $HOME/.cache/roc/toolchains/nightly-2026-10-14-38a3029-safe/.talon.json $HOME/.cache/roc/toolchains/nightly-2026-10-14-38a3029-safe/.last-use` |
| D6 | `publish/sf37-twin-facts` `expect/tree.diff` | R-IX4, Q277c-3 (b) | `calls.log` expects `write_atomic .../index/registry/http_127.0.0.1_9/toolchains.json` (the read of `ri15`), but `tree.diff` has no such file. The fake `Fx` writes it, so the tree has it. stdout, stderr and `calls.log` pass (the order of the calls is the one of the case). Fix: bake the tree diff (`UPDATE=1`) |
| D7 | `verify/sf22-plain-facts-fallback-twin` `expect/calls.log` line 44 | U4 | The line `list_dirs $HOME/.cache/roc/packages` after `make_dirs` is a leftover of the old bake: with all unit checks recorded there is no unit probe round, and `sf20` run 2 (the same state) has no such line. Fix: remove the line |
| D8 | `db_query ... facts=N` lines of `verify/sf20`, `verify/sf22`, `registry/sf23`, `update/sf27`, `add/sf28`, `install/sf34` (only these lines differ) | Q277c-2 (b), Q277c-5 (a), R-AL4, R-CC8 | Q277c-2 (b): a plain LOCAL fact counts for the held twin. The fake `compat.db` answers only the exact keys of a query, so the plain facts can only come back when the query asks for the plain keys too. The code asks for them in the same one query (R-AL4: one query): a ladder or build-skip query of a held twin has the twin keys, then the same keys on the plain id. So `facts=2` is `facts=4`, `facts=1` is `facts=2`, `facts=4` (sf23) is `facts=8`. stdout, exit and tree pass in all 6. The tests expected no new key, which no code can do (sf22 run 1 needs the plain rows). Fix: re-bake the `facts=N` lines of the 6 cases (`UPDATE=1`, then check that only those lines changed). `why` (`evidence/sf32`) has no fallback (the evidence of the twin key only, U4 for the output), so its count stays 1 |

### Where

| Where | Change |
| --- | --- |
| `Matrix.twin_rows`, `Matrix.twin_local`, `Facts.twin_local` | Q663 part 5, Q277c-1 (a), Q277c-2 (b), Q277c-5 (a). `Facts.twin_local` is the core (keys with a registry row on the twin in `own` get no copy); `Matrix.twin_local` passes the rows. `Matrix.rank2` adds the plain id to D and applies `twin_rows` for a twin key |
| `Facts.load!` | Optional `plain` and `own`. With `plain` true a twin key also asks for its plain key (same query) and gets the copies; the answer has the asked keys only. `Ladder.known_facts!` (with `own` from the answer) and `BuildFlow.before!` pass `plain` |
| `Gc.toolchains` (`verdict_of`), `CacheGc` | Optional `default`; a twin is `Keep(Default)` when its plain id is the default (row or `default-roc`), `Keep(Pinned)` when its plain id is pinned |
| `Manage.kind_of`, `ls_report`, `ls_data`, `RocManage.list_flow!` | A twin is `Nightly`; KIND `nightly-safe`; `twin_of` in `--json`; optional `safe` gives the line before the table |
| `SafeRoc.held` (`note`, `local_note`), `ResolveBase.safe_held!` | The note of a local or user-channel build at any rank under the setting, on stderr (`--quiet` hides it): verify, probe, install, update, add |
| `ProbeShare.rows`, `closure_request`, `ShareQueue.admit`, `ProbeShareFlow` | A recorded twin passes filter 3; one window for each line; the twins are in `recorded` keys and in D |
| `Publish.facts` (`listed`), `Publish.skipped` (`unlisted`), `Publish.twin_listed`, `Publish.unlisted`, `PublishFlow` | A stored twin unit fact makes `publish` read the registry list once (`RegistryToolchains.list!`, rows of the host target). A failed read sends no twin fact |
| `EvidenceFlow` (`safe_of`, ranks), `ResolveSelect.peek_rank!`, `Evidence.safe_line`, `Evidence.Block.safe` | `why` under the setting: the twin, and the `roc:` line before `evidence on`. `TALON_SAFE_ROC=1` names the environment in place of `safe-roc = true in config.toml` (proposal) |
| `Start.offered!` | The R-SO14 pick is an install for a run (`for_run`): a mapped twin sets `default-roc` to the plain id |

Gaps (not built): the note of a local build in `x` and `run` (they run the compiler through `Proxy.run!`, which prints no note); the registry `sf3x` case (a `verify` with plain registry rows only) is still deferred.

### Verify results

| Step | Result |
| --- | --- |
| `scripts/test.sh check fmt l0` | check, fmt pass. l0: only `l0-15` fails (1 test, D4). `l0-19` 9 of 9 pass |
| L2 full (970 cases) | 962 pass. 8 fail: `sf30` (D5), `sf37` (D6), `sf22` (D7, D8), `sf20`, `sf23`, `sf27`, `sf28`, `sf34` (D8: the `facts=N` lines only) |
| L3 `compilers/`, `verify/` | 25 of 25 pass |

### Rulings on 277c code (the lead, 2026-12-03)

| Id | Ruling |
| --- | --- |
| D4 | Code is right. `SafeEvidenceTest.roc:155`: the `.talon.json` fixture needs `"format":1` (R-TF6) |
| D5 | Code is right. `gc/sf30` calls.log: restore the 2 paths of `38a3029-safe` in the `read_files` line (hand-edit slip) |
| D6 | Code is right. `publish/sf37` tree.diff gets the `toolchains.json` write that calls.log has |
| D7 | Code is right. `verify/sf22` calls.log: remove the leftover `list_dirs packages` line |
| D8 | Code is right. Q277c-2 (b) needs the plain keys in the same `compat.db` query, so the `facts=N` counts double in `sf20`, `sf22`, `sf23`, `sf27`, `sf28`, `sf34`. Re-bake those lines only |
| `x` and `run` | Not done: Q277c-4 (a) names them. Test agent: a red case for the note in `tln x` and `tln run` with a local build under the setting (stderr, not in the proxy path of a plain `roc`). Code agent: print it |

### 9e after the code (test agent, 2026-12-03)

D4 to D8 done: `SafeEvidenceTest` fixture has `"format":1`; the `calls.log` of `gc/sf30` (D5) and `verify/sf22` (D7), and the `tree.diff` of `publish/sf37` (D6), are fixed; the `facts=N` lines of `sf20`, `sf22`, `sf23`, `sf27`, `sf28` and `sf34` are re-baked (only those lines changed). L0 `l0-15` (12) and `l0-19` (9) and all my L2 cases pass.
`x/sf38` and `run/sf39` were NOT written: neither command can hold a local build, so no case could ever be green. `tln x` builds with the `roc:` pin of the tool header (no pin: exit 2 `has no roc: pin`; with a pin `ROC_TOOLCHAIN` and `default-roc` are not used), and its option 2 drops local builds (`ToolCompiler.candidates`). `tln run` runs its `roc` steps through `Proxy.run!`, which never prints the note. Open for the human: Q277c-4 (a) names `x` and `run`; either the note is for `probe`, `verify`, `update`, `add` only, or `x` must hold the selected compiler first.
| `x` and `run` (after the test agent's finding) | No change. `tln x` builds with the `roc:` pin of the tool header and never holds a local build; `tln run` runs `roc` through the proxy, which prints no note (Q277c-4 (a): never in the proxy). The option text of Q277c-4 named them by mistake (the lead's text). The note is in the commands that can hold a local build: verify, probe, update, add |

Mutation check of 277c: 17 mutants, 13 killed, 4 gap tests (G1, G2, G3 in `SafeEvidenceNewTest` (l0-19), and the L2 case `registry/sf40-twin-row-over-plain-local` for M5). Both pass on the code.
