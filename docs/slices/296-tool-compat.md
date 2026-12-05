# 296 Tool compatibility from registry facts

Phase: P2. Status: done, 2026-12-05. Design: Q696, Q698 (the user's D10 answer for tools). Rules: R-T30, R-T13, R-T14, R-T16, R-T17, R-T20, R-T21, R-NI8, R-NI17, R-EF3; Registry R-SH3, R-AP4. The user approved the tests and texts, and decided that `built with` prints only after a passed build.

## 1. Scope

| Step | Behavior |
| --- | --- |
| R-T30 step 2 | Candidates: local passes of the closure first (rank 1), then registry passes for the app hash on the host target (rank 2: bot or author runs, R-EF3; hints only with no run, no fail or crash count), each group in R-T17 order. Built in turn; a registry-selected build is recorded (R-T21); a failed build is a local fail and the next candidate builds. |
| Exclusion | A local fail or crash of the tool (check or build, any target), not a hang (R-RC3), excludes a release in every mode: option 2, `--roc installed`, non-interactive step 3. |
| Request | One `GET /v1/artifacts/{app hash}/compat` through the read cache, only when a release is installed, none has a local pass, and the registry is not direct. A failed request: rank 1 only, no stop, no output. |
| Question (R-NI8/R-T14) | 1 download the pin (default), `2) Try the installed compilers: <id>, <id>` (only if any is left), 3 cancel. After a tried build, cancel says "Nothing was downloaded." |
| tool update | The same candidates in turn; then R-NI17 step 4 (non-interactive: R-T16). |
| Project tools, x | The same; ToolsStep carries the registry setting. |
| Output | `built with <id> (pin: <pin>)` only after a passed build. |
| Facts read | One query: per id the build keys on the 5 tool targets (ToolBin.all_targets) and one check key: `facts=6N`. |

Reused package code (the user's request): `candidates_for`, `try_order`, `evidence_keys`, `BuildSkip.decide`, `Facts.load!`, `Matrix.rows/real/shared`, `records.Closure` run decoding, `RegistryCache.get!`, `Registry.artifact_url`, `build_row`, `Facts.save!`, `RocInstall.offer!`, `Prompt.ask!`, `ToolTry.installed!`.

## 2. Tests

- L0: `tests/unit/ToolKnownTest.roc` (driver `l0-24.roc`): `known`, `tryable`, `question`, `question_allowed`, `declined_after_build`.
- L2 new: tool/t30a-registry-pass, t30b-update-registry, t30c-update-fail, t30d-update-next, x/x4-question, ptool/pt17-registry-pass. Changed: tc1-order, tc3-newest, ti3-compiler, ptool/pt2-install; re-baked for the request and the facts count: q679-tu-allow-*, rd38, rd39, rd44, rd45, run/rn3-tools, tc2, ti2-refusals, tu1, tu2, tu3.
- L3: tools/ti2-tool-compiler.

## 3. Verify

- Mutation check: 18 of 18 killed.
- Notes: `Registry.compat_answer` fills the other R-AP17 members to reuse `records.Closure.decode_answer` (a public decoder in packages/records would be cleaner). Git tools send no request (no registry artifact).
- Close run with slice 294, 2026-12-05: see the plan row.
