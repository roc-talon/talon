## Slice 314c1 (Design Q724, docs/slices/314c1-registry.md N1): the name of an app whose release file has no prefix (`<hash>.tar.zst`). Pure.
## The registry (c1) and `tln` (c2) use this one module, so the two give the same label for the same repository.
DerivedName :: [].{

	## N1, the rule of `Ident.shown` of `cli/lib/Ident.roc` (slice 279b, Q664, Q279b-1): the trailing characters that are not ASCII letters or digits are cut, then a leading `roc-` is dropped when text is left after it.
	## When the result is empty (`-`, `..`), the text as is. Examples: `engine-` gives `engine`, `roc-x-` gives `x`, `roc-` gives `roc`, `a.b.` gives `a.b`. It does not change the letter case.
	shown : Str -> Str
	shown = |file_prefix| {
		bytes = file_prefix.to_utf8()
		var $end = bytes.len()
		while $end > 0 and !is_alnum(bytes.get($end - 1) ?? 0) {
			$end = $end - 1
		}
		cut = Str.from_utf8_lossy(bytes.take_first($end)).drop_prefix("roc-")
		if (cut.is_empty()) file_prefix else cut
	}

	## N1: the derived file prefix of a repository: first the ASCII letters in lower case, then `shown(<repo>-)`, then `-`. So the letter case of the repository name never changes the result (Q-C2). `repo` is the repository part of `owner/repo`, as GitHub or the URL gives it.
	## `joy` gives `joy-`, `roc-x` gives `x-`, `roc` gives `roc-`, `Joy` gives `joy-`, `Roc-X` gives `x-`, `ROC` gives `roc-`, `My.App` gives `my.app-`, `a.b_` gives `a.b-`. A name with no ASCII letter and no digit (`--`, `._`) is `Err(NoName)`.
	prefix : Str -> Try(Str, [NoName])
	prefix = |repo| if (repo.to_utf8().any(is_alnum)) Ok("${shown("${repo.with_ascii_lowercased()}-")}-") else Err(NoName)

	is_alnum : U8 -> Bool
	is_alnum = |b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9')
}
