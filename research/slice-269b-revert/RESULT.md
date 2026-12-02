# Slice 269b mutation check (test agent, TW12)

Script: `mutate.sh` (logs `run-first.log`, `run-rerun-M1-M9.log`). Mutants are made in a copy (`.tmp/mut-269b`, rsync without .tmp, .git, node_modules, .work, cloudflare-workers, research, conformance, .claude, docs; deleted by a trap). The shared `cli/` and `tests/` were not written. Each roc run: 16G cap, no swap, 600 s, heavy lock. No cap was hit. ROC and ROC_WORKER are the compilers `nightly-2026-11-13-03dce41` and `nightly-2026-11-27-f79ae91` of `cloudflare-workers/.cache/nightlies/`.
Order: the L0 modules that cover the mutant (a mini driver), then, if they pass, the L2 cases that cover it. Base (unchanged copy, working tree of 2026-12-02): L0 (ReleasesTest, ToolchainTest, ConsentTest, ProxyTest, ToolTest, ToolCompilerTest, GcTest) pass; L2 21 cases pass. A kill by L0 was checked for "0 compiler errors", so it is a failed expect, not a compile error.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Nightlies.equal_asset`: a PREFIX of the name (`roc-<target>-<tag>...`) matches, not equality | killed by L0 ReleasesTest (1 expect). First form of the mutant (only `==` replaced by `starts_with`) PASSED everything: it is equivalent, because `read_asset` (`Nightlies.roc:665`) takes `name.starts_with(want)` and `ends_with(extension)` with `want` the full name. Only the full prefix form is a real mutant |
| M2 | `stable_releases`: a page that is no JSON array is skipped (no `BadPage`) | killed by L0 ReleasesTest (1) |
| M3 | `Nightlies.order`: releases in text order, not version order | killed by L0 (2 expects: ReleasesTest, ToolchainTest) |
| M4 | `Toolchain.domain`: a prerelease is in `auto` | killed by L0 (1) |
| M5 | `Toolchain.domain`: with the switch off no release is in `auto` (the old empty domain) | killed by L0 (1) |
| M6 | `named_source`: `Unread` gives `Github` (a failed list is "not listed") | killed by L0 ReleasesTest (1) |
| M7 | `RocInstall.named_offer!`: the registry row seen once (source `registry`) is not checked (no exit 16 for "listed before, gone now") | SURVIVED L0 and L2 (ri1, ri3, ri4, ri5, ri7). Gap test below |
| M8 | `named_offer!`: the first-seen row is written before the consent | killed by L2 `roc/ri1-install-unlisted` and `roc/ri2-install-unlisted-no-consent` (both fail). L0 cannot see it |
| M9 | `Nightlies.list_of!`: default `fall` false (list-only commands lose the R-RG9 fall back) | killed by L2 `registry/rg9-list-then-closure` only (1 of 14 rg9 cases). My first filter (rg9-upgrade-list-then-closure, rg9-toolchains-down, cache/cv1-view) let it survive: the list-only path is `PickLoop.roc:516` and no `fall` is given there |
| M10 | `NightlyFlow.listed!`: a compiler download keeps the fall back (`fall: Bool.True`) | killed by L2 `registry/rg9-upgrade-list-then-closure`; `rg9-toolchains-down` passes |
| M11 | `Nightlies.list_lines!`: a failed release list stops the run (no note, no go on with the nightlies) | killed by L2 `roc/ri14-direct-release-list`; `roc/cv1-pins` and `roc/up1-update` pass (their routes give `[]`) |
| M12 | `Pin.has_source`: the gate lets a `git-*` build pass | killed by L0 (4 expects: Consent, Proxy, Tool, ToolCompiler) |
| M13 | `Clean.list_asks`: `cache list` does not count `files-v2` | killed by L2 `cache/ri18-files-v2` (L0 GcTest passes; it does not cover `list_asks`) |

Result: 13 mutants. Killed by L0: M1, M2, M3, M4, M5, M6, M12 (7). Killed by L2 only: M8, M9, M10, M11, M13 (5). Survived: M7 (1). L3 and the full suite were not run.

Notes:
- GC never removes `files-v2` (`Gc.is_build_name`, `Gc.roc:268`, not a 269b file) was not mutated: it is the guard in `GcTest` and `cache/ri18-files-v2` runs 3 and 4. To check it later: add `"files-v2"` to the prefixes list there and run GcTest and ri18.
- M9 and M10 are each killed by one rg9 case. Each rule has a single case that sees it. A unit test of `Nightlies.list_plain!` is not possible (it takes an `Fx`), so the L2 case is the right layer.
- M7: `Nightlies.named_source` with `seen: Bool.True` is tested in L0 (ReleasesTest). The wiring (`named_offer!` reads the first-seen rows, finds the source `registry`, passes `seen: True`) has no case. `RocInstall.roc` `run` passes `seen: Bool.False` for the list path, so only `named_offer!` sets it.

## Gap test (case dir here; green on the unchanged copy, red on the mutant; checked by `gap.sh`)

`gap.sh`: unchanged copy "commands: 1 passed, 0 failed"; M7 "commands: 0 passed, 1 failed". The case is copied into a copy of the tree; the shared tests are not edited. `GEN=1 gap.sh` makes the `expect/` files (read: exit 16, the `was in the registry list before` text of `Nightlies.named_source`, the calls stop after the GitHub tag request and the first-seen read, no download, no new row; the tree diff shows only the registry list cache and the 3 rows of the registry list).

| Mutant | Case dir | Where to add | Rule |
| --- | --- | --- | --- |
| M7 | `gap-M7-seen-gone/` | `tests/commands/cases/roc/ri19-seen-listed-gone/` (any free id; ask first, memory: ids are shared) | Q647 Q651 (D) R-CV6, B6, B7: `roc install 0.1.0 --yes`, registry set, the list does not have `0.1.0`, `compat.tsv` has the row of `0.1.0` with the source `registry` and the SAME sha256 as the GitHub tag answer: exit 16, `0.1.0 was in the registry list before, and the registry no longer lists it. Talon does not take it from GitHub.` |

The case is a copy of `roc/ri4-first-seen-other` run 1 with the source `registry` in place of `github-digest` and the sha256 that GitHub gives now (so R-CV6 `Changed` does not fire, only the `seen` check does).
