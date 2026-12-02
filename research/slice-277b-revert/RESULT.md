# Slice 277b mutation check

Scripts: `mutate.sh` (logs: `base.log`, `run1.log` M1 to M5, `run2.log` M6 to M10, `run3.log` M11; M7 and M8 were run again after a fix of the mutant). Mutants are made in a copy (`.tmp/mut-277b`, deleted by a trap). The shared `cli/` and `tests/` were not written. Each roc run: 16G cap, no swap, 600 s, first free heavy slot. No cap was hit. ROC and ROC_WORKER as in the brief.
Base (unchanged copy): L0 `tests/unit/l0-12.roc` (SafeRocTest, 17 expects, includes the ConfigToml and ClosureRequest expects) passes. L2 of sf11 to sf15, sf18, roc/sf16, roc/sf19 and the groups `roc/` and `proxy/`: 70 passed. L3 `compilers/sf17-safe-setting` was not run: no mutant survived L0 and L2 except the equivalent M11.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `SafeRoc.roc` `switch`: config over env | killed by L0 (1 expect fails) |
| M2 | `SafeRoc.roc` `map`: rank 2 (`ROC_TOOLCHAIN`) is mapped too | killed by L0 (2 expects fail) |
| M3 | `SafeRoc.roc` `default_to_set`: gives the installed twin id, not the plain id | killed by L0 (1 expect). Note: no code in `cli/lib` calls `default_to_set`; only L0 guards it. The real default comes from `RocInstall.install!` (M10) |
| M4 | `SafeRoc.roc` `update_pick`: no row with a twin gives the plain newest, not `NoTwin` | killed by L0 (1 expect) |
| M5 | `ConfigToml.roc`: issue of a wrong `safe-roc` type dropped (no exit 19) | killed by L0 (1 expect) |
| M6 | `ClosureRequest.roc`: plain window before the twin window | killed by L0 (1 expect) |
| M7 | `Proxy.roc` `choose!`: the first select is not mapped (the map before the PATH check is lost) | killed by L2 sf12, sf13, sf14, sf18 (L0 passes) |
| M8 | `Proxy.roc` `install_missing!`: a refused mapped twin has the text of `Proxy.missing` | killed by L2 sf13 (L0 passes) |
| M9 | `RocInstall.roc` `named_offer!`: a 404 of the twin tag is `NoMatch`, not `no_twin` | killed by L2 sf12 (L0 passes) |
| M10 | `Proxy.roc` `offered_install!`: install for a run has `for_run: False` (a twin install sets no default) | killed by L2 sf13, sf14, sf18 (L0 passes) |
| M11 | `Proxy.roc` `choose!`: the second select (PATH file, rank 7) is not mapped | SURVIVED L0 and L2 (`roc/`, `proxy/` too). EQUIVALENT: `go!` maps the chosen selection again (`mapped!(fx, safe, installed, plain)`), and the map of a twin is the twin. The rank 7 twin run is still covered by sf15 run 2 |

Result: 11 mutants (10 asked plus M11). Killed 10 (M1 to M6 by L0; M7 to M10 by L2 only). Survived 1: M11, equivalent. No gap test is needed (`gap/` is empty and not created).
Not mutated: `env_of` values (killed in the 277a style by the first expect of SafeRocTest, not tried), `map` local-build note, `RocInstall` `Direct` tag request, `update_flow!` plain id in default-roc, `ConfigToml` key list, `SafeRoc.missing` text.
Remark: M7 shows `choose!` and `go!` both map. If the second map in `choose!` (M11) is meant to stay, a comment that it is a second line of defence would help; if not, it is dead code.
