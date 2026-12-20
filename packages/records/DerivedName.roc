## Slice 314c1 (Design Q724, docs/slices/314c1-registry.md N1): the name of an app whose release file has no prefix (`<hash>.tar.zst`). Pure.
## The registry (c1) and `tln` (c2) use this one module, so the two give the same label for the same repository.
DerivedName :: [].{

	## N1, the rule of `Ident.shown` of `cli/lib/Ident.roc` (slice 279b, Q664, Q279b-1): the trailing characters that are not ASCII letters or digits are cut, then a leading `roc-` is dropped when text is left after it.
	## When the result is empty (`-`, `..`), the text as is. Examples: `engine-` gives `engine`, `roc-x-` gives `x`, `roc-` gives `roc`, `a.b.` gives `a.b`. It does not change the letter case.
	shown : Str -> Str
	shown = |_prefix| crash "todo"

	## N1: the derived file prefix of a repository: first the ASCII letters in lower case, then `shown(<repo>-)`, then `-`. So the letter case of the repository name never changes the result (Q-C2). `repo` is the repository part of `owner/repo`, as GitHub or the URL gives it.
	## `joy` gives `joy-`, `roc-x` gives `x-`, `roc` gives `roc-`, `Joy` gives `joy-`, `Roc-X` gives `x-`, `ROC` gives `roc-`, `My.App` gives `my.app-`, `a.b_` gives `a.b-`. A name with no ASCII letter and no digit (`--`, `._`) is `Err(NoName)`.
	prefix : Str -> Try(Str, [NoName])
	prefix = |_repo| crash "todo"
}
