# Roc 0.1.0 release: facts for a compiler manager

Date of research: 2026-12-02. Raw data: `.tmp/roc-0.1.0/` (API JSON in `api/`, archives in `dl/` and `nl/`, logs). Scripts in this directory.
"Observed" = read from an API, a file or a program run. "Inferred" = my reading, not proved.

## 1. Where it is

| Item | Observed value | Source |
|---|---|---|
| Repository | `roc-lang/roc` (not `roc-lang/nightlies`) | https://github.com/roc-lang/roc/releases/tag/0.1.0 |
| Tag (exact) | `0.1.0` (no `v`) | `GET /repos/roc-lang/roc/releases/latest` |
| Release name | `0.1.0`. Body: `Roc version 0.1.0.` | same |
| draft / prerelease / latest | false / false / yes (it is the `latest` release) | same |
| immutable | `true` | same |
| Created / published | 2026-11-23T19:06:45Z / 2026-11-30T02:25:48Z | same |
| Tag object | lightweight tag, type `commit`, sha `ee835686f9eae076bee7422c26e7cf8deb20aa0e` | `GET /git/ref/tags/0.1.0` |
| `target_commitish` | `main` (but the commit is NOT on main, see 5) | releases JSON |
| Attestation | Yes: release attestation (in-toto `release/v0.2`) for the repo, subject `pkg:github/roc-lang/roc@0.1.0` sha1 `ee83568...`, plus sha256 of all 10 assets. The sha256 of every asset in the attestation equals the API `digest`. | `GET /repos/roc-lang/roc/attestations/sha256:40f3e43f...` (`api/att_roc.json`) |
| Assets replaced after publish? | No sign. Immutable. Every asset has `updated_at` 1 to 20 s after `created_at`, all on 2026-11-26, 4 days BEFORE publish. Downloaded bytes match the digests. | releases JSON |

Only one candidate for the final release exists. No other "0.1.0" in `roc-lang/nightlies`. `roc-lang/nightlies` has no tag `0.1.0`.

### Candidates (all in `roc-lang/roc`)

| Tag (exact) | prerelease | draft | published | commit | Body |
|---|---|---|---|---|---|
| `0.1.0_RC1` (underscore) | true | false | 2026-11-21T19:38:08Z | `15177e91f6...` | built from 15177e91f6 |
| `0.1.0-RC2` (hyphen) | true | false | 2026-11-25T22:04:29Z | `ee835686f9...` | built from ee835686f9 |
| `0.1.0` | false | false | 2026-11-30T02:25:48Z | `ee835686f9...` | `Roc version 0.1.0.` |

The spelling differs: `_RC1`, `-RC2`. Branches `0.1.0-RC2` and `0.1.0RC2` also exist. RC2 and the final release have the same commit. The asset names of RC2 and 0.1.0 have the same shape (`roc-<target>-<tag>.tar.gz`). RC1 has no wasm assets. Inferred: the final release is RC2 rebuilt or retagged with the new version text (see 4).

## 2. Assets

All from `releases/latest`. Content type is as given by GitHub. Every digest checked by me (sha256 of the download = `digest`): OK for all 7 downloaded archives. I did not download the 3 wasm files.

| Asset | Size (bytes) | Content type | sha256 digest |
|---|---|---|---|
| `roc-linux_x86_64-0.1.0.tar.gz` | 95016159 | application/x-gtar | `40f3e43f762dbf18597201739a6f645badcd05edbf9ea353805c5453a9336cfd` |
| `roc-linux_arm64-0.1.0.tar.gz` | 91136016 | application/x-gtar | `635c38a0128fdc77cfe4f225ecd2e213e24f04fe65e3ccbafea5ca20e041d01f` |
| `roc-macos_apple_silicon-0.1.0.tar.gz` | 92613033 | application/x-gtar | `6143ed7eb2b5bebaefa6c4b48f97dede0e97644d4fde076b6258076cbecfc504` |
| `roc-macos_x86_64-0.1.0.tar.gz` | 98143815 | application/x-gtar | `12ac24a0eea147134d74b060746388e7f1981db996c2fbeb47c21f2fafd9ca45` |
| `roc-windows_x86_64-0.1.0.zip` | 92938776 | application/zip | `32ec57fc3a22303877043b6e0a8a45d10700624abb8ff3ddee180cb176d259ae` |
| `roc-source-0.1.0.tar.gz` | 33158836 | application/x-gtar | `02b570a63dfc34dc1f65e587b73944af709e058afb7d7ea77fb3999ecf40d1b4` |
| `roc-source-0.1.0.zip` | 35934727 | application/zip | `e7a31ea9c5fde26f0e4d5e60de0677d99cc7ee951b803046c9fcc696d6ae8d6f` |
| `echo.wasm.zst` | 6636528 | application/octet-stream | `3025241cf7000ecd052a3590c243acbd68b38bab040b3f8a0c9de14cb54e90aa` |
| `playground.wasm.zst` | 4954673 | application/octet-stream | `2a73cb48160f669cff144a8e69556b8cbcd3a54b29bc540ad17ca9f0125b83dd` |
| `repl.wasm.zst` | 5515161 | application/octet-stream | `882140481e71cf36e7d533475140883bf44e799e24176ec45af9d409656f3554` |

Download URL: `https://github.com/roc-lang/roc/releases/download/0.1.0/<name>`.

### Difference from the nightlies Talon uses (`roc_nightly-<target>-<date>-<sha>.tar.gz`, cli/lib R-CV2/R-CV8)

| Point | Nightly | 0.1.0 |
|---|---|---|
| Asset prefix | `roc_nightly-<target>-<date>-<sha>` | `roc-<target>-0.1.0` (prefix `roc-`, no `nightly`, no date, no sha) |
| Target names | `linux_x86_64`, `linux_arm64`, `macos_x86_64`, `macos_apple_silicon`, `windows_x86_64` | the same 5 names |
| Windows ext | `.zip` | `.zip` |
| Source archive | `roc_nightly-source-*` | `roc-source-0.1.0.*` |
| `windows_arm64` | absent in the newest nightlies (5 compiler assets) | absent |
| musl asset | none | none. The linux binary is itself static (`file`: statically linked) and `--target x64musl` etc. are in `roc help`. |
| `-safe` variant | yes, a second release per nightly (section 8) | no. No `-safe` asset and no `-safe` tag for 0.1.0. |
| Checksum/signature file | none | none as an asset. The attestation holds the digests. The upstream `install_roc.sh` has the 4 unix sha256 values hard-coded (same as the API digests). No value for Windows. |

Inferred: Talon's R-CV2 prefix rule `roc_nightly-<target>-` does NOT match any 0.1.0 asset. A manager needs a second asset rule for the release repo.

## 3. Archive layout (member listing from `list_archives.py`, no extraction for listing; extraction only after the member paths were checked)

| Archive | Top dir | Compiler path | Other members |
|---|---|---|---|
| linux_x86_64 | `roc-linux_x86_64-0.1.0/` | `roc-linux_x86_64-0.1.0/roc` (mode 0755, 288769048 B) | `LICENSE` 0644, `legal_details` 0644 |
| linux_arm64 | `roc-linux_arm64-0.1.0/` | `.../roc` (0755, 270970600 B) | `LICENSE`, `legal_details` |
| macos_apple_silicon | `roc-macos_apple_silicon-0.1.0/` | `.../roc` (0755, 290561456 B) | `LICENSE`, `legal_details`, `darwin/usr/lib/libSystem.tbd` |
| macos_x86_64 | `roc-macos_x86_64-0.1.0/` | `.../roc` (0755, 306581744 B) | the same as apple_silicon |
| windows_x86_64 (zip) | `roc-windows_x86_64-0.1.0/` | `.../roc.exe` (294859264 B; zip stores no unix mode) | `LICENSE`, `legal_details` |

- Observed: no symlinks, no hard links in the 5 compiler archives. Only dirs 0755 and regular files. No absolute or `..` member paths.
- Observed: the top dir is `roc-<target>-0.1.0`. Talon's extract line `tar -xf ... --strip-components=1` works unchanged. The top-dir name is not what Talon expects only in a text check (`roc_nightly-...`), if any.
- Observed: a nightly (linux_x86_64, 2026-11-30-67e986d) has the same member set: top dir, `legal_details`, `roc`, `LICENSE`, same modes, no symlinks. I found nothing that a nightly has and 0.1.0 lacks in the linux archive.
- Observed: the `roc` binary of 0.1.0 is larger (288.8 MB) than the nightly (279.6 MB) and the `-safe` nightly (286.8 MB). All three are static ELF x86-64.
- sha256 of the 0.1.0 `roc` binary: `177c72b71eab2beeb92227c75d9d2d069a7bbedad3c5f5f5a252fc7354819c46`. Nightly 11-30 plain: `13fff1f3b4c5...`, safe: `c8d475d48472...`. All differ (the version text is in the binary).

## 4. The Linux x64 binary (run with `run_roc.sh`: `env -i`, HOME, XDG_* and ROC_CACHE_DIR under `.tmp/roc-0.1.0/home`, in a capped scope)

| Command | Output (exact) | Exit |
|---|---|---|
| `roc version` | `Roc compiler version 0.1.0` | 0 |
| `roc --version` | `Roc compiler version 0.1.0` | 0 |
| `roc help` / `roc --help` | usage text; commands: run, install, build, bundle, unbundle, test, repl, fmt, glue, version, check, docs, loc, deps, bump, experimental-lsp, help, licenses | 0 |
| nightly 11-30 `roc version` (plain and `-safe`) | `Roc compiler version nightly-2026-11-30-67e986d` | 0 |

- Observed: `roc version` prints NO commit and NO nightly id for 0.1.0. The version is the plain text `0.1.0`. `strings` of the binary has `roc 0.1.0`.
- Observed (source, `src/base/roc_version.zig`, in `roc-source-0.1.0.tar.gz`): the compiler version is set at build time (`-Dcompiler-version`). A local build prints `<mode>-<sha>`, which a header cannot pin. The source archive has `NIGHTLY_SOURCE_COMMIT` = `ee835686f9eae076bee7422c26e7cf8deb20aa0e`.
- Observed (`roc help`): no `update`, `upgrade` or `self-update` command. `grep` of `src/cli` finds no self-update. The only upgrade logic is `roc fmt`: it rewrites a nightly pin to the running nightly. It never overwrites a release pin and a nightly compiler does not touch a `0.1.0` pin (source comment, `shouldUpgrade`). Not run by me.
- Observed: the compiler does not download another compiler. It has `roc install` (install an app under a shorthand, under `<xdg data>/roc/<compiler_version>`), not a compiler install.

### The `roc:` header entry (reserved key in the dependency record)

Accepted forms (source): `nightly-YYYY-MM-DD-<hex>` (month may be a name, e.g. `nightly-2026-July-31-123c5d7`) and `MAJOR.MINOR.PATCH[-pre]` (e.g. `0.1.0`, `1.0.0-rc1`). A `-safe` suffix is not in the grammar (the commit field must be hex only), see 8.

`roc check` of `app [main!] { roc: "<pin>" }` with the 0.1.0 compiler (script `probe_headers.sh`, raw log in `.tmp/roc-0.1.0/probe*.log`):

| Pin | Result | Exit |
|---|---|---|
| no `roc` entry | `No errors found` | 0 |
| `0.1.0` | `No errors found` | 0 |
| `nightly-2026-11-30-67e986d` | warning `roc version mismatch`: "This header pins Roc version nightly-2026-11-30-67e986d, but you are running 0.1.0." + "Run roc fmt to update the pin, or switch to the pinned version of the compiler." `0 errors and 1 warning` | 2 |
| `nightly-2026-11-21-09f4dc3` | the same warning | 2 |
| `nightly-2026-July-31-123c5d7` | the same warning (name month is accepted) | 2 |
| `0.1.1` | warning mismatch, "...but you are running 0.1.0." | 2 |
| `1.0.0` | warning mismatch | 2 |
| `banana` | error `invalid roc version`: must be "a nightly tag or a release version" | 1 |

Observed: a mismatch is a warning (the check still has 0 errors) but the exit code is 2. A manager must treat exit 2 on a version warning as not a failure of the code. Inferred: a nightly compiler with `roc: "0.1.0"` gives the same mismatch warning (not run).
Observed: `roc check` of a basic-cli app with `roc: "0.1.0"` passes (exit 0), `roc deps` lists the platform and its `http` dependency.

## 5. Order and commit

| Fact | Evidence |
|---|---|
| RC1 commit `15177e91f6` is on main (2026-11-21T17:47Z). It is 2 commits after nightly `09f4dc3` (11-21). | compare API |
| The release commit `ee835686f9` is `15177e91f6` + 3 commits (`308e19da`, `e387b364`, merge of PR #13381 "Fill omitted defaults for record literals typed through an alias", 2026-11-23). | `rc1_rc2.json` |
| `ee835686f9` vs `main`: diverged. main is 442 commits ahead, and lacks those 3 commits (as these shas). | `cmp_main.json` |
| So 0.1.0 is on a release branch (`0.1.0-RC2` branch tip = RC2 tag). It is NOT on main. | branch API |
| `target_commitish: main` in the release JSON is therefore not the commit. Use the tag. | |
| Nightlies from before the commit: all up to `nightly-2026-11-23-b5c77fc` (published 2026-11-23T21:39Z, after the release commit time, but built from main without the 3 commits: diverged, ahead 3). Also 11-24 `ff5e544`, 11-25 `d5a4f1e`, 11-26 `890d6c8`, 11-27 `f79ae91`, 11-30 `67e986d`. | nightlies list |
| Same commit as a nightly? No. No nightly has sha `ee83568`. Inferred: no nightly has the same bytes. | |
| Same bytes? The 0.1.0 binary differs from every nightly I hashed (also the version text). Not tested against the others. | |

## 6. Compatible platforms and packages (compiler 0.1.0, linux x64, fresh cache)

| Check | Result |
|---|---|
| Declared compat in `roc-lang/basic-cli` | None. Newest release `0.28.1` (2026-11-13): "Use Roc `nightly-2026-11-13-03dce41` or later." README says the same. No release text names 0.1.0. A `main` commit of 2026-12-01 exists, not a release. Source: https://github.com/roc-lang/basic-cli/releases/tag/0.28.1 |
| basic-cli 0.28.1 hello world (`apps/basic_cli_hello.roc`) | `roc check` exit 0, `roc build` exit 0, `roc run` prints `Hello, World!` exit 0. Header with `roc: "0.1.0"` and this platform: `roc check` exit 0. |
| `roc-parser` 7.0.0 (`lukewilliamboswell`, hash `AQYo9jy...`), `roc-semver` 0.2.1 (hash `6BPnjRN...`), `roc-app-header` 0.1.1 (hash `Ev4sYWk...`) with basic-cli 0.28.1 (`apps/packages_probe.roc`) | `roc check` exit 0, `roc build` exit 0. The imports are resolved: a wrong module name (`hdr.AppHeader`) gave "package module is private". The modules used: `parser.Parser`, `semver.Semver`, `hdr.Header`. Only the import lines are checked, no package function is called. |
| Other platforms | not tested. |

Note: the first try of my test app failed with a type error caused by my code (`Stdout.line!` result unused), not by the compiler.

## 7. What upstream says

| Item | Statement | Source |
|---|---|---|
| Announcement | "Roc version 0.1.0, eight years in the making": first numbered release. "version 0.1 is not 1.0". "Things are much more stable these days!" | https://rtfeldman.com/roc-0.1.0 (linked from the front page of https://www.roc-lang.org/) |
| Next release | "The next release after 0.1.0 will most likely be 0.1.1, with bugfixes and performance improvements based on issues people have already reported on 0.1.0 ... Most likely sometime in December 2026." So patch releases 0.1.x are planned. | same |
| Nightlies | "In the meantime, there are automatically-published nightly releases if you want to try the latest compiler built from the previous day's main." Nightlies continue (a nightly was published 2026-11-30 after 0.1.0). | same |
| Stable channel / support policy | Not found. No LTS, no support-window text. A known compiler bug fix "should be in the next release after 0.1.0". | not found |
| Install pages | https://www.roc-lang.org/install/linux and `/macos`: `curl ... https://roc-lang.org/install_roc.sh | sh`, or nixpkgs-unstable, (macOS) `brew install roc-lang/roc/roc`. `/windows`: `irm https://roc-lang.org/install_roc.ps1 | iex` (not read by me). `/other`: build from source. Hello world is fetched from the `main` branch of `roc-lang/roc`. | install pages |
| `install_roc.sh` | `VERSION="0.1.0"`, downloads `roc-<platform>_<arch>-0.1.0.tar.gz` from the release, checks hard-coded sha256 (linux arm64/x86_64, macos arm64/x86_64), extracts, tells the user to add the dir to PATH. No `-safe` text. | https://roc-lang.org/install_roc.sh |

Recommendation for a new user (observed): upstream installers recommend release 0.1.0. They do not mention nightlies or `-safe`.

## 8. Nightlies `-safe` (verified)

| Fact | Observed |
|---|---|
| Tags | `nightly-<date>-<sha>-safe`, next to the plain `nightly-<date>-<sha>`. prerelease false, draft false, immutable true, `target_commitish` `main` for both. |
| First page of `roc-lang/nightlies` (newest first) | `nightly-2026-11-30-67e986d-safe` (pub 2026-11-30T22:42:44Z), `nightly-2026-11-30-67e986d` (22:42:36Z), `...-11-27-f79ae91-safe` / plain (19:38:31Z / :21Z), `...-11-26-890d6c8` -safe/plain (11-26), `...-11-25-d5a4f1e`, `...-11-24-ff5e544`, `...-11-23-b5c77fc`, `...-11-22-3350b1c`, `...-11-21-09f4dc3`, `...-11-20-3b29392`, `...-11-19-54c51c9`, `...-11-18-a520eed`, `...-11-15-f25da45`, `...-11-14-a87808d`, `...-11-13-03dce41`, `...-11-12-ce942d6` (each has both). |
| Since when | In the newest 100 releases (back to 2026-08-28), the oldest `-safe` tag is `nightly-2026-11-07-ad3a5d2-safe` (19 `-safe` tags). None in older ones. So `-safe` exists since about 2026-11-07. |
| Assets of `-safe` | 5 assets only: `roc_nightly-{linux_arm64,linux_x86_64,macos_apple_silicon,macos_x86_64}-<date>-<sha>-safe.tar.gz` and `roc_nightly-windows_x86_64-<date>-<sha>-safe.zip`. No source, no wasm. |
| Plain assets | the 5 compilers + `roc_nightly-source-*` (.tar.gz, .zip) + 3 wasm files. |
| Same commit as plain? | Yes: one `-safe` per plain tag, same date and sha. |
| What it is (upstream body) | "The compiler from nightly-X, built with Zig's ReleaseSafe mode instead of ReleaseFast. Safety checks such as bounds and integer overflow checks stay on. This protects against exploits: seemingly pure Roc code that tricks the compiler into emitting malicious effectful code. With the checks on, such a compiler bug panics instead of silently corrupting memory. It is slower than the regular nightly. `roc version` reports `nightly-2026-11-30-67e986d`, so apps pinned to that nightly work with this build unchanged." |
| Layout | Same as plain, top dir `roc_nightly-<target>-<date>-<sha>-safe/`, members `roc`, `LICENSE`, `legal_details`. Size 95317162 vs 92502668 (plain, tarball) for 11-30 linux x64. |
| `roc version` | Observed: both print `Roc compiler version nightly-2026-11-30-67e986d`. Binary sha256 differs. |
| Comparable variant for 0.1.0? | None found: no `-safe` asset or tag in `roc-lang/roc` releases 0.1.0, RC1, RC2. Inferred: the 0.1.0 binary is the normal (fast) build; I did not check the build mode of the binary. |
| Talon impact | The name prefix `roc_nightly-<target>-` matches `-safe` assets too; the extension is `.tar.gz`. Talon's R-CV2 asset rule "starts with `roc_nightly-<target>-` and ends with `.tar.gz`" would match BOTH the plain and the `-safe` asset only if both are in one release. They are in separate releases (tags differ), so one tag has one match. A tag `...-safe` has its own tag text; Talon must decide if `-safe` tags are accepted (not decided here). Inferred. |

## 9. Not verified

- Windows, macOS and linux arm64 binaries: only listed and digest-checked, not run.
- The 3 wasm assets: not downloaded.
- `install_roc.ps1` (Windows): not read. Homebrew formula and nixpkgs version: not read.
- Does a nightly compiler warn on a `0.1.0` pin: not run. `roc fmt` pin rewrite: source only.
- Whether main has the 3 extra commits under other shas (a cherry-pick): not checked.
- Build mode (ReleaseFast or other) of the 0.1.0 binary: not known.
- Other platforms than basic-cli 0.28.1 (basic-webserver etc.): not tested. roc-parser/semver/app-header function calls: not tested.
- Roc Zulip, GitHub Discussions and other repos (`setup-roc`, `homebrew-roc`, `release-package`): not read. No stable-channel or support-policy text found, which is not proof that none exists.
- Privacy note: the package test needed URLs of the user's own public repositories, so those repo owner names went in the download URLs (and API calls for their release lists). No token, no email, User-Agent was `curl`.
