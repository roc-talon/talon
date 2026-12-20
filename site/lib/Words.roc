import Catalog
import records.About

## Words for people. Pure. Rules S-50 to S-56.
##
## | Rule | Text |
## | --- | --- |
## | S-50 | `age`: the time between `then` and `now`, both in milliseconds. Days = difference // 86_400_000. 0 days: `today`. 1: `yesterday`. 2 to 29: `N days ago`. Under 360 days: months = days // 30, `1 month ago`, `N months ago`. Else years = days // 365 (at least 1): `1 year ago`, `N years ago`. `then` after `now`: `today`. |
## | S-51 | `date`: a time in milliseconds as the UTC date `YYYY-MM-DD`. |
## | S-52 | `size`: bytes as decimal units (1 KB = 1000 B) with one decimal: `4.5 MB`, `124.8 KB`. Under 1000: `999 B`. The unit is chosen after the rounding, so 999_999 is `1.0 MB`. Units: B, KB, MB, GB. |
## | S-53 | `target_name`: the table of the 15 target names found in prod (2026-12-19), as in `research/site-design/gen.mjs` (`TARGETS`). `target_system` is the system of a target. |
## | S-54 | A target name that is not in the table is shown as it is, and has no system (`Err(NoSystem)`). |
## | S-57 | `systems`: the systems of a list of targets, each once, in the order macOS, Linux, Windows, OpenBSD, WebAssembly. A target with no system is left out. |
## | S-58 | `exposes_text` (card of a search result): `hits` are the modules that matched the query, `total` is the count of all exposed modules. It names the first 4 hits at most, then counts all other modules: rest = `total` - named. Rest 0: `Exposes A, B and C.` (1 `A`, 2 `A and B`, 3 `A, B and C`, 4 `A, B, C and D`). Rest above 0: `Exposes Sqlite, SqlMigration and 20 more.`; 1 hit: `Exposes Sqlite and 32 more.`; 6 hits of 10: `Exposes A, B, C, D and 6 more.` No hit: `Err(None)`, also when `total` is above 0. |
## | S-59 | `kind_fact` (card): Package `Package, 10 modules` (`1 module`, `0 modules`); Platform `Platform for macOS, Linux and Windows` (systems as S-57; none: `Platform`); App `Tool`; Unknown `Unknown`. |
## | S-79 | (slice 321) `rating_text` (card, package page): the count with the name of its provider, so the reader sees where it is from: `12 GitHub stars`, `1 GitHub star`. A count of 0, and a provider that the site has no words for, are left out. No part is left: `Err(None)`. |
## | S-55 | `install_command` of a name (`owner/repo` or `owner/repo/<shown>`, as shown): a package `tln add <name>`, a platform `tln add --platform <name>` (CLI R-AD29, R-AD33: `tln add` of a platform is an error; a prefixed platform is `tln add --platform owner/repo/<shown>`, read as a full name, Design Q664: question Q4), a tool `tln tool install <name>`. `Unknown` kind: `Err(UnknownKind)`. |
## | S-56 | `kind_label`: `Tool` for App, `Package`, `Platform`, `Unknown`. |
Words :: [].{

	day_ms : U64
	day_ms = 86_400_000

	## S-79.
	rating_text : List(About.Rating) -> Try(Str, [None])
	rating_text = |ratings| match ratings.find_first(|r| r.provider == "github" and r.count > 0) {
		Ok(r) => Ok(Words.plural(r.count, "GitHub star", "GitHub stars", ""))
		Err(_) => Err(None)
	}

	## S-50.
	age : { now : U64, then : U64 } -> Str
	age = |t| {
		days = if (t.then >= t.now) 0 else (t.now - t.then) // Words.day_ms
		if (days == 0) "today"
		else if (days == 1) "yesterday"
		else if (days < 30) "${days.to_str()} days ago"
		else if (days < 360) Words.plural(days // 30, "month", "months", " ago")
		else Words.plural(if (days // 365 < 1) 1 else days // 365, "year", "years", " ago")
	}

	plural : U64, Str, Str, Str -> Str
	plural = |n, one, many, tail| if (n == 1) "1 ${one}${tail}" else "${n.to_str()} ${many}${tail}"

	pad2 : U64 -> Str
	pad2 = |n| if (n < 10) "0${n.to_str()}" else n.to_str()

	## S-51: the civil date of a day count since 1970-01-01 (all in unsigned integers: days are shifted to 0000-03-01).
	date : U64 -> Str
	date = |ms| {
		z = ms // Words.day_ms + 719_468
		era = z // 146_097
		doe = z % 146_097
		yoe = (doe - doe // 1460 + doe // 36_524 - doe // 146_096) // 365
		doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
		mp = (5 * doy + 2) // 153
		d = doy - (153 * mp + 2) // 5 + 1
		m = if (mp < 10) mp + 3 else mp - 9
		y = yoe + era * 400 + (if (m <= 2) 1 else 0)
		"${y.to_str()}-${Words.pad2(m)}-${Words.pad2(d)}"
	}

	## S-52.
	size : U64 -> Str
	size = |bytes| {
		if (bytes < 1000) "${bytes.to_str()} B"
		else {
			kb = Words.tenths(bytes, 1000)
			if (kb < 10_000) Words.one_decimal(kb, "KB")
			else {
				mb = Words.tenths(bytes, 1_000_000)
				if (mb < 10_000) Words.one_decimal(mb, "MB") else Words.one_decimal(Words.tenths(bytes, 1_000_000_000), "GB")
			}
		}
	}

	## The value in tenths of a unit, rounded half up.
	tenths : U64, U64 -> U64
	tenths = |bytes, unit| (bytes * 10 + unit // 2) // unit

	one_decimal : U64, Str -> Str
	one_decimal = |t, unit| "${(t // 10).to_str()}.${(t % 10).to_str()} ${unit}"

	## S-53: target, name, system (`research/site-design/gen.mjs`, `TARGETS`).
	target_table : List((Str, Str, Str))
	target_table = [
		("arm64mac", "macOS, Apple silicon", "macOS"),
		("x64mac", "macOS, Intel", "macOS"),
		("x64musl", "Linux, x64", "Linux"),
		("arm64musl", "Linux, ARM64", "Linux"),
		("x64glibc", "Linux, x64, glibc", "Linux"),
		("arm64glibc", "Linux, ARM64, glibc", "Linux"),
		("x64v1musl", "Linux, x64, older processors", "Linux"),
		("arm64v1musl", "Linux, ARM64, older processors", "Linux"),
		("x64v1glibc", "Linux, x64, glibc, older processors", "Linux"),
		("x64win", "Windows, x64", "Windows"),
		("x64mingw", "Windows, x64, MinGW", "Windows"),
		("x64v1mingw", "Windows, x64, MinGW, older processors", "Windows"),
		("x64openbsd", "OpenBSD, x64", "OpenBSD"),
		("x64v1openbsd", "OpenBSD, x64, older processors", "OpenBSD"),
		("wasm32", "WebAssembly", "WebAssembly"),
	]

	target_name : Str -> Str
	target_name = |t| match Words.target_table.find_first(|row| row.0 == t) {
		Ok(row) => row.1
		Err(_) => t
	}

	target_system : Str -> Try(Str, [NoSystem])
	target_system = |t| match Words.target_table.find_first(|row| row.0 == t) {
		Ok(row) => Ok(row.2)
		Err(_) => Err(NoSystem)
	}

	## S-57.
	systems : List(Str) -> List(Str)
	systems = |ts| {
		found = ts.keep_oks(|t| Words.target_system(t))
		["macOS", "Linux", "Windows", "OpenBSD", "WebAssembly"].keep_if(|s| found.contains(s))
	}

	## `A`, `A and B`, `A, B and C`.
	list_text : List(Str) -> Str
	list_text = |items| match items {
		[] => ""
		[a] => a
		[.. as init, last] => "${Str.join_with(init, ", ")} and ${last}"
	}

	## S-58.
	exposes_text : { hits : List(Str), total : U64 } -> Try(Str, [None])
	exposes_text = |a| {
		named = a.hits.take_first(4)
		rest = if (a.total > named.len()) a.total - named.len() else 0
		if (named.is_empty()) Err(None)
		else if (rest == 0) Ok("Exposes ${Words.list_text(named)}.")
		else Ok("Exposes ${Words.list_text(named.append("${rest.to_str()} more"))}.")
	}

	## S-59.
	kind_fact : { kind : Catalog.Kind, modules : List(Str), target_names : List(Str) } -> Str
	kind_fact = |f| match f.kind {
		Package => {
			n = f.modules.len()
			"Package, ${n.to_str()} ${if (n == 1) "module" else "modules"}"
		}
		Platform => {
			names = Words.systems(f.target_names)
			if (names.is_empty()) "Platform" else "Platform for ${Words.list_text(names)}"
		}
		App => "Tool"
		Unknown => "Unknown"
	}

	## S-55.
	install_command : Catalog.Kind, Str -> Try(Str, [UnknownKind])
	install_command = |kind, name| match kind {
		Package => Ok("tln add ${name}")
		Platform => Ok("tln add --platform ${name}")
		App => Ok("tln tool install ${name}")
		Unknown => Err(UnknownKind)
	}

	## S-56.
	kind_label : Catalog.Kind -> Str
	kind_label = |k| match k {
		App => "Tool"
		Package => "Package"
		Platform => "Platform"
		Unknown => "Unknown"
	}
}
