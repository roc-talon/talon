# 330 init applies R-DI6, the skip warning prints the detail, the R-DI4 hint (Design Q734)

Phase: P1. Status: red tests written (2026-12-22); waits for the human review.

Source: Design Q734, last sentence (decided by the user, 2026-12-21): "CLI fixes A (init applies R-DI6), B (the skip warning prints the `detail`) ... go to the CLI design session", and Q734 (3): the warning may add a hint (one file prefix for each package, output text, TW24). Fix E (R-SM2 stubs) is slice 331, not this slice.

## Design

| Item | Value |
| --- | --- |
| Design row | Q734 (DESIGN.md, decided; no change in this slice) |
| CLI rows | R-IN1 (fix A), R-DI6 (pointer to R-IN1), R-AD35 step 3 (fix B), R-DI4 (the hint), each with "(slice 330, Design Q734)" |

## Rules

R-IN1, R-IN9, R-DI6, R-DI4, R-AD35 (step 3), R-ID3, R-EC2 (Design Q734, Q664 (3), Q279-4, Q727).

### A. `init --platform owner/repo` applies the stop of R-DI6

The gap: `tln add owner/repo` stops with exit 2 when the newest release has only prefixed packages (`Index.only_prefixed`, `PickIndex.prepare!`, slice 279b). `tln init --platform owner/repo` has no such stop: `Init.start` and `Init.named` take the URL form of the newest candidate (`Index.new_entry`), so a release with only prefixed packages gives the first prefixed package with no word. `--platform owner/repo/<shown>` already keeps only its own candidates (`Index.of_name` in `direct`, `ClosureIndex.candidates` with a registry, Q279-5); it does not change.

| # | Case | Result |
| --- | --- | --- |
| A1 | `--platform owner/repo`, the start release (the newest candidate that `min-release-age` allows) has only prefixed packages | Exit 2, `<owner>/<repo> <tag> has only prefixed packages: <shown name>, <shown name>. Name one of them.` (the text of R-DI6, the same as `add`), before any file is written. The warnings of the release list come first. |
| A2 | `--platform owner/repo@<version>`, the named release has only prefixed packages | The same stop and text, with the named release |
| A3 | The start release has a bare package | No change: the bare package (R-DI6, the tie rule of `Index.newest_admitted`) |
| A4 | `--platform owner/repo/<shown>` | No change |

The same in `direct` mode and with a registry.

### B. The skip warning prints the `detail`

R-AD35 step 3: a 409 or 422 answer to an ingest. `FullName.skip_warning` adds `: <detail>` after the type. The `detail` is printed as the registry gives it, with the white space at the two ends removed, and Talon adds no full stop. An empty `detail` (also white space only, or no `detail` member) gives the text of today. No problem details: the text of today.

### H. The R-DI4 hint

Each R-DI4 warning of 2 or more package assets with one (stable) prefix, or with no prefix, gets a second line in the same warning text (`Index` `read_pages`, the one place that makes the text): two spaces, then the words of the user. So `direct`, the ingest of R-AD35, the tool rules (Q727) and `init` all show it.

## Output (proposed, R-OUT2, TW24)

| Id | Text |
| --- | --- |
| A | `tln: error[usage]: acme/mpf 0.1.0 has only prefixed packages: acme/mpf/engine, acme/mpf/other. Name one of them.` (the text of add/pf3-only-prefixed, slice 279b P8; no new text) |
| D1 | `warning: acme/twin 1.0.0: skipped, the registry answered 422 (/errors/not-a-candidate): the release 1.0.0 has 2 package assets <hash>.tar.zst, not 1` |
| D1 (409) | `warning: acme/twin 2.0.0: skipped, the registry answered 409 (/errors/label-conflict): the label has another hash in the index. Release a new version.` |
| D1 (no detail) | `warning: acme/lib 1.3.0: skipped, the registry answered 422 (/errors/not-a-candidate).` (as today) |
| H1 | `warning: acme/two 0.2.0: the release has 2 package assets with no prefix (<a>, <b>). They are not candidates.` then the line `  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst.` |

No `--json` change: the warnings are on stderr only (R-J2).

## Tests

| Layer | Test | Checks |
| --- | --- | --- |
| L0 | `tests/unit/FullnameTest.roc` (in `l0-1.roc`): `FullName.skip_warning` with the detail `x` (409, 422; changed expects), a real 422 detail, a padded 409 detail with a full stop, and an empty, a blank and a missing detail (guard, green now) | R-AD35 step 3, D1 |
| L0 | The R-DI4 warning text with the hint line: `IndexTest` (3 texts in 2 expects), `AppBesideTest`, `AppnameTest` (2 texts in 1 expect), `Appname2Test`, `UnknownrepoTest` (3), `VersionInPrefixTest`: 11 texts in 9 expects | R-DI4, H1 |
| L2 | `init/q734-only-prefixed` (direct): `tln init --platform acme/mpf`; 0.2.0 has 2 bare assets (the warning with the hint), 0.1.0 has `engine-` and `other-`: exit 2, no file | R-IN1, R-DI6, R-DI4, R-ID3, R-EC2 |
| L2 | `registry/q734-init-only-prefixed` (registry): `tln init --platform acme/pfx@0.24.0`, each release is `engine-` only: exit 2 after the R-AP1 read, no file | R-IN1, R-IN9, R-DI6, R-ID3, R-AP1 |
| L2 | `registry/q734-ingest-detail` (registry, `fullname`): 409 and 422 with real details: both warnings print the detail, exit 2 | R-AD35, R-AP9, R-AP21 |
| L2, L3 | Hand edits of existing expected files (below) | R-DI4, R-AD35 |

### Existing expected files changed by hand

| File | Change |
| --- | --- |
| `tests/commands/cases/registry/ad35-ingest/expect/stderr` | hint line; `: x` on the 409 and the 422 warning |
| `tests/commands/cases/registry/ad35-no-ingested/expect/stderr` | `: x` on 3 warnings (409, 422, 409) |
| `tests/commands/cases/registry/ur7-three-bare-files/expect/stderr` | hint line |
| `tests/commands/cases/registry/ur8-add-pair/expect/stderr` | hint line |
| `tests/scenarios/index/di1-github-pages/expect/stderr` (L3) | hint line after each of the 5 warnings |
| `tests/scenarios/add/ad3-registry-ingest-skip/expect/stderr` (L3) | `: x` on the 409 warning |

The `rules` file of each L2 case above has one more line for slice 330. The 2 L3 cases were run (`tests/run.sh`): each fails only on these lines.

## Red results (2026-12-22, the code of `e862d2244`)

| Run | Result |
| --- | --- |
| L2, all cases | 1225 pass, 8 fail: the 7 cases of this slice (only the lines above; `init/q734-only-prefixed` and `registry/q734-init-only-prefixed` make `main.roc` with exit 0), and `init/q736-stub-functions` of slice 331 |
| L0 | `l0-1` 4 fail (FullnameTest lines 65, 67, 72, 77), `l0-5` 3 fail (IndexTest 55, 418; SmokeTest 232 is of slice 331), `l0-32`, `l0-35`, `l0-36`, `l0-40` 1 fail each, `l0-38` 3 fail. Each fail is only the hint line or the detail. |
| L3 | `index/di1-github-pages`, `add/ad3-registry-ingest-skip`: fail only on the hint line and on `: x` |

## Out of scope

- The registry `detail` of an ingest refusal with the hint (Q734 (3) "the ingest `detail` may add a hint"): a Worker change, a registry slice.
- `tln publish`: its R-DI4 failure text (`... A release has one for each prefix.`) is an error, not the warning; no change.
- Fix E (R-SM2 stubs): slice 331.

## Questions (TW17)

| # | Question | Note |
| --- | --- | --- |
| Q330-1 | Fix A: the stop looks at the release that `init` starts at, after `min-release-age` (R-IN1: "at its newest release that `min-release-age` allows"). `tln add` looks at the newest candidate that the selector admits, with no age rule (the age rule is applied later, by the solver). So when the newest release is young and has only prefixed packages and an older release has a bare package, `add` stops and `init` starts at the older bare package. The R-IN1 row says this reading. Accept, or should `init` stop as `add` does? | No test fixes this edge. |
| Q330-2 | Fix B: the brief and the user note name the 422 detail. The skip warning is the same text for 409 and 422, so the proposal prints the detail for both. Accept, or 422 only (then 3 existing files and 2 L0 expects keep the 409 text)? | Output text (TW24) |
| Q330-3 | The hint is a second line with 2 spaces and no label (the form of R-LY11's continuation line, with no `hint:` word). Accept, or `  hint: Give each ...`? | Output text (TW24) |

## Disputes (from the code agent)

None.

## Verify results (2026-12-22)

Code: `cli/lib/Init.roc` (`Init.only_prefixed` reuses `Index.only_prefixed`), `cli/lib/FullName.roc`, `cli/lib/Index.roc`. The code agent: check and fmt pass, L2 1232 pass, L3 155 pass (only the slice 331 case red at that time). The capped close run with the slice 331 code in the same tree, `scripts/test.sh check fmt l0 l2 l3`:

| Step | Result | Seconds | Budget |
| --- | --- | --- | --- |
| check | pass | 0.6 | 10 |
| fmt | pass | 0.6 | 5 |
| l0 | pass | 16.8 | 10 (WARN) |
| l2 | pass, 1233 cases | 48.8 | 30 (WARN) |
| l3 | pass, 156 cases, 29 skipped | 19.3 | 60 |

The 2 WARN lines are time budgets only (TW26).
