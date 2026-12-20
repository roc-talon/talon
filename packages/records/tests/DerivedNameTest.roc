import records.DerivedName

DerivedNameTest :: [].{}

# W0 tests of slice 314c1 (docs/slices/314c1-registry.md, Design Q724, rule N1): the name of an app whose release file has no prefix.
# Red now: both functions are `crash "todo"`.

# N1, the rule of `Ident.shown` (slice 279b, Q664, Q279b-1): the end is cut, then `roc-` is dropped when text is left. The letter case stays. A text with no letter and no digit stays as it is.
expect {
	["engine-", "roc-blueprint-core-", "a.b.", "roc-x-", "roc-", "joy", "Joy-", "a.b_-", "-", "..", "roc--"].map(DerivedName.shown)
		== ["engine", "blueprint-core", "a.b", "x", "roc", "joy", "Joy", "a.b", "-", "..", "roc"]
}

# N1: the table of the design, and a name with digits only.
expect {
	["joy", "roc-x", "roc", "Joy", "My.App", "a.b_", "roc-blueprint", "7", "x-1"].map(DerivedName.prefix)
		== [Ok("joy-"), Ok("x-"), Ok("roc-"), Ok("joy-"), Ok("my.app-"), Ok("a.b-"), Ok("blueprint-"), Ok("7-"), Ok("x-1-")]
}

# N1 (Q-C2): lower case first, then the shown name. The letter case of the repository never changes the result, also when `roc-` has upper-case letters.
expect {
	["Roc-X", "ROC-X", "rOc-x", "Roc", "ROC", "Roc-", "Roc-Roc-X"].map(DerivedName.prefix)
		== [Ok("x-"), Ok("x-"), Ok("x-"), Ok("roc-"), Ok("roc-"), Ok("roc-"), Ok("roc-x-")]
}

# N1: the cut is at the end only. Signs at the start stay, and a name that only has `roc` inside is not changed.
expect ["_joy", ".github", "my-roc-x", "rocx"].map(DerivedName.prefix) == [Ok("_joy-"), Ok(".github-"), Ok("my-roc-x-"), Ok("rocx-")]

# N1: no ASCII letter and no digit: no derived name, so no derived label.
expect ["--", "._", "-", "."].map(DerivedName.prefix) == [Err(NoName), Err(NoName), Err(NoName), Err(NoName)]
