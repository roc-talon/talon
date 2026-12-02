# Slice 277a mutation check

Scripts: `mutate.sh` (log `run.log`, base in `base.log`), `gap.sh` (log `gap.log`). Mutants are made in a copy (`.tmp/mut-277a`, `.tmp/mut-277a-gap`; deleted by a trap). The shared `cli/` and `tests/` were not written. Each roc run: 16G cap, no swap, 600 s, first free heavy slot. No cap was hit.
Base (unchanged copy): L0 SafeTwinTest, PinTest, NightliesTest, ChannelreleaseTest, ToolchainTest, CompilerTest, ManageTest pass. L2 `roc/sf1..sf6`, `proxy/sf7`, `proxy/sf8`: 8 passed. L2 `roc/` and `proxy/`: 62 passed.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `PinOrder.roc` `same_id`: 2 twins in 2 tag forms are not one id | killed by L0 (SafeTwinTest or PinTest, 2 expects) |
| M2 | `PinOrder.roc` `order_of`: the times of twin rows are not read as times of the plain ids | SURVIVED L0 and L2 `roc/ proxy/`. Gap G2 |
| M3 | `Pin.roc` `admits`: `Any` admits a twin | SURVIVED L0 and L2 `roc/ proxy/`. Gap G3 |
| M4 | `Nightlies.roc` `read_asset`: a plain id also takes a `-safe` asset | killed by L0 (SafeTwinTest or ChannelreleaseTest, 2 expects) |
| M5 | `Nightlies.roc` `by_name`: a prefix matches a twin | killed by L0 (SafeTwinTest, 1 expect) |
| M6 | `Toolchain.roc` `domain`: a twin is in `auto` | killed by L2 `roc/sf4-auto-never-twin` (L0 passes) |
| M7 | `RocInstall.roc` `install!`: a twin install sets the default | killed by L2 `sf1`, `sf3`, `sf5` |
| M8 | `RocManage.roc` `default_flow!`: `default X-safe` is not refused | killed by L2 `sf2`, `sf6` |
| M9 | `ManageUse.roc` `read_use`: `use X-safe` is not refused | killed by L2 `sf2` |
| M10 | `Compiler.roc` `toolchain_of`: `ROC_TOOLCHAIN=X-safe` is not accepted (`Pin.is_id` for `Pin.is_name`) | killed by L0 (SafeTwinTest or CompilerTest, 1 expect) |

Result: 10 mutants. Killed 8 (M1, M4, M5, M10 by L0; M6 to M9 by L2 only). Survived 2: M2, M3. No equivalent mutant found.
Not mutated: `Locked.roc` exit 19 text, `Intent.roc` hint switch, `RocInstall` `flow!` (default of an "already installed" twin), the note after a download, `PinOrder.is_stable` guard, `Pin.twin_of`, `Pin.has_source`.

Why M2 survives: the only twin-order rows have `times: []` or tags that differ in the date, and the cases that call `Pin.order` with times use plain ids. With no times, `nightly_order` goes to the sha text, so the mapping of the times is never read.
Why M3 survives: `Toolchain.domain` already cuts the twins from `auto` (M6), so no L0 or L2 test calls `Pin.admits` with `Any` and a twin id. The guard is a second line of defence for a public function, not an equivalent mutant (a caller that passes a twin id to `admits` gets a different answer).

## Gap tests (`gap/GapTwinTest.roc`, 2 expects; `gap.sh` checks them)

`gap.log`: unchanged copy: pass. M2: "1 passed, 1 failed" (G2). M3: "1 passed, 1 failed" (G3). Move the expects into `tests/unit/SafeTwinTest.roc` (no new driver needed then).

| Mutant | Expect | Change | Rules |
| --- | --- | --- | --- |
| M2 | G2 | 2 twins of the same day, the sha text says `a` before `b`, the twin rows say `a` published later: `Pin.order` gives `[After, Before]` for `(a, b)` and `(b, a)` | R-NS1, Q277a-2 (a) |
| M3 | G3 | `Pin.admits({ req: Any, id: "<n1>-safe" })` is `False`, the plain `n1` is `True` | U6, R-NS5 |
