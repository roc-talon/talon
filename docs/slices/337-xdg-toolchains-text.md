# 337 The exit 13 text names the toolchains dir (Design Q741)

Phase: P1. Status: red tests written (2026-12-21), scope widened to all stops by the user (2026-12-22); waits for the code agent.

Source: a report that rocco-engine sets `XDG_CACHE_HOME` to a private dir before `roc bundle`. The shim looks in `$XDG_CACHE_HOME/roc/toolchains/` (R-LY5), finds nothing, and stops with exit 13 although `~/.cache/roc/toolchains/0.1.0/roc` exists. User decision, 2026-12-21: keep R-LY5 (no fallback, no new variable). The text names the dir.

## Design

| Item | Value |
| --- | --- |
| Design row | Q741 (DESIGN.md) |
| CLI rows | R-LY11 (new), R-DL8 (pointer) in DESIGN-CLI.md |
| Text (TW24 proposal) | the first line as now, then `  searched: <cache>/toolchains`, and ` (the cache root follows XDG_CACHE_HOME)` only when `XDG_CACHE_HOME` applied. Windows: `LOCALAPPDATA` is named when it applied. |

## Tests (red)

| Layer | Test | Rules |
| --- | --- | --- |
| L0 | `tests/unit/SearchedTest.roc` (in `l0-1.roc`): `Roots.searched_line(os, env)` and `Fail.with_searched(fail, line)` | R-LY11, R-LY5, R-LY10, R-CR1 |
| L2 | `proxy/px23-searched-xdg`: the shim with `XDG_CACHE_HOME` set, and without | R-DL8, R-DL10, R-LY5, R-LY11 |
| L2 | `consent/dl4-searched-xdg`: `tln verify` with `TALON_AUTO_INSTALL=no`, with `XDG_CACHE_HOME` set, and with another home | R-DL5, R-DL10, R-LY5, R-LY11, R-NS2 |
| L2 | `tool/ti5-pin-no-source`: `tool install` of an app whose `roc:` pin is a user-channel build that is not installed (stop kind 3, no existing L2 case) | R-T16, R-DL1, R-LY5, R-LY11 |
| L2, L3 | 42 L2 and 16 L3 existing expected files get the new line by hand (58 files, 2 rounds; the lists are in the report of the slice) | R-LY11 |

New function shapes for the code agent (the tests fix them): `Roots.searched_line : [Linux, Macos, Windows, Other(Str)], List((Str, Str)) -> Try(Str, Fail)` and `Fail.with_searched : Fail, Str -> Fail` (the message gets `\n` and the line; an empty line changes nothing). The existing unit tests of `Proxy.missing`, `SafeRoc.missing` and `Consent` texts do not change: the caller adds the line.

## Questions (TW17)

| # | Question | Answer |
| --- | --- | --- |
| Q741-1 | The other texts of a missing compiler have no new line in this slice. Do they get it? | The user, 2026-12-22: all of them. R-LY11 has 7 kinds of stop (the table in DESIGN-CLI.md). Out of the rule: notes, warnings, prompt questions, exit 15, `no compiler is selected`, `budget` failures of `probe`. Zig (`zig <v> is not installed. Nothing was downloaded.`) is in the rule (user, 2026-12-22). |

## Open points for the code agent

| # | Point |
| --- | --- |
| 1 | `roc_install_declined` (answer No to a `roc install` or proxy download prompt) has no case: `Prompt.ask!` gets `flag: Ok(Yes)` there, so no existing fx gives a No. It gets the line by the same rule, with no test. |
| 3 | `Consent.zig_install_declined` (`ZigInstall.install_missing!`) has no case, for the same reason as point 1 (`flag: Ok(Yes)`), and no baked text. It gets the line, with no test. `tests/unit/ZigTest.roc` keeps the pure text. |
| 2 | `Compiler.not_installed` (`Compiler.require`) and `ToolUpdate`'s non-nightly stop have no baked text in any case. They get the line by the same rule, with no test. |
