# 301 A fork build pinned in the app header

Phase: P2. Status: done, 2026-12-09. Design: Q708. Rules (CLI): R-CH6, R-CH9, R-CH14, R-CH15, R-CH17, R-R4, R-PD12, R-PD19, R-CV1, R-PH8, R-PUB4 item 13. Rules (Resolution): R-SO10, R-SO11, R-SO17, R-NS7.

Reason: the user's reify fork (Karakatiza666/roc) will read its own `nightly-reify-...` pin. The fork change is in that repository, done by another session, and not yet published.

## 1. Scope

| Topic | Behavior |
| --- | --- |
| Pin form | An app pins a user-channel build in its header `roc:` with the tag text `<tag-prefix><date>-<sha>`. |
| Header-pinnable | Only tag-prefix `nightly-<name>-`. |
| Mapping | By tag-prefix: the project table first, then `config.toml`. |
| `roc use` | Writes the header and a `[channels.<name>]` table. No `[toolchain] roc` key; an old key moves. |
| Packages, platforms | Keep the `talon.toml` form. |
| Workspace | The header form only when each member is an app. |
| Header vs key | R-SO17. |
| PATH roc with a fork tag | A channel build only with a config table. With 2 tables: a local build. |
| `cache gc` | Keeps header-pinned builds. Warnings: no table; 2 tables. |
| `publish` | Refuses a fork pin in the project header (exit 2). |

## 2. Known cost

| Item | Fact |
| --- | --- |
| Official roc, current reify | Reject `roc: "nightly-reify-..."` as an invalid roc version (checked on nightly-2026-11-27 and reify 2026-11-30). |
| tln 0.0.4 | `tln cache gc` removes a build that only a fork header pin names. Needs a release note. |

## 3. Code

`cli/lib/Channel.roc` (`header_pinnable`, `fork_name`, `header_channel`, `header_tag`, `path_build`, `gc_pin`, `header_use_edit`, and others), `Base.roc`, `Locked.roc`, `ResolveLoad.roc`, `ResolveBase.roc`, `InstallFlow.roc`, `Proxy.roc`, `OnPath.roc`, `PathRoc.roc`, `RocUse.roc`, `ManageUse.roc`, `Upgrade.roc`, `Install.roc`, `Update.roc`, `CacheGc.roc`, `PublishFlow.roc` (all in `cli/lib/`).

## 4. Tests

- L0: `tests/unit/ChannelheaderTest.roc`, driver `tests/unit/l0-27.roc`.
- Scenarios: `compilers/ch6-header-pin-proxy`, `compilers/ch6-path-fork-tag`, `compilers/ch14-header-pin-use`, `compilers/ch14-header-pin-workspace`, `compilers/ch15-header-pin-upgrade`, `cache/ch17-gc-header-pin`, `registry/ch6-publish-fork-pin`.
- L2 `channels` cases `ch14-use`, `ch14-use-ref`, `ch15-upgrade`, `ch15-upgrade-fallback`, `ch15-upgrade-young` now use tag-prefix `reify-` (not header-pinnable), to keep the `talon.toml` form tested.

## 5. Follow-up

Slice 302: R-PH8 for a project with no pin. A PATH fork roc is written as tag text by `upgrade roc` and `roc use`, and `Install.compiler!` passes no channel tables.

## 6. Verify

- Close run, 2026-12-09 (capped): check, fmt, selftest, l0, l2, l3 pass; `install/test.sh` 124 passed; TW20 budget warnings only.
