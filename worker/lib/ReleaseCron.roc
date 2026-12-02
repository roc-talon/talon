## Slice 271: the pure part of the listing cron (docs/slices/271-release-cron.md). The cron lists the compilers of `roc-lang/nightlies` and of
## `roc-lang/roc` by itself (Design Q651 (H)), each line behind its own switch (slice 267 section 7). Each name and value here is a proposal (Q271-1 to Q271-4).
import records.Id

ReleaseCron :: [].{

	## R-PU35 (Q271-3 (a)): the cron of the listing, every 5 min at minute 1.
	cron : Str
	cron = "1-59/5 * * * *"

	## The two lines that the cron lists: `Nightlies` (R-IK9 codes 0 and 2) from `roc-lang/nightlies`, `Releases` (codes 1 and 3) from `roc-lang/roc`.
	Line : [Nightlies, Releases]

	## One release of a GitHub release list, as the cron reads it.
	Listed : { tag : Str, draft : Bool, prerelease : Bool }

	## A switch setting (proposal Q271-1): on only for the exact text `on`. A missing setting is off.
	switch_on : Try(Str, [NotFound]) -> Bool
	switch_on = |value| value == Ok("on")

	## The one list read of a line in a run (proposal Q271-3).
	list_url : ReleaseCron.Line -> Str
	list_url = |line| "https://api.github.com/repos/${repo(line)}/releases?per_page=30"

	## The GitHub repository of a line (Q647).
	repo : ReleaseCron.Line -> Str
	repo = |line| match line {
		Nightlies => "roc-lang/nightlies"
		Releases => "roc-lang/roc"
	}

	## The R-IK9 codes of a line: 0 and 2 for nightlies, 1 for releases (a release twin, code 3, is not listed: Q268-2 (a)).
	of_line : ReleaseCron.Line, I64 -> Bool
	of_line = |line, id| {
		code = Id.line(id)
		match line {
			Nightlies => code == 0 or code == 2
			Releases => code == 1
		}
	}

	## The tags of a list page that the cron tries to list (proposal Q271-3): a tag with a compiler id (R-IK9) of the line, not a draft, not a prerelease,
	## oldest first (the reverse of the GitHub order, newest first), so that the log order follows the time.
	due_tags : ReleaseCron.Line, List(ReleaseCron.Listed) -> List(Str)
	due_tags = |line, listed| {
		due = listed.keep_if(
			|l| match Id.compiler_id(l.tag) {
				Ok(id) => of_line(line, id) and !l.draft and !l.prerelease
				Err(_) => Bool.False
			},
		)
		due.rev().map(|l| l.tag)
	}
}
