# Slice 315: a tool whose app header has no `roc:` pin

Status: the design is accepted by the user on 2026-12-20 (Design Q725). Next: tests. `tln` only: the registry does not change.

## 1. Scope

| Part | Content |
| --- | --- |
| Commands | Each command that uses the order of CLI R-T30: `tool install` (also `--git`), `x`, a project tool build (R-PT6), `tool update`. `tool rebuild` keeps its own rule |
| Today | R-T29: exit code 2, `<name> <version> has no roc: pin in its app header, so tln cannot tell which compiler to build with` |
| Not in this slice | An app with a pin (no change at all). The `roc:` entry of the platform (it is never read for a tool) |

## 2. Rules

| Id | Rule |
| --- | --- |
| U1 | No pin is not a failure. The order is U2, U3, U4 |
| U2 | **Known to work.** R-T30 step 2 with no change: an installed release with a local pass, then one with a registry pass (the fail rules of R-T30 hold) |
| U3 | **Try the installed releases** that U2 did not try and that have no local fail: the selected compiler first, then newer before older (R-T17 has no epoch of a pin here). `roc check`, then `roc build` (R-T18, R-T19). No prompt and no flag, also in non-interactive mode, because nothing is downloaded. A local build is never tried (R-T30) |
| U4 | **Download.** No installed release works, or none is installed. The candidate is the newest release that the registry knows to pass for this app hash on the host target, else the newest release of the channel (R-SO23). The consent is as for a pin: the prompt (download, cancel), `--yes`, `TALON_AUTO_INSTALL` (R-DL1 to R-DL6). With no person and no consent: exit code 13, and the text names the flags |
| U5 | A candidate of U4 that already failed for this app on this machine is not offered. No candidate is left: stop, with the first error line of each release that was tried (the list of R-T20) |
| U6 | With nothing installed, the unpack of the bundle already needs a compiler (R-FE4). The release that this consent installed is then an installed release, and U3 tries it. So one install asks one time when that release works |
| U7 | `--roc installed`: U2 and U3 only, then as R-T30 says for that flag. `--roc pinned`: exit code 2, because there is no pin |
| U8 | One line on stderr says which release built the tool and that the author names none |
| U9 | Each pass and fail of the try is a local fact (R-T21), so the next install of this app uses U2 |
| U10 | `tools.json` records the release of the build, as today |
| U11 | `direct`, or a failed compat request: only local facts count, with no stop (R-T30). The candidate of U4 is then the newest of the channel |
