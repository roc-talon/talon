import lib.Setup

SetupHintTest :: [].{}

# Slice 291 (docs/first-run-plan.md W1, Design Q692 D9, CLI R-ST20): the end hint of `tln setup`, the pure part. `Setup.end_hint` is the proposed name and signature (the test agent has no stub: the code agent adds it to `Setup`, which has `Os` and `Shell`):
#
#   end_hint : { os : Setup.Os, shell : Try(Setup.Shell, [Unknown]), on_path : Bool, bin : Str } -> Str
#
# The result is the whole block for stderr, each line with a line end. `on_path` is the answer of `Setup.on_path` (the caller decides it from `PATH`). `shell` is `Setup.shell_of` of `SHELL`. The shell does not matter on Windows (PowerShell).
# The texts are the proposals of the slice file (R-OUT2, TW24): they follow the text of docs/first-run-plan.md W1. The questions (TW17) are in the slice file: what an unknown shell gets (the sh form here), and what Windows and `GITHUB_PATH` give for `on_path`.

bin = "/home/u/.local/bin"

win_bin = "C:\\Users\\u\\.local\\bin"

first = "  tln init my-app\n"

on_path_text = "\nTo start a project, run:\n${first}"

sh_off = "\nTo use tln in this terminal, run:\n  export PATH=\"${bin}:\$PATH\"\nor open a new terminal. Then:\n${first}"

fish_off = "\nTo use tln in this terminal, run:\n  fish_add_path \"${bin}\"\nor open a new terminal. Then:\n${first}"

ps_off = "\nTo use tln in this terminal, run:\n  \$env:Path = \"${win_bin};\$env:Path\"\nor open a new terminal. Then:\n${first}"

# R-ST20: the bin dir is not on `PATH`: the line for the shell, "open a new terminal", then the first command. sh, bash and zsh: `export PATH=...`. fish: `fish_add_path`. PowerShell (Windows): `$env:Path = ...`.
expect {
	hint = |os, shell, on_path, dir| Setup.end_hint({ os, shell, on_path, bin: dir })
	rows = [
		("R-ST20: bash, Linux", Linux, Ok(Bash), bin, sh_off),
		("R-ST20: zsh, Macos", Macos, Ok(Zsh), bin, sh_off),
		("R-ST20: sh family (Posix)", Linux, Ok(Posix), bin, sh_off),
		("R-ST20: fish", Linux, Ok(Fish), bin, fish_off),
		("R-ST20: fish, Macos", Macos, Ok(Fish), bin, fish_off),
		("R-ST20: Windows, no shell value", Windows, Err(Unknown), win_bin, ps_off),
		("R-ST20: Windows, a bash value (Git Bash) still gives the PowerShell form", Windows, Ok(Bash), win_bin, ps_off),
		("R-ST20: a dir with a space is quoted", Linux, Ok(Bash), "/home/a b/.local/bin", "\nTo use tln in this terminal, run:\n  export PATH=\"/home/a b/.local/bin:\$PATH\"\nor open a new terminal. Then:\n${first}"),
		# Proposal (question in the slice file): an unknown shell and `SHELL` not set get the sh form, as the note of Q655-h does.
		("R-ST20: unknown shell: the sh form (proposal)", Linux, Err(Unknown), bin, sh_off),
	]
	bad = rows.keep_if(|(_, os, shell, dir, want)| hint(os, shell, Bool.False, dir) != want).map(|(label, os, shell, dir, want)| (label, want, hint(os, shell, Bool.False, dir)))
	dbg bad
	bad == []
}

# R-ST20: the bin dir is on `PATH`: only the first command, for each shell and system. Nothing about `PATH` or a new terminal.
expect {
	hint = |os, shell, dir| Setup.end_hint({ os, shell, on_path: Bool.True, bin: dir })
	rows = [
		("bash", Linux, Ok(Bash), bin),
		("zsh", Macos, Ok(Zsh), bin),
		("fish", Linux, Ok(Fish), bin),
		("sh family", Linux, Ok(Posix), bin),
		("unknown shell", Linux, Err(Unknown), bin),
		("Windows", Windows, Err(Unknown), win_bin),
	]
	bad = rows.keep_if(|(_, os, shell, dir)| hint(os, shell, dir) != on_path_text).map(|(label, os, shell, dir)| (label, on_path_text, hint(os, shell, dir)))
	dbg bad
	bad == []
}

# R-ST20: "User output names no section of the design files." No text of the hint has `DESIGN`, a section number or a rule id. The block is plain text: each line ends with a line end, and the last line is the first command.
expect {
	cases = [
		Setup.end_hint({ os: Linux, shell: Ok(Bash), on_path: Bool.False, bin }),
		Setup.end_hint({ os: Linux, shell: Ok(Fish), on_path: Bool.False, bin }),
		Setup.end_hint({ os: Windows, shell: Err(Unknown), on_path: Bool.False, bin: win_bin }),
		Setup.end_hint({ os: Linux, shell: Ok(Bash), on_path: Bool.True, bin }),
	]
	bad = cases.keep_if(|text| text.contains("DESIGN") or text.contains("R-ST") or !text.ends_with("tln init my-app\n"))
	dbg bad
	bad == []
}

# R-ST20, Design Q693: the on-`PATH` check works on Windows. `Setup.on_path_in` (proposed name and signature; the old `Setup.on_path` stays as it is for the other callers) reads the variable of `env` and splits it with the separator of the system:
#
#   on_path_in : { os : Setup.Os, env : List((Str, Str)), dir : Str } -> Bool
#
# Linux and Macos: the variable `PATH` (the name is exact), the separator `:`, an empty part and a `/` at the end do not matter (as `Setup.on_path`), the compare of the dirs is exact.
# Windows: the variable name is compared with no case (`Path`, `PATH`), the separator is `;` (a `:` of `C:\` is no separator), the compare of the dirs ignores case, an empty part does not matter.
expect {
	win = "C:\\Users\\u\\.local\\bin"
	lin = "/home/u/.local/bin"
	check = |os, env, dir| Setup.on_path_in({ os, env, dir })
	rows = [
		("Windows: Path, the dir in the middle", Windows, [("Path", "C:\\Windows;${win};C:\\Tools")], win, Bool.True),
		("Windows: the name PATH", Windows, [("PATH", "${win};C:\\Windows")], win, Bool.True),
		("Windows: the name path", Windows, [("path", "C:\\Windows;${win}")], win, Bool.True),
		("Windows: the case of the dir does not matter", Windows, [("Path", "c:\\users\\U\\.LOCAL\\Bin")], win, Bool.True),
		("Windows: an empty part", Windows, [("Path", ";;C:\\Windows;;${win};")], win, Bool.True),
		("Windows: not on Path", Windows, [("Path", "C:\\Windows;C:\\Tools")], win, Bool.False),
		("Windows: a longer dir is not the dir", Windows, [("Path", "${win}\\x;C:\\Windows")], win, Bool.False),
		("Windows: a `:` is no separator", Windows, [("Path", "C:${win}")], win, Bool.False),
		("Windows: no Path variable", Windows, [("HOME", "C:\\Users\\u")], win, Bool.False),
		("Linux: PATH", Linux, [("PATH", "/usr/bin:${lin}")], lin, Bool.True),
		("Macos: PATH, a / at the end", Macos, [("PATH", "${lin}/:/usr/bin")], lin, Bool.True),
		("Linux: the name Path is not PATH", Linux, [("Path", lin)], lin, Bool.False),
		("Linux: the case of the dir matters", Linux, [("PATH", "/home/U/.local/bin")], lin, Bool.False),
		("Linux: `;` is no separator", Linux, [("PATH", "/usr/bin;${lin}")], lin, Bool.False),
		("Linux: no PATH", Linux, [], lin, Bool.False),
	]
	bad = rows.keep_if(|(_, os, env, dir, want)| check(os, env, dir) != want).map(|(label, os, env, dir, want)| (label, want, check(os, env, dir)))
	dbg bad
	bad == []
}
