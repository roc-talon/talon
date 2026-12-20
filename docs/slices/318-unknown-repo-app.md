# Slice 318: `tln` sends a pair (or an app alone) of an unknown repository, so that the first try works

Status: red tests, for the review of the human. Every rule here (UR1 to UR5) is a **proposal**: the design does not say what to do (docs/slices/314c2-tln.md, 11.3, row 2). No production code: stubs with `crash "todo"` only. Source: `docs/slices/314c2-tln.md` (done, c2a), `docs/slices/314c1-registry.md` (N2 to N6), `DESIGN-CLI.md` R-AD35, R-DI4, R-T10.

## 1. Problem and scope

| Item | Content |
| --- | --- |
| Case | The registry does not know `owner/repo` (R-AP1 answers 404, R-AD35). Each release of the repository is a **pair**: a bare platform (or package) and a bare app, no file prefix. Or the user typed `owner/repo/<derived>`. |
| Today | `FullName.read_real!` reads the GitHub list with `Index.candidates`. A release with 2 files of one prefix gives no candidate and the warning of R-DI4. A typed 3-part name keeps only a candidate whose `ident.name` is that name, and a bare file has no name. So no release is sent, and the command stops: exit 2, `<name> has no release that Talon can use...`. |
| Wanted | `tln tool install owner/repo`, `tln tool install owner/repo/<derived>` and `tln x owner/repo` work at the first try. The author does nothing (no `tln publish`, no webhook). |
| In scope | `tln tool install` and `tln x` (R-SC3, R-SC4): the files that Talon sends to the registry in R-AD35 step 3. |
| Not in scope | `tln add` (question Q-318-3: not changed). The registry (no change). The direct mode with no registry (slice 314c2 N16: only the derived name, not changed). The rate limit of the registry (Q-318-2). |

## 2. Facts (checked in the design and the code)

| # | Fact | Source |
| --- | --- | --- |
| F1 | `POST /v1/releases` takes ONE URL. It reads the archive of that file and decides the kind. A bare file that is an `app` gets the derived label (`.../{v}/<derived>-`) and is in the member `apps` of R-AP1. A bare platform or package keeps the plain label. | R-AP68 row 9; slice 314c1 N2 |
| F2 | The registry gives the app its row only when that file is sent. The webhook, the publish and the reconcile send both files of a pair (2 messages, N3). The ingest route has no such rule: it indexes the URL that it gets. | slice 314c1 N3, N8; R-AP68 |
| F3 | The name of a bare file does not tell the kind: a pair is `<hash>.tar.zst` and `<hash>.tar.zst`. `tln` cannot know which file is the app without a download. | R-AP68 row 9 |
| F4 | Today `tln` sends one URL for each candidate: each release of the list (after R-DI3, R-DI5 and the selector) and each file prefix that has exactly 1 file. Order: newest `published_at` first, in a tie the order of the list. 4 at the same time. A release with 2 bare files gives 0 requests. | `FullName.read_real!`, R-AD35 step 3 |
| F5 | A pair gives 0 requests now, so there is no count to keep. A repository with files of 1 prefix gives N requests for N releases. | `FullName.select`, `Index.candidates` |
| F6 | The rate limit of an ingest is 60 requests a minute for each IP (`RL_INGEST`, R-PU34 row 1). | DESIGN-REGISTRY.md |
| F7 | `tln add` of a package of a pair, when the registry knows the repository: it works (the platform or package has the plain label, `add` ignores `apps`: `registry/n9-add-ignores-apps`). When the registry does not know the repository: exit 2 (case `ur8`). | R-DI4, `FullName` |

## 3. Proposed rules (for the human)

| Id | Rule | Pure function |
| --- | --- | --- |
| UR1 | `tln tool install owner/repo` and `tln x owner/repo` on a 404: in each release that has no file with a real prefix whose shown name is the derived name, **each of 1 or 2 bare files is a candidate** (a pair gives 2), in the order of the assets. All candidates go to the ingest, as today. | `Index.send_candidates` |
| UR2 | The same for the typed derived name `owner/repo/<derived>`: both bare files of a pair, or the 1 bare file of an app alone. | `Index.send_candidates` |
| UR3 | A release with 3 bare files or more: no candidate, the warning of R-DI4 (Design Q727 (3), as today). | `Index.send_candidates` |
| UR4 | Any other 3-part name (`owner/repo/engine`): no bare file is sent. The result is that of `Index.tool_candidates` (the files of that name only). | `Index.send_candidates` |
| UR5 | `tln add` and every other caller of `FullName.read!` keep `Index.candidates` (R-DI4): no change. | `Index.candidates` (guard) |

Number of writes (the one question that the human asked):

| Repository | Requests now | Requests after UR1 | Why |
| --- | --- | --- | --- |
| N releases, each a pair | 0 (exit 2) | 2 N | F3: `tln` cannot tell the app from the platform. Both go to the registry. The registry gives each the right label (F1). |
| N releases, each an app alone | N (for the name `owner/repo`), 0 for the typed derived name | N | no change for `owner/repo`; the typed derived name now sends the same N |
| N releases with 1 file of one real prefix | N | N | no change |
| a release with 3 bare files | 0 | 0 | UR3 |

The least number of writes that works is 2 for each release of a pair. A sequence that sends the second file only when the first answer is not an app (the 201 answer has the derived group in `release.group`) would save 1 request for about half of the releases, and it costs a second round trip. Not recommended.

## 4. Cases

L0: `tests/unit/UnknownrepoTest.roc` (11 expects), driver `tests/unit/l0-38.roc`. L2: 8 cases of `tests/commands/cases/registry/`. The generator is `research/slice-318-gen/gen.py` (analog method of slice 314c2a: each case has an analog world that today's code handles, baked and read, then changed in the file names, the GitHub page and the cached answer).

### 4.1 L0

| # | Line | What it shows | Rules | Now |
| --- | --- | --- | --- | --- |
| 1 | 37 | A pair gives 2 candidates, in the order of the assets, no warning, for `o/joy` and `o/joy/joy` | UR1 UR2 | red: todo |
| 2 | 44 | The order of the assets decides (the platform is not found by name) | UR1 | red: todo |
| 3 | 50 | An app alone (1 bare file) is a candidate for both names | UR1 UR2 | red: todo |
| 4 | 57 | The number of writes: pair, app alone, pair are 5 candidates | UR1 | red: todo |
| 5 | 69 | 3 bare files: no candidate and the warning of R-DI4; the neighbours keep theirs | UR3 | red: todo |
| 6 | 82 | A real `joy-<hash>` beside 2 bare files: only the real one, for both names | UR1 UR3 | red: todo |
| 7 | 88 | A bare file and `joy-<hash>`: both for `o/joy`, only the real one for `o/joy/joy` | UR1 UR2 | red: todo |
| 8 | 95 | `o/joy/engine`: the pair is not sent, the R-DI4 warning stays | UR4 | red: todo |
| 9 | 102 | `engine-<hash>` beside a pair: `o/joy/engine` keeps its file, `o/joy` sends all 3 | UR4 UR1 | red: todo |
| 10 | 109 | A draft, `latest` and a bad file name are not sent; `{}` is `BadPage(1)` | R-DI3 R-DI5 | red: todo |
| 11 | 116 | Guard: `Index.candidates` gives no candidate for a pair and the warning | UR5 R-DI4 | green |

### 4.2 L2

| Case | What it shows | Rules | Now |
| --- | --- | --- | --- |
| `registry/ur1-pair-tool-install` | `tool install niclas-ahden/joy`: 404, list with a pair, 2 ingests (platform, app), read again, the line `the app is niclas-ahden/joy/joy`, install, exit 0 | UR1 | red: exit 2, R-DI4 warning, no ingest |
| `registry/ur2-pair-x` | `x niclas-ahden/joy -- a`: the same, the app runs (fake exec, exit 3) | UR1 | red: exit 2 |
| `registry/ur3-pair-full-name` | `tool install niclas-ahden/joy/joy`: the same 2 ingests, no line `the app is` | UR2 | red: exit 2, `niclas-ahden/joy/joy has no release that Talon can use` |
| `registry/ur4-app-alone-full-name` | typed derived name, 1 release with 1 bare file: 1 ingest, `releases: []`, the app in `apps`, install | UR2 | red: exit 2 |
| `registry/ur5-app-alone-short-name` | `owner/repo`, 1 bare file: 1 ingest (not 2), install | UR1 | green (guard: the count stays 1) |
| `registry/ur6-two-pairs` | 2 pair releases: 4 ingests, newest release first, platform before app in each; the install is 0.35.0 | UR1 | red: exit 2, 2 warnings |
| `registry/ur7-three-bare-files` | 3 bare files: the R-DI4 warning, no ingest, exit 2 | UR3 | green (guard) |
| `registry/ur8-add-pair` | `add niclas-ahden/joy --dry-run`, a pair: the R-DI4 warning, no ingest, exit 2 | UR5 Q-318-3 | green (guard) |

### 4.3 What each expected file shows (read by hand)

| Case | stdout | stderr | exit of `tln` |
| --- | --- | --- | --- |
| ur1, ur6 | `installed joy 0.35.0 (niclas-ahden/joy/joy)` | `niclas-ahden/joy: the app is niclas-ahden/joy/joy`, the platform line, `building niclas-ahden/joy/joy 0.35.0 with nightly-2026-10-14-38a3029` | 0 |
| ur2 | none | the same 3 lines | 3 (the fake exec) |
| ur3, ur4 | `installed joy 0.35.0 (niclas-ahden/joy/joy)` | the platform line, `building ...` (no line `the app is`) | 0 |
| ur5 | as ur1 | as ur1 | 0 |
| ur7 | none | `warning: niclas-ahden/joy 0.35.0: the release has 3 package assets with no prefix (<3 hashes>). They are not candidates.` and `tln: error[usage]: niclas-ahden/joy has no release that Talon can use. A release needs one <hash>.tar.zst asset and must not be a draft or a prerelease.` | 2 |
| ur8 | none | the warning (2 files) and the same error text | 2 |

`calls.log` of ur1: the guard `GET /repos/niclas-ahden/joy`, `GET` R-AP1 (404), the GitHub list, `programs curl`, `http_all limit=4`, 2 `POST /v1/releases` (the bare platform URL, then the bare app URL), `GET` R-AP1 with `Cache-Control: no-cache` and `Talon-Bookmark: 0000000b-...` (the larger), then the flow of `registry/n1-short-name`. For ur3 the second bookmark is the larger one too. No expected file has a `/home/` path. The first line with the version has the token `<tln-version>`.

## 5. Proposed texts

No new text. The warning of R-DI4, `FullName.no_candidate`, `FullName.skip_warning` and the line `the app is` (K9) are used as they are. A refusal of the registry for one file of a pair (a 422 `name_occupied`, for example) is a skip warning of R-AD35 step 3 and does not stop the command when the other file is indexed.

## 6. Questions (stop until answered) and recommendations

| # | Question | Recommendation |
| --- | --- | --- |
| Q-318-1 | UR1 to UR4 (the rules above): is a pair sent as 2 ingests? | Yes. It is the only way to give the app its row at the first try (F1 to F3). |
| Q-318-2 | The limit of an IP is 60 requests a minute (F6). A repository with more than 30 pair releases gets a 429 at the 61st request: exit 15 (R-AP25). Today the same happens for more than 60 single-file releases. After the 429 the already sent releases are indexed (200 at the next run, no GitHub read), so the second run of the command works. Do we send fewer releases? | Not in this slice. Later: with no selector, send only the files of the newest release that has a candidate (2 requests), the rest by the webhook and the reconcile. It changes the rule of R-AD35 step 3 ("for each candidate") and the count of today for single-file repositories, so it is a question for the design. |
| Q-318-3 | `tln add owner/repo` of a package in a repository whose releases are pairs, and the registry does not know the repository: exit 2 today (case `ur8`: R-DI4 gives no candidate for 2 bare files). Is it in scope? | Out of scope; do not change it in this slice. When the registry knows the repository (publish, webhook), `add` works. If the human wants it: send both files for `add` too (A). The cost is the same 2 requests for each release, and the app row of each release is a write that `add` does not need. The other choice (B): no change, and the author runs `tln publish` once. Recommendation: B for now. If A: one new `app` field for `add` in `FullName.read_real!`, the text of R-DI4 changes, and `ur8` changes. |
| Q-318-4 | `tln tool install owner/repo` in the direct mode (no registry): a pair is still the R-DI4 warning (slice 314c2 P3: only the derived name has the pair rule). Same gap? | Not in this slice. The direct mode reads the header of each file (`first_app!`), so `Index.send_candidates` could be reused there. |
| Q-318-5 | One file of a pair is refused (422) and the other is indexed (for example the registry refuses the app: no name, N1 of 314c1). The second read has no app: the failure is `has no release with an app bundle` (exit 2) after one warning. Is the text enough? | Yes. The warning names the file and the `type` of the problem. |

## 7. Stubs and places to change

| File | Stub / change |
| --- | --- |
| `cli/lib/Index.roc` | `send_candidates : { owner : Str, repo : Str, pages : List(Str), known : List(Str), name : Str } -> Try({ list : List(Candidate), warnings : List(Str) }, [BadPage(U64)])`, `crash "todo"`, the table of UR1 to UR4 in the doc text. A possible body: `read_pages` with `derived` set when `name` is `owner/repo` or its derived name (`Ident.app_name`), then `Index.of_name`. |
| `cli/lib/FullName.roc` | `read_real!` gets a new field for the tool commands (for example `app : Bool`). With it: `Index.send_candidates({ owner, repo, pages, known, name })` in place of `Index.candidates`. `read!` and `read_via!` give `Bool.False`. The filter `own_only` stays valid (the derived identity of a bare file has the derived name). |
| `cli/lib/ToolFlow.roc` (line 415) | gives the field `Bool.True`. `PickFlow`, `Init`, `SuccessorFlow` give `Bool.False`. |
| DESIGN-CLI.md | R-AD35 step 1 (a sentence for the tool commands), R-DI4 (the pair is a candidate for `tln tool install` and `tln x` on a 404). Design Q number: ask for the next free one. |

Risk for the code agent: if `Index.send_candidates` is used for every caller, `registry/ad35-ingest` (a harness case of `FullName.read!`) and `registry/ur8-add-pair` change. The first has a release with 2 bare files that must stay "no candidate and a warning". Keep the new field.

## 8. Old expectations that change

None. Run of the full L2 tree with a throwaway implementation (removed) that used `send_candidates` for every caller: 1185 passed, 5 failed: `registry/ad35-ingest` and `registry/ur8-add-pair` (a caller that is not a tool command, see the risk above), and 3 cases of slice 317 (not related). With the field for the tool commands only, no old case changes.

## 9. Results

| Step | Result |
| --- | --- |
| `scripts/test.sh check fmt` | pass |
| `scripts/test.sh l0 l2`, stubs only | l0: 41 drivers, 39 pass; `l0-38` (this slice) 1 passed, 10 failed (`todo`); `l0-39` is slice 317. l2: 1190 cases, 1182 passed, 8 failed (5 of this slice: ur1, ur2, ur3, ur4, ur6; 3 of slice 317). All 1177 old cases pass. |
| Throwaway implementation (`Index.send_candidates` + the call in `read_real!`, removed) | `l0-38`: 11 of 11 pass. L2: ur1 to ur7 pass, `ur8` fails (it is the guard that the throwaway broke: `add` changed). So `ur8` finds a code that changes `add`. |
| A bug that the throwaway found in my cases | ur3 expected the bookmark of the first ingest; with 2 ingests the largest is the second. Fixed in the generator and in the case. |

## 10. Not verified

| What | Why |
| --- | --- |
| A real Worker with a bare pair | No L3 case. The proof of slice 314c1 (N2, N3) is on the Worker side, and `registry/cw11-tool-derived` covers a read with `apps`. A new L3 case would need the seed to hold a GitHub list with 2 bare files. Proposal: add one `cw12` case after the human decides Q-318-1. |
| The 60 a minute limit | Not run (no stress test, no write to the live registry). |
| The 422 of one file of a pair (Q-318-5) | No case. |
| `OPT=speed` builds, L3, W-layers | Not run. Nothing of them changes. |
