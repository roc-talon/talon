# Slice 281a mutation check (test agent)

Script: `mutate.sh` (log `run.log`). Mutants are made in a copy (`.tmp/mut-281a`, rsync without .tmp, .git, node_modules, .work, cloudflare-workers, research, conformance, .claude, docs; deleted by a trap). The shared `cli/` and `tests/` were not written. Each roc run: 16G cap, no swap, 600 s, heavy lock. No cap was hit.
Order: the L0 modules that cover the mutant (a mini driver), then, if they pass, the 4 L2 cases `tests/commands/run.sh q662`. Base: L0 (10 modules) pass, L2 4 passed. The L0 set was checked for "0 compiler errors" and no "Compilation failed", so a kill is a failed expect, not a compile error (M9 was first a scope error in my mutant, fixed).

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Ident.of_url`: version without the pre-release | killed by L0 (8 expects) |
| M2 | `Ident.of_url`: pre-release stays in the group form | killed by L0 (7) |
| M3 | `suffix_kind`: `-rc1+b` is a pre-release (no `+` test) | killed by L0 (4) |
| M4 | `suffix_kind`: no semver check after `-` (`-01`, `-` pre-release) | killed by L0 (4) |
| M5 | `Index.order`: 2 pre-releases tie (no `-beta.2` < `-beta.10`) | killed by IndexTest (1 expect); PickTest and L2 do not see it |
| M6 | `Ranges.admits`: the empty list admits a pre-release again | killed by L0 (4) |
| M7 | `Index.new_entry`: form of the newest candidate, no admission | killed by IndexTest (1); AddTest, PickTest and L2 do not see it |
| M8 | `ClosureIndex.candidates`: a Refused row is a candidate | killed by ClosureindexTest (1) |
| M9 | `Publish.asset`: the Refused arm never fires (no exit 2) | killed by PublishTest (1) |
| M10 | `FullName.closure_item`: no selector keeps a pre-release row | SURVIVED (FullnameTest, ClosureTest, 4 L2). Gap test below |
| M11 | `PickIndex.want_slots`: `new_entry` range `=9.9.9` in place of `w.range` | SURVIVED L0 and the 4 q662 L2 cases; killed only by the older L2 case `resolve/rs-install-add-key` (`update add` trees: 122 passed, 1 failed). Not a 281a test |
| M12 | `PickIndex` header path: `new_entry` range `=9.9.9` in place of `f.range` | killed by L2 (25 cases incl. `add/q662-add-skips-rc`); PickTest and AddTest pass |

Result: 12 mutants (M5 and M7 also run per module), 10 killed by L0 or L2, M10 survived, M11 survived the slice tests. L3 and the full suite were not run.

## Gap test for M10 (L0, `tests/unit/FullnameTest.roc`, after the 206f block, uses `two_groups` and `item`)

Why it survives: no `closure_item` test has a pre-release row. The 281a tests in ClosureTest and FullnameTest do not reach the `_ =>` arm with a pre-release newest row.
Checked (`gap.sh`): unchanged copy "All (37) tests passed"; M10 "36 passed, 1 failed". File: `gap-M10.roc.txt`.

```roc
expect {
	only_rc = two_groups
		.replace_each("\"version\":\"2.0.0\"", "\"version\":\"2.0.0-rc1\"")
		.replace_each("\"withdrawn\":\"prereleased\"", "\"withdrawn\":null")
		.replace_each("\"version\":\"2.1.0\"", "\"version\":\"2.1.0-rc2\"")
	item(only_rc, "", "") == Ok({ group: "github.com/acme/k/releases/download/{v}/", series: Err(None), range: Err(None) })
}
```

## M11: no 281a test for `PickIndex.want_slots` (cli/lib/PickIndex.roc:140)

The line passes `range: w.range` to `Index.new_entry`. The 4 q662 L2 cases and PickTest do not check it. A gap needs an L2 case (update with a want whose range admits only an older final while a newer rc exists in another URL form). It is not an L0 test: `want_slots` needs the `Fx`. Proposal for the human: add the case to the q662 L2 set, or accept `rs-install-add-key` as the cover.
