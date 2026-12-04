import Args

## Slice 289 (Design Q676, Q689, Q690): the texts of the bird words. Pure: the commands print them.
##
## | Function | Rule | Text |
## | --- | --- | --- |
## | `menu` | R-CM28, R-SY25 | The text of `tln call` (hand-written, a TW24 proposal) |
## | `themed` | R-SY15, R-SY29 | Does a run print themed lines: a synonym typed, human output, no `--quiet`, no `--dry-run` |
## | `lines` | R-SY29 to R-SY31 | One themed line for each changed entry, each with a line end |
Bird :: [].{

	## R-CM28, R-SY25: the menu of `tln call` and `tln call --help`, with a line end.
	menu : Str
	menu = Str.join_with(
		[
			"So you speak bird. Each word below is a tln command in disguise:",
			"",
			"  tln snatch <name>...      seize packages and carry them home      (install)",
			"  tln molt [<name>...]      shed old versions, grow new ones        (update)",
			"  tln drop <name>...        let go of packages                      (remove)",
			"  tln roost                 look over the whole flock               (list)",
			"  tln hatch [app|package]   break a new project out of its egg      (init)",
			"  tln fly <script>          send a script into the air              (run)",
			"  tln swoop <owner/app>     dive in, run an app once, and away      (x)",
			"  tln land                  bring a release down to the registry    (publish)",
			"  tln twig <word>           tend the tools you gathered             (tool)",
			"",
			"snatch, molt, drop and roost also work after tln twig, tln tool and tln roc;",
			"drop and roost after tln roc channel; roost after tln cache.",
			"Run tln call <word> for the help of one word.",
			"The plain names are in tln --help.",
			"",
		],
		"\n",
	)

	## R-SY15, R-SY29: the run prints themed lines (at exit code 0, which the caller checks): the last command word as typed is a synonym,
	## and the output is human, with no `--quiet` and no `--dry-run`.
	themed : Args -> Bool
	themed = |args| Args.bird_typed(args) and !args.json and !args.quiet and !args.options.any(|(flag, _)| flag == "--dry-run")

	## R-SY29 to R-SY31: the themed lines of a run, one for each changed entry, in order. An empty list prints nothing.
	## `Snatched(name, version)`, `Molted(name, from, to)`, `Dropped(name)`, `Hatched(kind, name)`, `Landed(repo, version)`.
	## An empty version is left out (`snatched <id>` for a compiler).
	lines : List([Snatched(Str, Str), Molted(Str, Str, Str), Dropped(Str), Hatched(Str, Str), Landed(Str, Str)]) -> Str
	lines = |changes| Str.join_with(
		changes.map(
			|change| match change {
				Snatched(name, version) => "${spaced("snatched", [name, version])}\n"
				Molted(name, from, to) => "${spaced("molted", [name, from])} → ${to}\n"
				Dropped(name) => "dropped ${name}\n"
				Hatched(kind, name) => "hatched ${kind} ${name}\n"
				Landed(repo, version) => "${spaced("landed", [repo, version])}\n"
			},
		),
		"",
	)

	## R-SY30 (Design Q690): the last part of a directory path (`/` or `\\` ends a part), the name of a new project for `hatched`.
	dir_name : Str -> Str
	dir_name = |path| {
		parts = path.replace_each("\\", "/").split_on("/").drop_if(|p| p == "")
		parts.last() ?? path
	}
}

# The word and the parts that are not empty, joined by one space.
spaced : Str, List(Str) -> Str
spaced = |word, parts| Str.join_with([word].concat(parts.drop_if(|p| p == "")), " ")
