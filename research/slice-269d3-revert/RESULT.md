# Slice 269d3 mutation check

Script `mutate.sh` (copy in `.tmp/mut-269d3`, deleted at the end; heavy4 slot, 16G, 600 s). Logs: `run1.log`, `gap.log`. L0 drivers `l0-5 l0-6 l0-7 l0-8`; L2 cases `rd50 probe/ps probe/sf publish/ share/sh1-flow share/sh51 share/sh6`.
Base: L0 pass, L2 67 passed, 0 failed (sf37 passed too).

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Compiler.is_official`: nightly only | killed, L0 l0-5 l0-6 l0-7 l0-8 |
| M2 | ShareQueue filter 3: twin not accepted | killed only by L2 `probe/sf33-share-twin` (thin). Gap: Gap3Test |
| M3 | ShareQueue filter 3: a release needs no recorded | killed, L0 l0-8 |
| M4 | Smoke row 5: no recorded check | killed, L0 l0-5 |
| M5 | `ProbeShare.shareable`: no release | killed, L0 l0-7 |
| M6 | `closure_request`: releases by text | killed, L0 l0-7 |
| M7 | window order plain, releases, twins | killed, L0 l0-7 |
| M8 | window order twins first | killed only by L2 `sf33-share-twin` (thin). Gap: Gap3Test |
| M9 | `recorded!`: release not looked up | killed, L2 `rd50-share-release` |
| M10 | `domain` of `rows`: release not in domain | SURVIVED. Gap: `gap/cases/probe/gap-m10-share-release-bot` |
| M11 | `Publish.goes`: listed twin does not go | killed only by L2 `sf37-twin-facts` (thin). Gap: Gap3Test |
| M12 | over 500: oldest dropped whatever the kind | killed, L0 l0-6 |
| M13 | over 500: `take_first` of kept | SURVIVED (not equivalent: with 501 releases and no nightly the kept list has 501). Gap: Gap3Test |
| M14 | over 500: releases dropped first | killed, L0 l0-6 |
| M15 | PublishFlow `sent` without `goes` | killed, L2 `rl1-release-fact`, `sf37-twin-facts` |

Equivalent: none. No kill at the cap, no timeout.
Gap tests: all pass on the unchanged copy and fail on their mutant (`gap.log`). Expected files of the L2 gap case baked on the unchanged copy and read (bot rows stop 0.1.0 and 0.2.0, 1 fact sent, no path).
