import lib.Args

import "../../DESIGN-CLI.md" as spec : Str
import "../../cli/lib/Args.roc" as args_src : Str

FlagtableTest :: [].{}

# Slice 285 (Design Q677, errata N1 to N4 of .tmp/reports/cli-naming-audit.md): the flag table R-FL12 of DESIGN-CLI.md and the flags that
# `Args.allowed` accepts must be the same set of (flag, command) pairs, so the spec and the code cannot drift apart again.
# The spec side is read from the text of DESIGN-CLI.md at compile time (`import "..." as`). The code side is `Args.allowed` and, for the list of
# flags, the arms of `allows` in cli/lib/Args.roc (read as text, so a new flag in the code is found without a change here).
#
# Red now only because of the spec: the rows --reason, --undo, --to, --ignore, --tag-prefix and --copy are missing in R-FL12, and the rows of
# --allow-downloads (`roc use`), --probe-downloads (`publish`) are short. It turns green when TalonRegistry adds them. No code change.
#
# Out of scope (not in the table R-FL12): the global flags (R-FL1 to R-FL6, `--file`), the resolve flags (R-FL8 to R-FL11, R-FL7), and
# `--dry-run` on the resolving commands (R-FL7, R-FL8: the R-FL12 row names only its own meaning).

## The commands that resolve (R-FL7).
resolving : List(Str)
resolving = ["install", "remove", "update", "upgrade", "verify"]

## The flags of other tables: global (R-FL1 to R-FL6) and resolve (R-FL8 to R-FL11).
other_tables : List(Str)
other_tables = ["--json", "--yes", "--offline", "--quiet", "--registry", "--file", "--frozen", "--no-probe", "--no-check", "--snapshot", "--strategy", "--slots"]

## Every command key in the long form (R-CM19): the top-level words of `Args` and the sub words of the groups.
all_commands : List(Str)
all_commands = {
	top = ["init", "install", "remove", "update", "upgrade", "outdated", "why", "probe", "list", "patch", "verify", "path", "run", "x", "publish", "audit", "roc", "tool", "cache", "setup", "yank", "move", "share"]
	subs = ["roc", "tool", "cache", "share"].join_map(|g| Args.subs(g).map(|s| "${g} ${s}"))
	top.concat(subs)
}

## A word of a command in the long form (R-CM19).
long_word : Str -> Str
long_word = |w| match w {
	"rm" => "remove"
	"ls" => "list"
	"i" | "add" => "install"
	"up" => "update"
	other => other
}

## The text of the lines of the table R-FL12: the data rows, from the line `R-FL12:` to the first line that is not a row.
table_rows : List(Str)
table_rows = {
	lines = spec.split_on("\n")
	after = match lines.find_first_index(|l| l.starts_with("R-FL12:")) {
		Ok(i) => lines.drop_first(i + 1)
		Err(_) => []
	}
	rows = after.drop_if(|l| l == "").take_first(40)
	body = match rows.find_first_index(|l| !l.starts_with("|")) {
		Ok(n) => rows.take_first(n)
		Err(_) => rows
	}
	body.keep_if(|l| l.starts_with("| `"))
}

## The backticked parts of a cell, in order.
ticks : Str -> List(Str)
ticks = |cell| {
	parts = cell.split_on("`")
	parts.drop_first(1).chunks_of(2).keep_oks(|c| c.first())
}

## The (flag, command) pairs of the rows of R-FL12, as `(flag, command)`.
spec_pairs : List((Str, Str))
spec_pairs = table_rows.join_map(
	|row| {
		cells = row.replace_each("\\|", "/").split_on(" | ")
		flag_cell = cells.first() ?? ""
		cmd_cell = cells.get(1) ?? ""
		flags = ticks(flag_cell).map(|t| t.split_on(" ").first() ?? "").keep_if(|t| t.starts_with("-"))
		cmds = ticks(cmd_cell).join_map(
			|seg| {
				words = seg.split_on(" ").map(|w| w.split_on("@").first() ?? w)
				stop = words.find_first_index(|w| w.starts_with("-")) ?? words.len()
				head = words.take_first(stop).drop_if(|w| w == "talon")
				if (head.is_empty()) [] else [Str.join_with(head.map(long_word), " ")]
			},
		)
		flags.join_map(|f| cmds.map(|c| (f, c)))
	},
)

## The flags in the arms of `allows` in cli/lib/Args.roc.
code_flags : List(Str)
code_flags = {
	lines = args_src.split_on("\n")
	after = match lines.find_first_index(|l| l.starts_with("allows = |cmd, flag|")) {
		Ok(i) => lines.drop_first(i)
		Err(_) => []
	}
	arms = after.keep_if(|l| l.trim_start().starts_with("\"-") and l.contains("=>"))
	arms.join_map(
		|l| {
			left = (l.split_on("=>").first() ?? "").trim()
			left.split_on(" | ").map(|w| w.replace_each("\"", "").trim())
		},
	)
}

## The pairs that the code accepts for the flags of the table R-FL12 (not the flags of other tables), minus `--dry-run` on the resolving commands (R-FL7, R-FL8).
code_pairs : List((Str, Str))
code_pairs = code_flags.keep_if(|f| !other_tables.contains(f)).join_map(
	|f| all_commands.keep_if(|c| Args.allowed(c, f) and !(f == "--dry-run" and resolving.contains(c))).map(|c| (f, c)),
)

show : (Str, Str) -> Str
show = |(f, c)| "${f} on `${c}`"

# R-FL12: the reader finds the table (a guard: an empty parse would make the 2 checks below pass for nothing).
expect {
	flags = spec_pairs.map(|(f, _)| f)
	got = (spec_pairs.len() > 40, flags.contains("--as"), flags.contains("--tool"), flags.contains("--roc"), flags.contains("-i"), spec_pairs.contains(("--force", "roc link")), spec_pairs.contains(("--remove-tools", "tool remove")))
	dbg got
	got == (Bool.True, Bool.True, Bool.True, Bool.True, Bool.True, Bool.True, Bool.True)
}

# R-FL12: each (flag, command) pair of the table is accepted by the code. A pair in the table that the code refuses is a bug of the code or of the table.
expect {
	missing_in_code = spec_pairs.keep_if(|(f, c)| !Args.allowed(c, f)).map(show)
	dbg missing_in_code
	missing_in_code == []
}

# R-FL12: each (flag, command) pair that the code accepts is in the table (the table says what is allowed: "A flag on a command that this table does not name for it stops with exit code 2").
# The list of the flags is read from `allows`. Today it finds: `--copy`, `--reason`, `--undo`, `--to`, `--ignore`, `--tag-prefix` (no row), `roc use` for `--allow-downloads`, `publish` for `--probe-downloads`.
expect {
	missing_in_spec = code_pairs.keep_if(|p| !spec_pairs.contains(p)).map(show)
	dbg missing_in_spec
	missing_in_spec == []
}
