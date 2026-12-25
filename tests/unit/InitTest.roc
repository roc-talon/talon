import lib.Args
import lib.Fail
import lib.Ident
import lib.Index
import lib.Init
import lib.InitStub
import lib.InitText

InitTest :: [].{}

# Slice 279a (R-ID5, Q658 (3)): the hash of a release URL is a roc hash text: at least 32 base58 characters, no leading `1`. A fixture hash is a readable name
# (`<repo>x<version with x>`) with `0` as `o` and `l` as `L` (not base58), after `2` characters up to 32. `research/slice-279a/migrate_fixtures.py` has the same rule.
fake_hash : Str -> Str
fake_hash = |name| {
	text = name.replace_each(".", "x").replace_each("0", "o").replace_each("l", "L")
	pad = "2".repeat(U64.minus_saturated(32, text.count_utf8_bytes()))
	"${pad}${text}"
}

now = 1792065600

day = 86400

# A release URL of the fixture host (as in `upgrade.roc`).
u = |ver| {
	fixture_hash = fake_hash("bx${ver}")
	"https://github.com/roc-lang/basic-cli/releases/download/${ver}/${fixture_hash}.tar.zst"
}

cand = |ver, days| match Ident.of_url(u(ver)) {
	Ok(ident) => { url: u(ver), ident, tag: ver, published_at: now - days * day, size: 1 }
	Err(_) => crash "bad test URL"
}

# The start release as text: the URL, or `none`.
start_view = |rows, min_age| match Init.start({ name: "roc-lang/basic-cli", list: rows.map(|(ver, days)| cand(ver, days)), now, min_age, exclude: [] }) {
	Ok(c) => c.url
	Err(NoRelease) => "none"
}

# The options of `init` as text (the failure is a text: an `Err` record with a `Bool` crashes `roc test`).
read_view = |words| match Args.parse(words) {
	Err(stop) => Fail.line(stop.fail)
	Ok(args) => match Init.read(args) {
		Err(f) => Fail.line(f)
		Ok(plan) => {
			t = match plan.template {
				App => "app"
				Package => "package"
			}
			p = match plan.named {
				Ok(name) => name
				Err(Unset) => "-"
			}
			c = match plan.ci {
				Ci => "ci"
				NoCi => "no-ci"
			}
			"${t} ${p} ${c}"
		}
	}
}

# R-CM1 R-IN1 R-IN6 R-EC2 R-IN9 (the checks of an `init` line; slice 085: the name message gets the second form, and `acme/pfx@1` is a version now, see the next expect): no operand is an app, the template names, `--platform`, `--ci` (default: the CI file). The failure texts are a proposal (TW24).
expect {
	rows = [
		(["init"], "app - ci"),
		(["init", "app"], "app - ci"),
		(["init", "package"], "package - ci"),
		(["init", "package", "--ci", "none"], "package - no-ci"),
		(["init", "--ci", "github"], "app - ci"),
		(["init", "--ci=none", "--platform=acme/pfx"], "app acme/pfx no-ci"),
		(["init", "app", "--platform", "acme/pfx"], "app acme/pfx ci"),
		(["init", "lib"], "tln: error[usage]: unknown template 'lib': use app or package"),
		(["init", "App"], "tln: error[usage]: unknown template 'App': use app or package"),
		(["init", "app", "package"], "tln: error[usage]: tln init takes one template name (app or package), got 2 names"),
		(["init", "--ci", "yes"], "tln: error[usage]: --ci must be github or none, not 'yes'"),
		(["init", "--ci"], "tln: error[usage]: flag '--ci' needs a value"),
		(["init", "--platform"], "tln: error[usage]: flag '--platform' needs a value"),
		# Slice 290 gap test (Design Q687: `init` is unchanged): an empty inline value passes `Args` (as at HEAD) and the name check of `Init` refuses it.
		(["init", "--platform="], "tln: error[usage]: '' is not a platform name: use owner/repo, owner/repo/<package> or owner/repo@1.2.3"),
		# Q4, Q6: `--platform` is a full name `owner/repo` and does not work with a package
		(["init", "package", "--platform", "acme/pfx"], "tln: error[usage]: --platform does not work with the package template: a package has no platform"),
		(["init", "--platform", "pfx"], "tln: error[usage]: 'pfx' is not a platform name: use owner/repo, owner/repo/<package> or owner/repo@1.2.3"),
		(["init", "--platform", "a/b/c/d"], "tln: error[usage]: 'a/b/c/d' is not a platform name: use owner/repo, owner/repo/<package> or owner/repo@1.2.3"),
		# Slice 279c (Q279b-4 (A), R-IN1, R-SC8): `owner/repo/<shown>` is the name of a prefixed platform (3 parts), as `tln add` reads it.
		(["init", "--platform", "a/b/c"], "app a/b/c ci"),
		(["init", "--platform", "/pfx"], "tln: error[usage]: '/pfx' is not a platform name: use owner/repo, owner/repo/<package> or owner/repo@1.2.3"),
	]
	bad = rows.keep_if(|(words, want)| read_view(words) != want).map(|(words, want)| (words, want, read_view(words)))
	dbg bad
	bad == []
}

# R-IN1 R-IN2 R-C7: the release that the template starts at. The highest version of the releases that min-release-age does not hide (a release at the limit is visible). The resolve then moves it as `upgrade` does.
expect {
	two_days = 2 * day
	rows = [
		# The highest version, not the newest time (0.24.1 is newer than 0.25.0), and numbers, not text (0.10.0 is above 0.9.0)
		(start_view([("0.9.0", 40), ("0.25.0", 30), ("0.24.1", 10), ("0.10.0", 20)], two_days), u("0.25.0")),
		(start_view([("0.9.0", 40), ("0.10.0", 20)], two_days), u("0.10.0")),
		# R-C7: a release of 1 day is hidden by 2 days, and visible when the age is 0 or 1 day. At the limit it is visible.
		(start_view([("0.24.0", 30), ("0.25.0", 30), ("0.26.0", 1)], two_days), u("0.25.0")),
		(start_view([("0.25.0", 30), ("0.26.0", 1)], 0), u("0.26.0")),
		(start_view([("0.25.0", 30), ("0.26.0", 1)], day), u("0.26.0")),
		(start_view([("0.25.0", 30), ("0.26.0", 2)], two_days), u("0.26.0")),
		(start_view([("0.25.0", 30), ("0.26.0", 2), ("0.27.0", 1)], two_days), u("0.26.0")),
		# no release is left
		(start_view([("0.26.0", 1)], two_days), "none"),
		(start_view([("0.25.0", 1), ("0.26.0", 0)], two_days), "none"),
		(start_view([], two_days), "none"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# R-IN1 R-IN4 R-IN5 R-IN6 (the texts of the files, a proposal, TW24): the app has the platform entry and no `roc:` entry (the resolve writes the pin), and no `talon.toml` text exists. The default platform has a hello world (another platform gets the stub of `InitStub`, slice 055). The CI file has the version of `tln` twice and the 4 steps of R-IN6.
expect {
	url = "https://github.com/roc-lang/basic-cli/releases/download/0.25.0/h.tar.zst"
	hello = InitText.app_file({ name: "roc-lang/basic-cli", url })
	ci = InitText.ci_file("1.2.3")
	checks = [
		(InitText.default_platform, "roc-lang/basic-cli"),
		(hello, "app [main!] {\n\tpf: platform \"${url}\",\n}\n\nimport pf.Stdout\n\nmain! = |_args| {\n\tStdout.line!(\"Hello, World!\")?\n\tOk({})\n}\n"),
		(InitText.package_file, "package [] {\n}\n"),
		(if (hello.contains("roc:") or InitText.package_file.contains("roc:")) "a roc entry" else "no roc entry", "no roc entry"),
		(if (ci.contains("curl -fsSL https://github.com/roc-talon/talon/releases/download/v1.2.3/install.sh | sh -s -- --yes --version 1.2.3\n")) "install line" else "no install line", "install line"),
		(if (ci.contains("runs-on: ubuntu-latest\n")) "ubuntu-latest" else "other runner", "ubuntu-latest"),
		(if (ci.contains("TALON_AUTO_INSTALL: \"yes\"")) "auto install" else "no auto install", "auto install"),
		(if (ci.contains("run: tln install --frozen\n") and ci.contains("run: roc check\n") and ci.contains("run: roc test\n")) "steps" else "missing step", "steps"),
		(if (ci.contains("0.0.0")) "the version is fixed" else "the version is a parameter", "the version is a parameter"),
		(if (ci.contains("tln audit")) "audit" else "no audit", "no audit"),
	]
	bad = checks.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# R-IN8 R-SM2 (answer OP8, a proposal for the layout, TW24): the stub app of `init --platform`. The app gives the platform each value of its `requires` clause, with the body `crash "write the app"`: a lambda with one `_` for each argument of a
# function type (`()` has none), a record of stubs for a record type (a tab more for each level), `Alias : {}` for each alias of `[Alias : var] for name : ...`, and the app exposes each alias and each name. A type of another form
# (`Str`, `U16`, `List(Str)`, a tag union) has no stub: exit 2, the message names the first such type in source order, also one in a record field (R-SM2 "any other type"). A clause with 2 or more entries is exit 2 (answer Q6) only when an entry is not a function type (slice 331, Design Q736). The reading of the clause (comments, strings, the old form
# `requires {} { ... }`, entries) is in the doc of `InitStub.app_text`.
expect {
	url = "https://github.com/acme/pf/releases/download/0.1.0/h.tar.zst"
	hdr = |clause, before| "platform \"acme\"\n${before}\trequires ${clause}\n\texposes [Std]\n\tpackages {}\n\tprovides [main_for_host!]\n"
	view = |clause, before| match InitStub.app_text({ name: "acme/pf", url, text: hdr(clause, before) }) {
		Ok(text) => text
		Err(f) => Fail.line(f)
	}
	stub_app = |names, body| "app [${names}] {\n\tpf: platform \"${url}\",\n}\n\n${body}"
	crashes = "crash \"write the app\""
	no_clause = "tln: error[usage]: acme/pf has no requires clause: it is not a platform (R-IN8)"
	no_stub = |value, type_text| "tln: error[usage]: cannot make the stub app for acme/pf: the value ${value} of its requires clause has the type ${type_text}, and R-SM2 has no stub for that type (R-IN8). Nothing was written."
	many = |n, value, type_text| "tln: error[usage]: cannot make the stub app for acme/pf: its requires clause has ${n} values, and the value ${value} has the type ${type_text}. With 2 or more values, R-SM2 gives a stub only when each value is a function (R-IN8). Nothing was written."
	rows = [
		# a function of one argument (the new form, a doc comment with `{`, `:` and `,`, a return type with commas and `..`)
		(view("{\n\t\t## the args { and the result: a comment, with : and , in it\n\t\tmain! : List([Utf8(Str), UnixBytes(List(U8))]) => Try({}, [Exit(I32), ..])\n\t}", ""), stub_app("main!", "main! = |_| ${crashes}\n")),
		# the old form with two records, `()` is no argument
		(view("{} { main! : () => {} }", ""), stub_app("main!", "main! = || ${crashes}\n")),
		# 2 and 3 arguments, `->` and `=>`, a comma inside a tuple, a record and a call is no argument separator
		(view("{ f! : a, b => {} }", ""), stub_app("f!", "f! = |_, _| ${crashes}\n")),
		(view("{ g : Str, List(U8) -> U64 }", ""), stub_app("g", "g = |_, _| ${crashes}\n")),
		(view("{ h! : (a, b), { x : U8, y : U8 }, List(Str) => {} }", ""), stub_app("h!", "h! = |_, _, _| ${crashes}\n")),
		# an alias and a record of functions (the basic-webserver form)
		(
			view("{\n\t\t[Context : context] for program : {\n\t\t\tinit! : () => Try(context, Str),\n\t\t\trespond! : Request, context => Try(Response, Str),\n\t\t\tshutdown! : context => {},\n\t\t}\n\t}", ""),
			stub_app("Context, program", "Context : {}\n\nprogram = {\n\tinit!: || ${crashes},\n\trespond!: |_, _| ${crashes},\n\tshutdown!: |_| ${crashes},\n}\n"),
		),
		# 2 aliases and a nested record (the roc-ray form)
		(
			view("{ [Model : model, Msg : msg] for program : { init! : { config : a => b, run! : c => d }, update! : a, b, c => d, render! : a, b => c } }", ""),
			stub_app("Model, Msg, program", "Model : {}\n\nMsg : {}\n\nprogram = {\n\tinit!: {\n\t\tconfig: |_| ${crashes},\n\t\trun!: |_| ${crashes},\n\t},\n\tupdate!: |_, _, _| ${crashes},\n\trender!: |_, _| ${crashes},\n}\n"),
		),
		# one entry with a last comma is one entry
		(view("{} { main! : () => {}, }", ""), stub_app("main!", "main! = || ${crashes}\n")),
		# a record with no field, and a record of a record
		(view("{ z : {} }", ""), stub_app("z", "z = {}\n")),
		# a comment, a string and a nested key named `requires` before the clause never count; a comment inside the clause too
		(
			view("{\n\t\t# main! : Str,\n\t\tmain! : () => {} # a trailing { , : comment\n\t}", "\ttargets: { requires: { x : \"requires { q : Str }\" } }\n"),
			stub_app("main!", "main! = || ${crashes}\n"),
		),
		# R-SM2 "any other type": exit 2, nothing written, the message names the type (answer OP8)
		(view("{ name : Str }", ""), no_stub("name", "Str")),
		(view("{ main! : { go! : () => {}, port : U16 } }", ""), no_stub("main!", "U16")),
		(view("{ main : { run! : () => {}, level : List(U8) } }", ""), no_stub("main", "List(U8)")),
		(view("{ a : { x : Str, y : U8 } }", ""), no_stub("a", "Str")),
		# answer Q6, changed by slice 331 (Design Q736): a clause with 2 or more entries gives a stub for each entry when each entry is a function type (a comma and `name :`, or a comma and `[`, starts an entry).
		# The aliases of all entries come first in the app list, then the names, in source order; then one block for each alias, then one block for each entry (R-SM2). The slice 331 expect below has more rows.
		(view("{} { main! : () => {}, helper! : Str => {}, }", ""), stub_app("main!, helper!", "main! = || ${crashes}\n\nhelper! = |_| ${crashes}\n")),
		(view("{ main! : () => {}, [A : a] for other : () => A }", ""), stub_app("A, main!, other", "A : {}\n\nmain! = || ${crashes}\n\nother = || ${crashes}\n")),
		(view("{ a : () => {},\n\t\tb : () => {}, c : () => {} }", ""), stub_app("a, b, c", "a = || ${crashes}\n\nb = || ${crashes}\n\nc = || ${crashes}\n")),
		# slice 331 (Design Q736): 2 or more entries with one that is not a function type keep exit 2 (the message is in the slice 331 expect below)
		(view("{ main! : () => {}, name : Str }", ""), many("2", "name", "Str")),
		(view("{ [M : m] for p : { start : M, go! : () => {} } }", ""), no_stub("p", "M")),
		(view("{ mode : [Dev, Prod,\n\t\t\tTest] }", ""), no_stub("mode", "[Dev, Prod, Test]")),
		(view("{ n : Try(U8, [Bad]) }", ""), no_stub("n", "Try(U8, [Bad])")),
		# gap rows (slice 055, decisions of the code agent): no entry, an entry of no known form, and a string token that starts no entry: `has no requires clause`, exit 2
		(view("{}", ""), no_clause),
		(view("{ main! }", ""), no_clause),
		(view("{ [A : a] main! : () => {} }", ""), no_clause),
		(view("{ main! : () => {}, \"x, helper! : Str\" }", ""), stub_app("main!", "main! = || ${crashes}\n")),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# R-IN8 R-SM2 R-EC2 (slice 331, Design Q736, a proposal for the layout and the message, TW24): a `requires` clause with 2 or more entries, where each entry is a function type, gives a stub for each entry. The app list has the aliases of
# all entries first, then the names, in source order. The body has one block `Alias : {}` for each alias, then one block `<name> = <lambda>` for each entry, in source order, with one empty line between blocks. One entry keeps the rows of
# the expect above (a record type stays a stub there). With 2 or more entries, an entry that is not a function type (any other type, also a record type, also a record of functions) is exit 2: the message names the first such entry in
# source order and its type (the text of the type with white space as one space), and nothing is written.
expect {
	url = "https://github.com/acme/pf/releases/download/0.1.0/h.tar.zst"
	hdr = |clause| "platform \"acme\"\n\trequires ${clause}\n\texposes [Std]\n\tpackages {}\n\tprovides [main_for_host!]\n"
	view = |clause| match InitStub.app_text({ name: "acme/pf", url, text: hdr(clause) }) {
		Ok(text) => text
		Err(f) => Fail.line(f)
	}
	stub_app = |names, body| "app [${names}] {\n\tpf: platform \"${url}\",\n}\n\n${body}"
	crashes = "crash \"write the app\""
	mixed = |n, value, type_text| "tln: error[usage]: cannot make the stub app for acme/pf: its requires clause has ${n} values, and the value ${value} has the type ${type_text}. With 2 or more values, R-SM2 gives a stub only when each value is a function (R-IN8). Nothing was written."
	rows = [
		# 2 functions, the new form, a last comma, `->` and `=>`
		(view("{ init! : () => {}, render : Str -> Str, }"), stub_app("init!, render", "init! = || ${crashes}\n\nrender = |_| ${crashes}\n")),
		# 3 functions on 3 lines (the form of the L2 case init/it7 and the L3 case init/it2), an alias on the first entry: the alias is first in the list and first in the body
		(
			view("{\n\t\t[Model : model] for init! : () => model,\n\t\tupdate! : Str, U64 => {},\n\t\trender! : Str => Str,\n\t}"),
			stub_app("Model, init!, update!, render!", "Model : {}\n\ninit! = || ${crashes}\n\nupdate! = |_, _| ${crashes}\n\nrender! = |_| ${crashes}\n"),
		),
		# aliases on 2 entries (one of them with 2 aliases): all aliases first, in source order, then all names
		(
			view("{ [Model : model] for init! : () => Model, update! : Str => {}, [Msg : msg, Out : out] for step! : Model, Msg => Out }"),
			stub_app("Model, Msg, Out, init!, update!, step!", "Model : {}\n\nMsg : {}\n\nOut : {}\n\ninit! = || ${crashes}\n\nupdate! = |_| ${crashes}\n\nstep! = |_, _| ${crashes}\n"),
		),
		# Q736-3 (answered by the user, 2026-12-22): an alias that 2 entries name gets one block `Alias : {}` and one item in the app list, at its first place (2 blocks would be a duplicate definition).
		# Note: roc 0.1.0 refuses such a platform ("type alias Model is being redeclared"), so the rows fix only what Talon writes.
		(
			view("{ [Model : model] for init! : () => Model, render! : Str => Str, [Model : model] for update! : Model => Model }"),
			stub_app("Model, init!, render!, update!", "Model : {}\n\ninit! = || ${crashes}\n\nrender! = |_| ${crashes}\n\nupdate! = |_| ${crashes}\n"),
		),
		(
			view("{ [Model : model, Msg : msg] for step! : Model, Msg => Model, render! : Str => Str, [Msg : msg, Out : out] for emit! : Msg => Out }"),
			stub_app("Model, Msg, Out, step!, render!, emit!", "Model : {}\n\nMsg : {}\n\nOut : {}\n\nstep! = |_, _| ${crashes}\n\nrender! = |_| ${crashes}\n\nemit! = |_| ${crashes}\n"),
		),
		# the old form with 2 groups; arguments with a tuple, a record and a call are counted at depth 0 only
		(
			view("{} { f! : (a, b), { x : U8, y : U8 }, List(Str) => {}, g : Dict(Str, U8) -> Try(U8, [Bad]) }"),
			stub_app("f!, g", "f! = |_, _, _| ${crashes}\n\ng = |_| ${crashes}\n"),
		),
		# a comment between the entries with `,`, `:` and `{` in it is no token
		(
			view("{\n\t\t## the first: { a, b : c }\n\t\ta! : () => {},\n\t\t# b! : Str, x : U8\n\t\tb! : Str => {},\n\t}"),
			stub_app("a!, b!", "a! = || ${crashes}\n\nb! = |_| ${crashes}\n"),
		),
		# 2 or more entries with one that is not a function type: exit 2, the first such entry in source order
		(view("{ main! : () => {}, name : Str }"), mixed("2", "name", "Str")),
		(view("{ port : U16, main! : () => {} }"), mixed("2", "port", "U16")),
		(view("{ a! : () => {}, b : List(U8), c : Str }"), mixed("3", "b", "List(U8)")),
		(view("{ main! : () => {}, mode : [Dev, Prod,\n\t\tTest] }"), mixed("2", "mode", "[Dev, Prod, Test]")),
		# a record type is not a function type, also a record of functions: with 2 or more entries it is exit 2 (one entry with a record type gives a stub, as above)
		(view("{ program : { init! : () => {} }, main! : () => {} }"), mixed("2", "program", "{ init! : () => {} }")),
		(view("{ [C : c] for program : { init! : () => C, respond! : Str, C => Str }, main! : () => {} }"), mixed("2", "program", "{ init! : () => C, respond! : Str, C => Str }")),
		(view("{} { main! : () => {}, z : {} }"), mixed("2", "z", "{}")),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# The options of `init` as text with the version (slice 085): `<template> <name> <version> <ci>`. The version is `-` when there is none.
read_version_view = |words| match Args.parse(words) {
	Err(stop) => Fail.line(stop.fail)
	Ok(args) => match Init.read(args) {
		Err(f) => Fail.line(f)
		Ok(plan) => {
			t = match plan.template {
				App => "app"
				Package => "package"
			}
			p = match plan.named {
				Ok(name) => name
				Err(Unset) => "-"
			}
			v = match plan.version {
				Ok(version) => version
				Err(Unset) => "-"
			}
			c = match plan.ci {
				Ci => "ci"
				NoCi => "no-ci"
			}
			"${t} ${p} ${v} ${c}"
		}
	}
}

# R-IN9 R-IN1 R-EC2 R-SL3 R-SL15 (slice 085, checks 5 and 6 of `Init.read`): `--platform owner/repo@<version>`. Check 5 is the name: the text has 2 parts at the `/`, no empty part, and at most one `@`; else
# `'<text>' is not a platform name: use owner/repo, owner/repo/<package> or owner/repo@1.2.3`. Check 6 is the part after the `@`: only an exact version of 3 parts is allowed (`Selector.parse` gives `Exact`). A range, a series, `latest`, a nightly tag, a relative step, a git ref
# and an empty text are `'<selector>' is not an exact version: use owner/repo@1.2.3, or owner/repo for the newest release`. Check 4 (the template `package`) stays before both. All failures are exit 2 and run before any read. The texts are a proposal (TW24).
expect {
	not_exact = |text| "tln: error[usage]: '${text}' is not an exact version: use owner/repo@1.2.3, or owner/repo for the newest release"
	not_name = |text| "tln: error[usage]: '${text}' is not a platform name: use owner/repo, owner/repo/<package> or owner/repo@1.2.3"
	platform_words = |text| ["init", "--platform", text]
	rows = [
		(platform_words("acme/pfx@1.2.0"), "app acme/pfx 1.2.0 ci"),
		(platform_words("acme/pfx"), "app acme/pfx - ci"),
		(["init", "app", "--ci", "none", "--platform=roc-lang/basic-cli@0.26.0"], "app roc-lang/basic-cli 0.26.0 no-ci"),
		(platform_words("acme/pfx@10.20.30"), "app acme/pfx 10.20.30 ci"),
		# check 6: not an exact version
		(platform_words("acme/pfx@1.2"), not_exact("1.2")),
		(platform_words("acme/pfx@1"), not_exact("1")),
		(platform_words("acme/pfx@^1"), not_exact("^1")),
		(platform_words("acme/pfx@latest"), not_exact("latest")),
		(platform_words("acme/pfx@nightly-2026-10-09-258ab27"), not_exact("nightly-2026-10-09-258ab27")),
		(platform_words("acme/pfx@-1"), not_exact("-1")),
		(platform_words("acme/pfx@+2"), not_exact("+2")),
		(platform_words("acme/pfx@abc1234"), not_exact("abc1234")),
		(platform_words("acme/pfx@"), not_exact("")),
		# check 5: not a name (before check 6)
		(platform_words("acme/pfx@1.2.0@x"), not_name("acme/pfx@1.2.0@x")),
		(platform_words("acme"), not_name("acme")),
		(platform_words("acme/"), not_name("acme/")),
		(platform_words("/pfx"), not_name("/pfx")),
		(platform_words("a/b/c/d"), not_name("a/b/c/d")),
		(platform_words("a/b/c/d@1.2.0"), not_name("a/b/c/d@1.2.0")),
		(platform_words("a//c"), not_name("a//c")),
		(platform_words("acme/pfx@1.2.0/x"), not_name("acme/pfx@1.2.0/x")),
		(platform_words("acme/@1.2.0"), not_name("acme/@1.2.0")),
		(platform_words("a/b/c/d@^1"), not_name("a/b/c/d@^1")),
		# Slice 279c: the name `a/b/c` is good, so the version is checked (check 6)
		(platform_words("a/b/c@^1"), not_exact("^1")),
		(platform_words("a/b/c@1.2.0"), "app a/b/c 1.2.0 ci"),
		# check 4 first: a package has no platform, with or without a version
		(["init", "package", "--platform", "acme/pfx@1.2.0"], "tln: error[usage]: --platform does not work with the package template: a package has no platform"),
		(["init", "package", "--platform", "acme/pfx@^1"], "tln: error[usage]: --platform does not work with the package template: a package has no platform"),
	]
	bad = rows.keep_if(|(words, want)| read_version_view(words) != want).map(|(words, want)| (words, want, read_version_view(words)))
	dbg bad
	bad == []
}

# The named release as text: its URL and the note, or `none`.
named_view = |rows, version, min_age| match Init.named({ name: "roc-lang/basic-cli", list: rows, version, now, min_age }) {
	Ok({ candidate, note }) => (candidate.url, note)
	Err(NoVersion) => ("none", Err(None))
}

# R-IN9 R-IN10 R-DI6 R-DI3 R-C7 R-C9 R-T9 (slice 085, `Init.named`): the release that `--platform owner/repo@<version>` names. It is the candidate with that version (the list has no draft and no prerelease: `Index.candidates` dropped them), in the URL form
# of the newest of them (R-DI6, `Index.new_entry`). It is chosen although a newer release exists. `min-release-age` does not hide it (R-C7, R-C9): when it is younger than `min_age`, `note` is the R-T9 text with the time of
# `Clock.format_utc`, and a release at exactly `min_age` has no note. `min_age` 0 gives no note. `min-release-age-exclude` is no input: a named release never gets the note of R-C16, so the same call gives the same note for an
# owner that a pattern names. A version that is not in the list gives `NoVersion` (the command prints `owner/repo has no release <version>`, exit 2).
expect {
	other_form = |ver, days| match Ident.of_url("https://github.com/roc-lang/basic-cli/releases/download/rel-${ver}/222222222222222222222222222222bx.tar.zst") {
		Ok(ident) => { url: "https://github.com/roc-lang/basic-cli/releases/download/rel-${ver}/222222222222222222222222222222bx.tar.zst", ident, tag: ver, published_at: now - days * day, size: 1 }
		Err(_) => crash "bad test URL"
	}
	releases = [cand("0.9.0", 40), cand("0.25.0", 30), cand("0.26.0", 5)]
	young = [cand("0.25.0", 30), cand("0.26.0", 1)]
	young_note = Ok("roc-lang/basic-cli 0.26.0 was released 1d ago, less than min-release-age (2d) ago. It is used because the version is named.")
	rows = [
		# the exact one is chosen, although 0.26.0 exists and is newer
		(named_view(releases, "0.25.0", 2 * day), (u("0.25.0"), Err(None))),
		(named_view(releases, "0.9.0", 2 * day), (u("0.9.0"), Err(None))),
		# a young release is not hidden, and the note has its time
		(named_view(young, "0.26.0", 2 * day), (u("0.26.0"), young_note)),
		(named_view(young, "0.25.0", 2 * day), (u("0.25.0"), Err(None))),
		# at the limit: no note. A longer min-release-age (3d, not a limit of 1 second: the unit of the setting is whole days): the note.
		(named_view([cand("0.26.0", 2)], "0.26.0", 2 * day), (u("0.26.0"), Err(None))),
		(named_view([cand("0.26.0", 2)], "0.26.0", 3 * day), (u("0.26.0"), Ok("roc-lang/basic-cli 0.26.0 was released 2d ago, less than min-release-age (3d) ago. It is used because the version is named."))),
		# min-release-age 0: no note
		(named_view(young, "0.26.0", 0), (u("0.26.0"), Err(None))),
		# the URL form of the newest candidate of that version (R-DI6)
		(named_view([cand("0.25.0", 30), other_form("0.25.0", 10)], "0.25.0", 2 * day), ("https://github.com/roc-lang/basic-cli/releases/download/rel-0.25.0/222222222222222222222222222222bx.tar.zst", Err(None))),
		(named_view([other_form("0.25.0", 30), cand("0.25.0", 10)], "0.25.0", 2 * day), (u("0.25.0"), Err(None))),
		# no such release
		(named_view(releases, "9.9.9", 2 * day), ("none", Err(None))),
		(named_view(releases, "0.25", 2 * day), ("none", Err(None))),
		(named_view([], "0.25.0", 2 * day), ("none", Err(None))),
	]
	bad = rows.keep_if(|(got, want)| got != want).map(|(got, want)| (want, got))
	dbg bad
	bad == []
}

# The start release with an exclude list as text.
start_with = |rows, min_age, exclude| match Init.start({ name: "roc-lang/basic-cli", list: rows.map(|(ver, days)| cand(ver, days)), now, min_age, exclude }) {
	Ok(c) => c.url
	Err(NoRelease) => "none"
}

# The note of the start release as text, or `none`.
note_view = |rows, min_age, exclude| match Init.start({ name: "roc-lang/basic-cli", list: rows.map(|(ver, days)| cand(ver, days)), now, min_age, exclude }) {
	Err(NoRelease) => "no release"
	Ok(chosen) => match Init.start_note({ name: "roc-lang/basic-cli", chosen, now, min_age, exclude }) {
		Ok(text) => text
		Err(None) => "none"
	}
}

# R-C15 R-C16 R-C12 R-C7 R-IN1 R-IN2 (slice 085, the `init` row of R-C15): the start release (no version) is not hidden by `min-release-age` when a pattern matches the name `owner/repo` of the platform. The compare is ASCII case-insensitive; `owner/*`
# and `owner/repo` match; another repo of the owner and another owner do not. A pattern has no effect on a release that is old enough, or when `min_age` is 0. `Init.start_note` gives the R-C16 text for a young start release that only the pattern kept
# (the first matching pattern, as written), and `Err(None)` for an old one, for no match and for no pattern.
expect {
	two_days = 2 * day
	rows = [
		([("0.25.0", 30), ("0.26.0", 1)], two_days, [], u("0.25.0")),
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["roc-lang/*"], u("0.26.0")),
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["roc-lang/basic-cli"], u("0.26.0")),
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["ROC-LANG/BASIC-CLI"], u("0.26.0")),
		# another repo of the owner, another owner, a prefix of the owner: hidden
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["roc-lang/other"], u("0.25.0")),
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["other/*"], u("0.25.0")),
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["roc/*"], u("0.25.0")),
		# the second pattern matches
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["other/*", "roc-lang/*"], u("0.26.0")),
		# a bad pattern matches nothing
		([("0.25.0", 30), ("0.26.0", 1)], two_days, ["*/*", "roc-lang/basic-*"], u("0.25.0")),
		# min-release-age 0 and an old newest release: the pattern changes nothing
		([("0.25.0", 30), ("0.26.0", 1)], 0, ["other/*"], u("0.26.0")),
		([("0.25.0", 30), ("0.26.0", 2)], two_days, ["roc-lang/*"], u("0.26.0")),
		# all young
		([("0.26.0", 1)], two_days, [], "none"),
		([("0.26.0", 1)], two_days, ["other/*"], "none"),
		([("0.26.0", 1)], two_days, ["roc-lang/*"], u("0.26.0")),
	]
	bad = rows.keep_if(|(list, min_age, exclude, want)| start_with(list, min_age, exclude) != want).map(|(list, min_age, exclude, want)| (exclude, want, start_with(list, min_age, exclude)))
	dbg bad
	note = "roc-lang/basic-cli 0.26.0 was released 1d ago, less than min-release-age (2d) ago. It is not hidden by min-release-age-exclude: roc-lang/*"
	notes = [
		(note_view([("0.25.0", 30), ("0.26.0", 1)], two_days, ["roc-lang/*"]), note),
		(note_view([("0.25.0", 30), ("0.26.0", 1)], two_days, ["other/*", "roc-lang/*", "roc-lang/basic-cli"]), note),
		(note_view([("0.25.0", 30), ("0.26.0", 1)], two_days, ["ROC-LANG/Basic-Cli"]), "roc-lang/basic-cli 0.26.0 was released 1d ago, less than min-release-age (2d) ago. It is not hidden by min-release-age-exclude: ROC-LANG/Basic-Cli"),
		# an old start release: no note, also with a matching pattern
		(note_view([("0.25.0", 30), ("0.26.0", 2)], two_days, ["roc-lang/*"]), "none"),
		(note_view([("0.25.0", 30), ("0.26.0", 1)], two_days, []), "none"),
		(note_view([("0.25.0", 30), ("0.26.0", 1)], two_days, ["other/*"]), "none"),
		(note_view([("0.25.0", 30), ("0.26.0", 1)], 0, ["roc-lang/*"]), "none"),
		(note_view([("0.26.0", 1)], two_days, []), "no release"),
	]
	bad_notes = notes.keep_if(|(got, want)| got != want)
	dbg bad_notes
	bad == [] and bad_notes == []
}

# Slice 345 (docs/slices/345-release-lines.md, Design Q746): the start release of `init --platform acme/threads` when the repository has 2 release lines: `threads-{v}` with the bare platform and `ws-{v}` with the prefixed package `ws-`.
line_cand : Str, Str, U64 -> Index.Candidate
line_cand = |tag, file, days| {
	hash = fake_hash("tx${tag}${file}".replace_each("-", "x"))
	url = "https://github.com/acme/threads/releases/download/${tag}/${file}${hash}.tar.zst"
	match Ident.of_url(url) {
		Ok(ident) => { url, ident, tag, published_at: now - days * day, size: 1 }
		Err(_) => crash "bad test URL"
	}
}

# The tag of the start release, or the text of the stop.
line_start = |list, version| {
	name = "acme/threads"
	chosen = if version.is_empty() {
		Init.start({ name, list, now, min_age: 2 * day, exclude: [] }).map_err(|_| None)
	} else {
		Init.named({ name, list, version, now, min_age: 2 * day }).map_ok(|n| n.candidate).map_err(|_| None)
	}
	match chosen {
		Ok(c) => match Init.only_prefixed({ name, list, chosen: c }) {
			Ok(text) => text
			Err(None) => c.ident.group.form
		}
		Err(None) => "none"
	}
}

threads_form = "github.com/acme/threads/releases/download/threads-{v}/"

# R-IN1 R-IN9 R-DI6 (slice 345, Q746), RED: `init` starts at the bare platform when a prefixed package of another line is newer, with and without `@<version>`.
expect {
	main1 = line_cand("threads-0.1.0", "", 20)
	ws1 = line_cand("ws-0.1.0", "ws-", 10)
	rows = [
		("no version", line_start([ws1, main1], "")),
		("a version that both lines have", line_start([ws1, main1], "0.1.0")),
	]
	bad = rows.keep_if(|(_, got)| got != threads_form)
	dbg bad
	bad == []
}

# R-IN1 R-IN9 R-DI6 (slice 345, Q746), GREEN before the slice: the stops that stay.
expect {
	main1 = line_cand("threads-0.1.0", "", 20)
	moved2 = line_cand("threads-0.2.0", "threads-", 15)
	ws1 = line_cand("ws-0.1.0", "ws-", 10)
	ws2 = line_cand("ws-0.2.0", "ws-", 5)
	stop = |tag, name| "acme/threads ${tag} has only prefixed packages: acme/threads/${name}. Name one of them."
	rows = [
		("one line that moved from bare to prefixed", line_start([moved2, main1], ""), stop("threads-0.2.0", "threads")),
		("2 lines, each with a prefixed package as the newest", line_start([ws1, moved2, main1], ""), stop("ws-0.1.0", "ws")),
		("a version that only the prefixed line has", line_start([ws2, ws1, main1], "0.2.0"), stop("ws-0.2.0", "ws")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}
