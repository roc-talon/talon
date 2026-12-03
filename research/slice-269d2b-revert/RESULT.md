# Slice 269d2b mutation check

Scripts: `mutate.sh` (N1 to N14, copy in `.tmp/mut-269d2b`, deleted at the end), `gap.sh` (gap cases, `BAKE=1` bakes them on the unchanged copy). Log: `run1.log`. Capped 16G, 600 s, heavy4 lock. Only L2 cases: `tool/rd38 rd39 ti3 tu1 tr1-rebuild tr2-selected`, `probe/rd40 to rd43 ps14 pc2-range pc3-exclude pc4-range-facts pd1-downloads rc24 rc25` (17 cases). No L0 (no pure function is changed).
Base: 17 passed, 0 failed.

| Mutant | Change | Result |
| --- | --- | --- |
| N1 | `ToolCompilerFlow.download!`: no `registry: First(..)` | killed, `tool/rd38` |
| N2 | `ToolCompilerFlow.asked!`: no `registry` | killed, `tool/rd38` |
| N3 | `ToolUpdateFlow.consent!`: the next id uses `First` (one request each) | SURVIVED. Gap `gap-n3-update-two-yes` |
| N4 | `ToolUpdateFlow.asked!`: the next id uses `First` | SURVIVED. Gap `gap-n4-update-two-ask` |
| N5 | `consent!`: the first id uses `Later` (no list read) | killed, `tool/rd39` |
| N6 | `ProbeSearch.run!`: `fall: True` | killed, `probe/rd41` |
| N7 | `no_flag`: text not mapped (no `TALON_REGISTRY=direct`) | killed, `probe/rd41` |
| N8 | `kept`: `kept: False` (second request in phase 2) | killed, `probe/rd40`, `rd43` |
| N9 | no `Pin.same_line` filter | killed, `probe/rd42` |
| N10 | `Direct` ignores the release line (`list!` not `list_stable!`) | killed, `probe/rc24` |
| N11 | no `Nightlies.not_yanked` | killed, `probe/rd43` |
| N12 | `fetch!`: `list: Direct` (no log check, no kept rows) | killed, `probe/rd40`, `rd43` |
| N13 | `ProbeFlow.ranged!`: `list` not passed | killed, `probe/ps14`, `rd40` to `rd43` |
| N14 | `ranged!`: `config.toml` registry ignored | killed, `probe/ps14`, `rd40`, `rd42`, `rd43` |

Equivalent mutants: none.

## Survivors and gap tests

rd39 runs `tool update foo` and `tool update bar --yes` as two commands, so each has one compiler: the rule R-IX4 (one request for the command, `Later` for the next id) is never seen. Both gap cases are `tool update` (all tools) on the rd39 world: foo needs nightly-2026-10-11, bar needs nightly-2026-10-12. Baked on the unchanged copy and read: exit 0, one `http_get .../v1/toolchains?after=0` (no second request), `gap-n4` has one `ask "Download 2 compilers, ..."`; no `/home/` or `/tmp/` path (`$HOME/.../talon/tmp/` is the tool temp dir), no baked failure.

| Mutant | Gap case | Unchanged | Mutant |
| --- | --- | --- | --- |
| N3 | `gap/cases/tool/gap-n3-update-two-yes` (`--yes`) | pass | fail |
| N4 | `gap/cases/tool/gap-n4-update-two-ask` (answer y) | pass | fail |
