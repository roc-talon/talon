# Slice 269a mutation check (test agent)

Script: `mutate.sh`. The mutants are made in a copy of the tree (`.tmp/mut-269a`, rsync without .tmp, .git, node_modules, .work, cloudflare-workers, research, conformance, .claude, docs; deleted by a trap). The shared checkout (`cli/`, `tests/`) was not written. Each roc run: 16G cap, no swap, 600 s, heavy lock. No cap was hit. Log: `run.log`.
Order for a mutant: the L0 modules that cover it (mini driver), then, only if they pass, the L2 `rl` cases (one build). Not run: L3 `compilers/rl8-pin-forms` (needs the tln build), the full suite.

Base: L0 (PinTest, CompilerTest, ManageTest, MatrixTest, EpochsTest, NightliesTest, LockedTest, PublishTest) pass. L2 `/rl`: 6 passed, 0 failed.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `PinOrder.order_of`: the fallthrough (2 lines, a prerelease) is `Before`, not `Apart` | killed: PinTest, CompilerTest, MatrixTest (3 expects) |
| M2 | `over_limit`: patch `>= 2^25` becomes `> 2^25` | killed: PinTest, CompilerTest |
| M3 | `over_limit`: major `> 4095` becomes `>= 4095` | killed: PinTest or CompilerTest (1 expect) |
| M4 | `PinOrder.is_release` accepts a build part (`0.1.0+x`) | SURVIVED (L0 and L2 `/rl`) |
| M5 | `Pin.newest`: the held line is second, not first | killed: CompilerTest, ManageTest |
| M6 | `Manage.next_default`: `held` is `Err(None)` | killed: ManageTest |
| M7 | `Matrix.covers`: an id with no order (`Apart`) to an end is covered | killed: MatrixTest (4 expects) |
| M8 | `Matrix.times_of`: `published_at` 0 is a time | killed: MatrixTest |
| M9 | `Epochs.infer`: a source may be of another line | killed: EpochsTest |
| M10 | `prefix_of`: no `.` boundary for a short version | killed: NightliesTest |
| M11 | `prefix_of`: a full version can be a prefix | killed: NightliesTest |
| M12 | `read_asset`: a `-safe` asset is taken | killed: NightliesTest |
| M13 | `Base.load!`: a bad pin stops every kind of load (`if kind == Read` becomes `if Bool.True`) | SURVIVED (L0 LockedTest, L2 `/rl`: 6 passed) |
| M14 | `Publish.facts`: no official nightly filter (all unit facts count and go) | killed: PublishTest |

Result: 14 mutants, 12 killed, 2 survived (M4, M13). Each survivor has a gap test below. Both were checked: green on the unchanged code, red on the mutant.

## Gap test for M4 (L0, add to `tests/unit/PinTest.roc`)

Why it survives: `PinOrder.line` tests `is_stable` first, and `is_stable` refuses a build part. So `0.1.0+x` is `Other` in `order_of`, `at_least` and `Pin.newest` whatever `is_release` says. Only `Pin.selectable` (used as a filter in `Manage.next_default` and `Compiler.newest_installed`) and `PinOrder.sort_order` (a nightly against `is_release`) read `is_release` of the text directly, and no test names `0.1.0+x` there.
Checked: unchanged code 16 of 16 pass; M4 2 of 16 fail (both new expects).

```roc
# Slice 269a (gap of mutant M4, Q648 B2b, Q650 D3): `Pin.selectable` never takes a build part. `0.1.0+x` is no release, so it is not selectable; `0.1.0` is.
# `sort_order` of a nightly and `0.1.0+x` is `Same` (no line: no date order), as for any id of no line.
expect {
	rows = [
		("0.1.0", Bool.True),
		("0.1.0+x", Bool.False),
		("0.1.0-rc1+x", Bool.False),
		("0.1.0-rc1", Bool.False),
		(n1, Bool.True),
	]
	rows.all(|(id, want)| Pin.selectable(id) == want)
}

expect {
	dated = [{ id: "0.1.0+x", published_at: 1_760_000_000 }, { id: n1, published_at: 1_760_000_000 }]
	Pin.sort_order({ a: n1, b: "0.1.0+x", times: dated }) == Same and Pin.sort_order({ a: "0.1.0+x", b: n1, times: dated }) == Same
}
```

## Gap test for M13 (L2, new case `roc/rl9-given-bad-pin`)

Why it survives: `rl2` and `rl3` run the proxy (`Read`) only. Nothing checks that the other loads (`Given`: `Base.selected!`; `Patches`) keep "no pin" for a bad header pin (`Base.locked_of` caller, `cli/lib/Base.roc:273`).
Case dir: `research/slice-269a-revert/gap-cases/roc/rl9-given-bad-pin/` (a copy of `roc/us3-step`; the pin in `given/project/main.roc` is `0.1.0_RC1`; `fx/commands` is `roc install @-1`). Expected: exit 0, stdout `nightly-2026-10-13-91fa0c2 is already installed` and `... is now the default compiler` (the base of the step is the default, the bad pin is ignored), `tree.diff` writes `default-roc`. Baked with the unchanged code, no `/home/` path in it (checked). On M13 the case fails (exit 19 instead of 0). To use it: copy the dir to `tests/commands/cases/roc/rl9-given-bad-pin/` and run `tests/commands/run.sh rl9`.
No `Patches` row: the `Patches` load needs a `talon.toml` with a `[patch]` table, and a case for it was not built (open).
