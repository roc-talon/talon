# Slice 279a mutation check (test agent)

Script: `mutate.sh`. The mutants are made in a copy of the tree (`.tmp/mut-279a`, rsync without .tmp, .git, node_modules, .work, cloudflare-workers, research, conformance, .claude, docs; deleted by a trap and at the end). The shared checkout (`cli/`, `tests/`) was not written. Each roc run: 16G cap, no swap, 600 s, heavy lock. No cap was hit. Log: `run.log`.
Order for a mutant: the L0 modules that cover it (mini driver), then the staged L0-A2 (`research/slice-279a/IdentHashText.roc.txt`, appended to a copy of `IdentTest` as `IdentStagedTest`), then the L2 cases `probe/sm9-hash-text` and `index/ht1-zero-byte-asset`. Not run: L3, the full suite, the D1 drivers `l0-4` and `l0-8` (single modules were run).
Not mutated: the roc-base58 pin (`cli/lib/main.roc:276`). Back to 0.1.0 has no `decode_hash`, so the build fails (a compile error, not a test result).

Base: L0 (IdentTest IndexTest FetchTest PublishTest ClosureTest InitTest ProbesmokeTest ToolsplanTest ToolbinTest) pass; staged L0-A2 passes; L2 2 passed, 0 failed.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Ident.hash_text`: floor `< 32` becomes `<= 32` (32 characters are Short) | killed by L0 (IdentTest, FetchTest, IndexTest, PublishTest, ClosureTest set) |
| M2 | `hash_text`: no floor (`< 0`), so the length is not checked before the decode | killed by L0 (same set) |
| M3 | `Padded`: leading zero bytes not stripped (`all`) | killed by L0 (1 expect) |
| M4 | `Padded(text)`: the input text, not the roc text | killed by L0 (2 expects) |
| M5 | `of_url` does not call `hash_text` | killed by L0 (3 expects) |
| M6 | `Index.is_package_name`: only `NotHash` is refused (padded and short stems accepted) | killed by L0 (2 expects) |
| M7 | `Init.platform_header!`: the old text P3 in place of P1 | SURVIVED (L0, staged, L2). Dead branch, see below |
| M8 | `ToolsToml.read_fields`: the old text in place of P1 | SURVIVED (L0, staged, L2). Gap test below |
| M9 | `ProbeSmoke.read`: P3 in place of P1 | killed by L2 `probe/sm9-hash-text` (1 failed) |

Result: 9 mutants, 7 killed, 2 survived (M7, M8). M8 has a gap test (green on the unchanged copy, red on M8). M7 is a branch that no input reaches.
Note: M1 to M6 were killed by the checked-in L0 set, so the staged L0-A2 was not needed for them. I did not split which module killed each.

## Gap test for M8 (L0, new file or add to `tests/unit/ToolsplanTest.roc`)

Why it survives: no test of `[tools]` gives a padded hash. Row 7 of the "form that is not valid" expect in `ToolsplanTest.roc` uses `https://example.com/x.tar.zst` (no hash at all), so only the old text is read.
Checked: unchanged copy 1 of 1 passes; M8 1 of 1 fails.

```roc
# Slice 279a (gap of mutant M8, R-ID5, Q658, TW24 P1): a `[tools]` url with a padded hash (a leading `1` that roc does not write) is exit 19 with the text P1 after `tools.<key>.url: `.
# A short hash (31 characters) keeps the old text.
expect {
	sat = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"
	at = |hash| "https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/${hash}.tar.zst"
	entry = |url| "[tools]\nfoo = { ref = \"acme/foo\", url = \"${url}\" }\n"
	tail = "\nA newer tln may know this value. Update tln: tln tool update talon"
	padded = at("1${sat}")
	short = at("2222222222222222222222222222222")
	read_tools(entry(padded), Standalone) == Err("19 talon.toml:2: tools.foo.url: ${padded}: the hash 1${sat} has leading 1 characters that roc does not write; the text of this hash is ${sat}${tail}")
	and read_tools(entry(short), Standalone) == Err("19 talon.toml:2: tools.foo.url: '${short}' is not a release URL with a version and a hash${tail}")
}
```

It uses `read_tools` of `ToolsplanTest.roc:38`. Run as a module of its own (`GapM8Test` with that helper copied) in the copy.

## M7: dead branch (a finding, no test)

`Init.platform_header!` (`cli/lib/Init.roc:251`) gets its URL from `start_url!` (line 161, a candidate of the index, already filtered by `Ident.of_url`) or from the `pf` row after a resolve (line 335, a URL that the resolve chose). Both are `Ident.of_url` Ok, so the `Foreign` arm, and its P1, cannot be reached with a padded URL. Options for the human: keep it as a guard with no test, or drop the `padded_message` call there (the old text stays).

## Same class as M7 and M8, not mutated (the budget of 9)

`ToolsStep.locked!` (`cli/lib/ToolsStep.roc:557`), `RunTools` (`cli/lib/RunTools.roc:92`) and `ProbeSmokeFlow.ready!` (`cli/lib/ProbeSmokeFlow.roc:76`) also call `Ident.padded_message`. No L0 or L2 test gives them a padded URL, so each very likely survives a revert to the old text. `ToolsStep` and `RunTools` read the url that `ToolsToml.read_fields` already checked (M8), so they are probably as unreachable as M7. `ProbeSmokeFlow` follows `ProbeSmoke.read` (M9), which refuses first.
