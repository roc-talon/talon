import lib.ProbeFetch
import lib.Roots

ProbefetchTest :: []

# R-FE7 R-BL7 R-FE1 (slice 265): `ProbeFetch.run_of` is the one place that makes the fetch record of the unit fetch (`UnitFlow.first!`) and of the baseline fetch (`Ladder.baseline_fetch!`). `offline` and `downloader` come from `downloads`,
# `downloader` left out is `Auto`, `program` and `roots` are kept. A caller that loses `offline` would download in a `--offline` run (mutants M3, M10).
expect {
	roots = match Roots.from_env([("HOME", "/h"), ("XDG_CACHE_HOME", "/c")]) {
		Ok(r) => r
		Err(_) => crash "the test roots do not parse"
	}
	prog = "/h/bin/roc"
	plain = |offline| ProbeFetch.run_of({ roots, program: prog, downloads: { auto: Ask, allow: Err(NoFlag), yes: Bool.False, mode: Interactive, quiet: Bool.False, offline, env: [] } })
	chosen = |offline, downloader| ProbeFetch.run_of({ roots, program: prog, downloads: { auto: Ask, allow: Err(NoFlag), yes: Bool.False, mode: Interactive, quiet: Bool.False, offline, env: [], downloader } })
	rows = [
		("online keeps offline false", Str.inspect(plain(Bool.False).offline), Str.inspect(Bool.False)),
		("--offline keeps offline true", Str.inspect(plain(Bool.True).offline), Str.inspect(Bool.True)),
		("no downloader is Auto", Str.inspect(plain(Bool.False).downloader), Str.inspect(Auto)),
		("a downloader passes through (Curl)", Str.inspect(chosen(Bool.False, Curl).downloader), Str.inspect(Curl)),
		("a downloader passes through (Wget)", Str.inspect(chosen(Bool.False, Wget).downloader), Str.inspect(Wget)),
		("a bad downloader passes through", Str.inspect(chosen(Bool.False, Bad("x")).downloader), Str.inspect(Bad("x"))),
		("the program is kept", plain(Bool.False).program, prog),
		("offline and downloader are independent", Str.inspect((chosen(Bool.True, Wget).offline, chosen(Bool.True, Wget).downloader)), Str.inspect((Bool.True, Wget))),
		("offline with no downloader", Str.inspect((plain(Bool.True).offline, plain(Bool.True).downloader)), Str.inspect((Bool.True, Auto))),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
