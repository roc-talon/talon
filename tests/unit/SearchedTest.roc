import lib.Fail
import lib.Roots

SearchedTest :: [].{}

# R-LY11 R-LY5 (slice 337, Design Q741): the line that an exit 13 stop for a compiler that is not installed adds. `Roots.searched_line(os, env)` gives the toolchains dir that the run searched, as the Fx calls name it
# (`<cache>/toolchains`, a `/` after the cache root also on Windows). With `XDG_CACHE_HOME` set (and absolute), the line says that the variable moves the cache root. The text is a proposal (TW24).
expect {
	rows = [
		("Linux, HOME only: no note", Linux, [("HOME", "/home/u")], Ok("  searched: /home/u/.cache/roc/toolchains")),
		(
			"Linux, XDG_CACHE_HOME set: the note",
			Linux,
			[("HOME", "/home/u"), ("XDG_CACHE_HOME", "/x/cache")],
			Ok("  searched: /x/cache/roc/toolchains (the cache root follows XDG_CACHE_HOME)"),
		),
		(
			"macOS, XDG_CACHE_HOME set: the note",
			Macos,
			[("HOME", "/Users/u"), ("XDG_CACHE_HOME", "/x/cache")],
			Ok("  searched: /x/cache/roc/toolchains (the cache root follows XDG_CACHE_HOME)"),
		),
		(
			"Linux, XDG_CACHE_HOME is not an absolute path: it is not set (R-LY5), no note",
			Linux,
			[("HOME", "/home/u"), ("XDG_CACHE_HOME", "rel/cache")],
			Ok("  searched: /home/u/.cache/roc/toolchains"),
		),
		(
			"Linux, XDG_CACHE_HOME is empty: not set, no note",
			Linux,
			[("HOME", "/home/u"), ("XDG_CACHE_HOME", "")],
			Ok("  searched: /home/u/.cache/roc/toolchains"),
		),
		(
			"Linux, ROC_CACHE_DIR does not move toolchains/ (R-CR1): no note",
			Linux,
			[("HOME", "/home/u"), ("ROC_CACHE_DIR", "/y/build")],
			Ok("  searched: /home/u/.cache/roc/toolchains"),
		),
		(
			"Windows, LOCALAPPDATA applies: the note names LOCALAPPDATA",
			Windows,
			[("LOCALAPPDATA", "C:\\Users\\u\\AppData\\Local"), ("APPDATA", "C:\\Users\\u\\AppData\\Roaming")],
			Ok("  searched: C:\\Users\\u\\AppData\\Local\\roc/toolchains (the cache root follows LOCALAPPDATA)"),
		),
		(
			"Windows, an absolute XDG_CACHE_HOME applies first: the note names XDG_CACHE_HOME",
			Windows,
			[("XDG_CACHE_HOME", "D:\\cache"), ("LOCALAPPDATA", "C:\\Users\\u\\AppData\\Local"), ("APPDATA", "C:\\Users\\u\\AppData\\Roaming")],
			Ok("  searched: D:\\cache\\roc/toolchains (the cache root follows XDG_CACHE_HOME)"),
		),
		(
			"Windows, XDG_CACHE_HOME is not absolute: LOCALAPPDATA applies (R-LY10)",
			Windows,
			[("XDG_CACHE_HOME", "cache"), ("LOCALAPPDATA", "C:\\Users\\u\\AppData\\Local"), ("APPDATA", "C:\\Users\\u\\AppData\\Roaming")],
			Ok("  searched: C:\\Users\\u\\AppData\\Local\\roc/toolchains (the cache root follows LOCALAPPDATA)"),
		),
		(
			"Windows, HOME is the last choice: no note",
			Windows,
			[("HOME", "C:\\Users\\u"), ("APPDATA", "C:\\Users\\u\\AppData\\Roaming"), ("LOCALAPPDATA", "")],
			Ok("  searched: C:\\Users\\u\\.cache\\roc/toolchains"),
		),
	]
	got = |os, env| Roots.searched_line(os, env).map_err(|_| NoLine)
	bad = rows.keep_if(|(_, os, env, want)| got(os, env) != want).map(|(label, os, env, want)| (label, want, got(os, env)))
	dbg bad
	bad == []
}

# R-LY11 (slice 337): `Fail.with_searched(fail, line)` puts the line after the message, on a new line. The kind and the other fields stay. An empty line gives the failure as it is.
expect {
	base = Fail.new(Consent, "the compiler 0.1.0 is not installed. Run: tln roc install 0.1.0.")
	line = "  searched: /x/roc/toolchains (the cache root follows XDG_CACHE_HOME)"
	got = base.with_searched(line)
	got.kind == Consent and got.message == "the compiler 0.1.0 is not installed. Run: tln roc install 0.1.0.\n${line}" and got.details == base.details and base.with_searched("") == base
}
