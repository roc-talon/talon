import pf.Path
import lib.Probe
import FakeBase

## The job calls of the fake `Fx` (http, spawn, probes, exec). The answers come from the files in `<w>/fx/`.
## The table of the `fx/` files and the log lines is in the doc of `FakeFx`. Each call gets the case dir `w` first.
FakeJobs :: [].{

	## The answer of the fake `http_get!` (see the table in `FakeFx.roc`). The route is `<host>/<path>[?<query>]` of the URL.
	http_get! : Str, { url : Str, headers : List((Str, Str)) } => Try({ status : U16, headers : List((Str, Str)), body : Str }, [Timeout, Failed(Str)])
	http_get! = |w, request| {
		FakeBase.log!(w, "http_get ${request.url}")
		for (name, value) in request.headers {
			FakeBase.log!(w, "  ${name}: ${value}")
		}
		route_answer!(w, "GET", request.url, request.headers)
	}

	## Slice 261c (R-LV7, TESTING.md 2.3): the answer of the fake `http_get_bytes!`: the routes and the meta lines of `http_get!` (the n-th answer counts `http_get` and
	## `http_get_bytes` lines of the URL as `GET`), the body as the bytes of the file. The log has the line `http_get_bytes <url>` and the header lines as for `http_get!`.
	http_get_bytes! : Str, { url : Str, headers : List((Str, Str)) } => Try({ status : U16, headers : List((Str, Str)), body : List(U8) }, [Timeout, Failed(Str)])
	http_get_bytes! = |w, request| {
		FakeBase.log!(w, "http_get_bytes ${request.url}")
		for (name, value) in request.headers {
			FakeBase.log!(w, "  ${name}: ${value}")
		}
		match route_raw!(w, "GET", request.url, request.headers) {
			Ok(a) => match a.body {
				Text(text) => Ok({ status: a.status, headers: a.headers, body: text.to_utf8() })
				File(file) => Ok({ status: a.status, headers: a.headers, body: route_bytes!(file) })
			}
			Err(e) => Err(e)
		}
	}

	## Slice 200. The answer of the fake `http_send!`: the route of the method (`<route>.POST`, `<route>.PUT`, `<route>.DELETE`, and the plain `<route>` for `Get`),
	## the same meta lines, and the n-th answer of the route. The log has the request body (see `FakeFx.roc`).
	http_send! : Str, { method : [Get, Post, Put, Delete], url : Str, headers : List((Str, Str)), body : Str, timeout_s : U64 } => Try({ status : U16, headers : List((Str, Str)), body : Str }, [Timeout, Failed(Str)])
	http_send! = |w, request| {
		method = method_text(request.method)
		FakeBase.log!(w, "http_send ${method} ${request.url} timeout=${request.timeout_s.to_str()}")
		for (name, value) in request.headers {
			FakeBase.log!(w, "  ${name}: ${value}")
		}
		if !request.body.is_empty() {
			FakeBase.log!(w, "  <body> ${escape_body(request.body)}")
		}
		route_answer!(w, method, request.url, request.headers)
	}

	## Slice 200. The fake `http_all!`: the log line `http_all limit=<n>`, then each request as `http_send!` logs it, in the order of the list. The results are in the order of the list.
	http_all! : Str, { requests : List({ method : [Get, Post, Put, Delete], url : Str, headers : List((Str, Str)), body : Str, timeout_s : U64 }), limit : U64, tmp_dir : Str } => List(Try({ status : U16, headers : List((Str, Str)), body : Str }, [Timeout, Failed(Str)]))
	http_all! = |w, batch| {
		FakeBase.log!(w, "http_all limit=${batch.limit.to_str()} tmp=${batch.tmp_dir}")
		var $results = []
		for request in batch.requests {
			$results = $results.append(FakeJobs.http_send!(w, request))
		}
		$results
	}

	## Slice 200. The fake `sleep!`: waits for no time, and writes the line `sleep <ms>`.
	sleep! : Str, U64 => {}
	sleep! = |w, ms| FakeBase.log!(w, "sleep ${ms.to_str()}")

	## The answer of the fake `spawn_all!` (see the table in `FakeFx.roc`). Slice 294: a call with `watch` gets the ticks of `fx/progress` (`spawn_ticks!`), and `ms` of a job is the last time of its
	## series (0 with none).
	## Slice 295 (R-DA19): `watch` carries a state from tick to tick: the first tick gets `start`, each next tick what the tick before gave back.
	spawn_all! : Str, { jobs : List({ argv : List(Str), cwd : Try(Str, [Inherit]) }), limit : U64, watch : Try({ sizes : List(Str), start : s, tick! : s, { ms : U64, sizes : List(U64) } => s }, [None]) } => List({ ended : [Exited(I32), Signaled(I32), NotStarted(Str)], stdout : Str, stderr_last : Str, ms : U64 })
	spawn_all! = |w, batch| {
		FakeBase.log!(w, "spawn_all limit=${batch.limit.to_str()}")
		rules = FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/jobs")).keep_if(|l| !l.starts_with("#")).map(|l| l.split_on("\t"))
		var $results = []
		for job in batch.jobs {
			text = Str.join_with(job.argv, " ")
			cwd = match job.cwd {
				Ok(dir) => dir
				Err(Inherit) => "${w}/project"
			}
			FakeBase.log!(
				w,
				"  job ${
					match job.cwd {
						Ok(dir) => dir
						Err(Inherit) => "-"
					}
				} ${text}",
			)
			# Slice 074: a needle `@<n>|<text>` is for the n-th run of the case only (a run starts with the call `args`), so one case can answer the same job in another way in each run.
			run_no = FakeBase.lines(FakeBase.read_or_empty!("${w}/out/calls.log")).keep_if(|l| l == "args").len().to_str()
			rule = rules.find_first(
				|fields| match fields {
					[needle, ..] => if needle.starts_with("@") {
						match needle.drop_prefix("@").split_first("|") {
							Ok({ before, after }) => before == run_no and text.contains(after)
							Err(_) => Bool.False
						}
					} else {
						text.contains(needle)
					}
					_ => Bool.False
				},
			)
			one = match rule {
				Ok([_, code, out, err, made]) => {
					for item in made.split_on(";").keep_if(|m| m != "-" and !m.is_empty()) {
						FakeBase.create_item!(item.replace_each("{cwd}", cwd).replace_each("{w}", w).replace_each("{out}", word_after(job.argv, "--output")).replace_each("{dir}", word_after(job.argv, "-C")))
					}
					{ ended: ended_of(code), stdout: if (out == "-") "" else out, stderr_last: if (err == "-") "" else err, ms: series_end(progress_series!(w, text)) }
				}
				_ => { ended: Exited(99), stdout: "", stderr_last: "fake spawn_all: no rule for: ${text}", ms: series_end(progress_series!(w, text)) }
			}
			$results = $results.append(one)
		}
		match batch.watch {
			Ok(watch) => {
				tick! = watch.tick!
				var $series = []
				for job in batch.jobs {
					$series = $series.append(progress_series!(w, Str.join_with(job.argv, " ")))
				}
				series = $series
				var $state = watch.start
				for ms in tick_times(series) {
					$state = tick!($state, { ms, sizes: series.map(|items| size_at(items, ms)) })
				}
			}
			Err(None) => {}
		}
		$results
	}

	## Slice 294: the series of `fx/progress` of a job or a probe: the items of the first rule whose needle is in `text` (none: empty).
	progress_series! : Str, Str => List((U64, U64))
	progress_series! = |w, text| {
		rules = FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/progress")).keep_if(|l| !l.starts_with("#") and !l.is_empty()).map(|l| l.split_on("\t"))
		match rules.find_first(
			|fields| match fields {
				[needle, ..] => text.contains(needle)
				_ => Bool.False
			},
		) {
			Ok([_, items]) => items.split_on(" ").keep_if(|i| !i.is_empty()).map(progress_item)
			_ => []
		}
	}

	## The answer of the fake `probes!` (see the table in `FakeFx.roc`). Slice 031: a unit probe (a `check` in a dir under `/packages/`) is answered by `fx/units` and is not counted for the rows of `fx/probes`.
	## Slice 294: a call with `watch` gets one tick (`ended: Err(Running)`) for each time of the series of `fx/progress` of its probes (the needle is in `<program> <args>`), then one last tick
	## at the last time (0 with none) with `ended: Ok(<the outputs>)`.
	## Slice 295 (R-DA19): `watch` carries a state from tick to tick, as in `spawn_all!`, also to the last tick.
	probes! : Str, { pool : U64, specs : List(Probe.Spec), watch : Try({ start : s, tick! : s, { ms : U64, ended : Try(List(Probe.Output), [Running]) } => s }, [None]) } => List(Probe.Output)
	probes! = |w, round| {
		specs = round.specs
		FakeBase.log!(w, "probes ${specs.len().to_str()}${if (round.pool == 12) "" else " pool=${round.pool.to_str()}"}")
		rows = FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/probes")).keep_if(|l| !l.starts_with("#")).map(|l| l.split_on("\t"))
		units = FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/units")).keep_if(|l| !l.starts_with("#")).map(|l| l.split_on("\t"))
		var $results = []
		for spec in specs {
			index = FakeBase.lines(FakeBase.read_or_empty!("${w}/out/calls.log")).keep_if(|l| l.starts_with("  probe ") and !(l.contains("/packages/") and l.contains(" check "))).len()
			FakeBase.log!(w, "  probe ${spec.dir} ${spec.compiler} ${spec.program} ${Str.join_with(spec.args, " ")} timeout=${spec.timeout.to_str()}")
			if !spec.env.is_empty() {
				FakeBase.log!(w, "    env ${Str.join_with(spec.env.map(|(name, value)| "${name}=${value}"), " ")}")
			}
			describe_copy!(w, spec)
			text! = |name| if (name == "-") "" else FakeBase.read_or_empty!("${w}/fx/${name}")
			is_unit = spec.dir.contains("/packages/") and spec.args.first() == Ok("check")
			hash = spec.dir.split_on("/").last() ?? ""
			one = if is_unit and !FakeBase.exists!(spec.dir) {
				# Slice 036b, F1: the real `Fx` starts a probe in the dir of the package. A package that is not fetched has no dir: `not started: NotFound`.
				{ ended: NotStarted("NotFound"), stdout: "", stderr: "" }
			} else if is_unit {
				# Slice 264: a row `<hash>#<n>` (or `<hash>:<compiler>#<n>`) answers only the n-th unit probe of that hash in the case (n from 1, all runs count); it wins over the rows with no `#`. The code `vanish` deletes the dir of the package from the fake tree and gives `NotStarted("NotFound")` (another process removed it between the fetch and the start).
				nth = FakeBase.lines(FakeBase.read_or_empty!("${w}/out/calls.log")).keep_if(|l| l.starts_with("  probe ") and l.contains("/packages/${hash} ") and l.contains(" check ")).len().to_str()
				found = match units.find_first(|row| row.first() == Ok("${hash}:${spec.compiler}#${nth}")) {
					Ok(row) => Ok(row)
					Err(_) => match units.find_first(|row| row.first() == Ok("${hash}#${nth}")) {
						Ok(row) => Ok(row)
						Err(_) => match units.find_first(|row| row.first() == Ok("${hash}:${spec.compiler}")) {
							Ok(row) => Ok(row)
							Err(_) => units.find_first(|row| row.first() == Ok(hash))
						}
					}
				}
				match found {
					Ok([_, "vanish", _, _]) => {
						_ = Path.delete_all!(Path.utf8(spec.dir))
						{ ended: NotStarted("NotFound"), stdout: "", stderr: "" }
					}
					Ok([_, code, out, err]) => { ended: probe_ended(code), stdout: text!(out), stderr: text!(err) }
					_ => default_probe(spec)
				}
			} else {
				match rows.get(index) {
					Ok([code, out, err]) => { ended: probe_ended(code), stdout: text!(out), stderr: text!(err) }
					Ok([code, out, err, made]) => {
						# Slice 046: a 4th field lists the items that the probe makes (`file:<path>`, `dir:<path>`, as `jobs`): `{w}` is the case dir, `{out}` is the value of `--output=`.
						for item in made.split_on(";").keep_if(|m| m != "-" and !m.is_empty()) {
							FakeBase.create_item!(item.replace_each("{w}", w).replace_each("{out}", output_of(spec.args)))
						}
						{ ended: probe_ended(code), stdout: text!(out), stderr: text!(err) }
					}
					_ => default_probe(spec)
				}
			}
			$results = $results.append(one)
		}
		run_hooks!(w, FakeBase.lines(FakeBase.read_or_empty!("${w}/out/calls.log")).keep_if(|l| l.starts_with("probes ")).len())
		match round.watch {
			Ok(watch) => {
				tick! = watch.tick!
				var $series = []
				for spec in specs {
					$series = $series.append(progress_series!(w, Str.join_with([spec.program].concat(spec.args), " ")))
				}
				times = tick_times($series)
				var $state = watch.start
				for ms in times {
					$state = tick!($state, { ms, ended: Err(Running) })
				}
				_ = tick!($state, { ms: times.last() ?? 0, ended: Ok($results) })
			}
			Err(None) => {}
		}
		$results
	}

	exec! : Str, { argv : List(Str), env : List((Str, Str)) } => Try([Exited(I32), Signaled(I32)], [NotStarted(Str)])
	exec! = |w, run| {
		joined = Str.join_with(run.argv, " ")
		FakeBase.log!(w, "exec ${joined}")
		for (name, value) in run.env {
			FakeBase.log!(w, "  env ${name}=${value}")
		}
		rules = FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/exec")).keep_if(|l| !l.starts_with("#")).map(|l| l.split_on("\t"))
		match rules.find_first(|row| joined.contains(row.first() ?? "")) {
			Ok([_, code, ..]) => child_end(code)
			_ => Ok(Exited(0))
		}
	}

	## Slice 057: `exec!` with a working directory. The log line is `exec_in <cwd> <arguments>`, the rules are those of `fx/exec`.
	exec_in! : Str, { argv : List(Str), env : List((Str, Str)), cwd : Str } => Try([Exited(I32), Signaled(I32)], [NotStarted(Str)])
	exec_in! = |w, run| {
		joined = Str.join_with(run.argv, " ")
		FakeBase.log!(w, "exec_in ${run.cwd} ${joined}")
		for (name, value) in run.env {
			FakeBase.log!(w, "  env ${name}=${value}")
		}
		rules = FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/exec")).keep_if(|l| !l.starts_with("#")).map(|l| l.split_on("\t"))
		match rules.find_first(|row| joined.contains(row.first() ?? "")) {
			Ok([_, code, ..]) => child_end(code)
			_ => Ok(Exited(0))
		}
	}

	## Slice 051: `spawn_detached!`. The log line is `spawn_detached <arguments>` and then the `  env` lines, as for `exec!`. The fake starts nothing. The rules are those of `fx/exec`: a rule with the code `notstarted:<text>` gives `Err(NotStarted(text))`, any other result is `Ok({})`.
	spawn_detached! : Str, { argv : List(Str), env : List((Str, Str)) } => Try({}, [NotStarted(Str)])
	spawn_detached! = |w, run| {
		joined = Str.join_with(run.argv, " ")
		FakeBase.log!(w, "spawn_detached ${joined}")
		for (name, value) in run.env {
			FakeBase.log!(w, "  env ${name}=${value}")
		}
		rules = FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/exec")).keep_if(|l| !l.starts_with("#")).map(|l| l.split_on("\t"))
		match rules.find_first(|row| joined.contains(row.first() ?? "")) {
			Ok([_, code, ..]) => if (code.starts_with("notstarted:")) Err(NotStarted(code.drop_prefix("notstarted:"))) else Ok({})
			_ => Ok({})
		}
	}
}

## `probe-text`: see the table at the top.
describe_copy! : Str, Probe.Spec => {}
describe_copy! = |w, spec| {
	if FakeBase.exists!("${w}/fx/probe-text") and spec.dir.contains("/talon/tmp/") and spec.args.first() == Ok("check") {
		var $names = []
		match Path.list!(Path.utf8(spec.dir)) {
			Ok(paths) => for p in paths {
				name = match Path.filename(p) {
					Ok(f) => f.display()
					Err(_) => p.display()
				}
				$names = $names.append(
					match Path.is_dir!(p) {
						Ok(Bool.True) => "${name}/"
						_ => name
					},
				)
			}
			Err(_) => {}
		}
		names = $names.sort_with(|a, b| compare_text(a, b))
		FakeBase.log!(w, "  copy-entries ${Str.join_with(names, " ")}")
		file = spec.args.get(1) ?? ""
		all = FakeBase.read_or_empty!("${spec.dir}/${file}").split_on("\n")
		for line in header_lines(all) {
			FakeBase.log!(w, "  | ${line}")
		}
		var $rels = []
		match Path.list!(Path.utf8(spec.dir)) {
			Ok(paths) => for p in paths {
				name = match Path.filename(p) {
					Ok(f) => f.display()
					Err(_) => p.display()
				}
				match Path.is_dir!(p) {
					Ok(Bool.True) => match Path.list!(p) {
						Ok(inner) => for q in inner {
							inner_name = match Path.filename(q) {
								Ok(f) => f.display()
								Err(_) => q.display()
							}
							$rels = $rels.append("${name}/${inner_name}")
						}
						Err(_) => {}
					}
					_ => {
						$rels = $rels.append(name)
					}
				}
			}
			Err(_) => {}
		}
		for rel in $rels.keep_if(|r| r.ends_with(".roc") and r != file).sort_with(|a, b| compare_text(a, b)) {
			for line in FakeBase.read_or_empty!("${spec.dir}/${rel}").split_on("\n").keep_if(|l| l.starts_with("import \"")) {
				FakeBase.log!(w, "  ~ ${rel}: ${line}")
			}
		}
	}
}

## The lines from the first to the first one that starts with `}`, that one included.
header_lines : List(Str) -> List(Str)
header_lines = |all| match all.find_first_index(|l| l.starts_with("}")) {
	Ok(i) => all.take_first(i + 1)
	Err(_) => all
}

compare_text : Str, Str -> [Before, Same, After]
compare_text = |a, b| bytes_before(Str.to_utf8(a), Str.to_utf8(b))

bytes_before : List(U8), List(U8) -> [Before, Same, After]
bytes_before = |a, b| match (a, b) {
	([], []) => Same
	([], _) => Before
	(_, []) => After
	([x, .. as ra], [y, .. as rb]) => if (x < y) Before else if (x > y) After else bytes_before(ra, rb)
}

## `hooks`: see the table at the top. `n` is the number of `probes` calls so far.
run_hooks! : Str, U64 => {}
run_hooks! = |w, n| {
	for rule in FakeBase.lines(FakeBase.read_or_empty!("${w}/fx/hooks")).map(|l| l.split_on("\t")) {
		match rule {
			["after-probes", count, file, from, to] => if U64.from_str(count) == Ok(n) {
				path = "${w}/${file}"
				text = FakeBase.read_or_empty!(path)
				_ = Path.write_utf8!(Path.utf8(path), text.replace_first(from.replace_each("\\n", "\n"), to.replace_each("\\n", "\n")))
				FakeBase.log!(w, "hook ${file}")
			}
			# Slice 265: a rule with 4 fields `after-probes`, `<n>`, `delete`, `<path>` deletes the dir or file `<w>/<path>` after the n-th `probes` call (another process runs `tln cache clean` between two steps of the command). The log has `hook delete <path>`.
			["after-probes", count, "delete", file] => if U64.from_str(count) == Ok(n) {
				_ = Path.delete_all!(Path.utf8("${w}/${file}"))
				FakeBase.log!(w, "hook delete ${file}")
			}
			_ => {}
		}
	}
}

# Slice 087 (R-RUN18, R-RUN7): the end of a child of `exec!` and `exec_in!` by the code of a rule of `fx/exec`: `<n>` is `Exited(n)`, `signal:<n>` is `Signaled(n)`, `notstarted:<text>` is `Err(NotStarted(text))`.
child_end : Str -> Try([Exited(I32), Signaled(I32)], [NotStarted(Str)])
child_end = |code| match ended_of(code) {
	Exited(n) => Ok(Exited(n))
	Signaled(n) => Ok(Signaled(n))
	NotStarted(text) => Err(NotStarted(text))
}

ended_of : Str -> [Exited(I32), Signaled(I32), NotStarted(Str)]
ended_of = |code| if code.starts_with("signal:") {
	Signaled(I32.from_str(code.drop_prefix("signal:")) ?? 9)
} else if code.starts_with("notstarted:") {
	NotStarted(code.drop_prefix("notstarted:"))
} else {
	Exited(I32.from_str(code) ?? 99)
}

probe_ended : Str -> [Exited(I32), Signaled(I32), TimedOut, NotStarted(Str)]
probe_ended = |code| if code == "timeout" {
	TimedOut
} else if code.starts_with("signal:") {
	Signaled(I32.from_str(code.drop_prefix("signal:")) ?? 9)
} else if code.starts_with("notstarted:") {
	NotStarted(code.drop_prefix("notstarted:"))
} else {
	Exited(I32.from_str(code) ?? 99)
}

default_probe : Probe.Spec -> Probe.Output
default_probe = |spec| match spec.args {
	["build", _, output, "--no-cache"] => { ended: Exited(0), stdout: "0 errors and 0 warnings found in 0ms while successfully building:\n\n    ${output.drop_prefix("--output=")}\n", stderr: "" }
	[_, file, ..] => { ended: Exited(0), stdout: "No errors found in 0ms for ${file}\n", stderr: "" }
	_ => { ended: Exited(0), stdout: "", stderr: "" }
}

## The argument after `flag` in the arguments of a job, or the empty text (slice 021: the `{out}` and `{dir}` of a rule of `jobs`).
word_after : List(Str), Str -> Str
word_after = |argv, flag| match argv.find_first_index(|word| word == flag) {
	Ok(i) => argv.get(i + 1) ?? ""
	Err(_) => ""
}

## Slice 046: the value of the `--output=<path>` argument of a build probe, or the empty text.
output_of : List(Str) -> Str
output_of = |args| match args.find_first(|word| word.starts_with("--output=")) {
	Ok(word) => word.drop_prefix("--output=")
	Err(_) => ""
}

## Slice 261c: the bytes of the body of a route (the rule of `route_body!`). A file that cannot be read is no bytes.
route_bytes! : Str => List(U8)
route_bytes! = |route| {
	file = match Path.is_dir!(Path.utf8(route)) {
		Ok(Bool.True) => "${route}/@"
		_ => route
	}
	Path.read_bytes!(Path.utf8(file)) ?? []
}

## Slice 046: the body of a route. A route that is a directory (a repo URL `repos/acme/none` that is also the dir of `repos/acme/none/releases`) has its answer in the file `<dir>/@`.
route_body! : Str => Str
route_body! = |route| match Path.is_dir!(Path.utf8(route)) {
	Ok(Bool.True) => FakeBase.read_or_empty!("${route}/@")
	_ => FakeBase.read_or_empty!(route)
}

method_text : [Get, Post, Put, Delete] -> Str
method_text = |method| match method {
	Get => "GET"
	Post => "POST"
	Put => "PUT"
	Delete => "DELETE"
}

## The body in one log line: `\` is `\\`, a new line is `\n`, a carriage return is `\r`.
escape_body : Str -> Str
escape_body = |text| text.replace_each("\\", "\\\\").replace_each("\n", "\\n").replace_each("\r", "\\r")

## Slice 260 (G3): the case-safe form of a route name. An upper-case ASCII letter `X` is `^x`, and `^` is `^^`. On a case-blind file system (macOS APFS) the routes
## `short=Parser` and `short=parser` are one file. The case-safe file `short=^parser` is another file there. `route_answer!` tries the case-safe name first, then the plain name, so a
## case needs the case-safe name only for a route that would collide. A name with no upper-case letter and no `^` is the same in both forms.
case_safe : Str -> Str
case_safe = |text| {
	bytes = text.to_utf8().join_map(
		|b| if b >= 65 and b <= 90 {
			[94, b + 32]
		} else if b == 94 {
			[94, 94]
		} else {
			[b]
		},
	)
	Str.from_utf8(bytes) ?? text
}

## The answer of a route (slice 200 gives it the method and the n-th answer). The files of a route `<r>` (the file of the URL, with the query file first) are:
## `<r>` for `GET` and `<r>.<METHOD>` for another method; then `<file>.<n>` for the n-th request of the same method and URL (n from 2; no such file: `<file>`), each with its `.meta`.
route_answer! : Str, Str, Str, List((Str, Str)) => Try({ status : U16, headers : List((Str, Str)), body : Str }, [Timeout, Failed(Str)])
route_answer! = |w, method, url, request_headers| match route_raw!(w, method, url, request_headers) {
	Ok(a) => match a.body {
		Text(text) => Ok({ status: a.status, headers: a.headers, body: text })
		File(file) => Ok({ status: a.status, headers: a.headers, body: route_body!(file) })
	}
	Err(e) => Err(e)
}

## Slice 261c: the answer of a route with the file of its body (not read yet), so `http_get_bytes!` reads the bytes and the other calls read the text.
route_raw! : Str, Str, Str, List((Str, Str)) => Try({ status : U16, headers : List((Str, Str)), body : [Text(Str), File(Str)] }, [Timeout, Failed(Str)])
route_raw! = |w, method, url, request_headers| {
	rest = url.drop_prefix("https://").drop_prefix("http://")
	(path_part, query) = match rest.split_on("?") {
		[p] => (p, "")
		[p, .. as q] => (p, Str.join_with(q, "?"))
		[] => (rest, "")
	}
	suffix = if (method == "GET") "" else ".${method}"
	# Slice 260 (G3): the case-safe name of a route comes first, then the plain name (see `case_safe`).
	has! = |f| FakeBase.exists!(f) or FakeBase.exists!("${f}.meta")
	with_query = "${w}/fx/http/${path_part}?${query}${suffix}"
	plain = "${w}/fx/http/${path_part}${suffix}"
	safe_query = "${w}/fx/http/${case_safe(path_part)}?${case_safe(query)}${suffix}"
	safe_plain = "${w}/fx/http/${case_safe(path_part)}${suffix}"
	route =
		if !query.is_empty() and has!(safe_query) {
			safe_query
		} else if !query.is_empty() and has!(with_query) {
			with_query
		} else if has!(safe_plain) {
			safe_plain
		} else {
			plain
		}
	# The n-th request of this method and URL: the lines of `calls.log` that start like the line of this request (this request is already in the log).
	n = FakeBase.lines(FakeBase.read_or_empty!("${w}/out/calls.log")).keep_if(
		|l| ((l == "http_get ${url}" or l == "http_get_bytes ${url}") and method == "GET") or l.starts_with("http_send ${method} ${url} timeout="),
	).len()
	nth = "${route}.${n.to_str()}"
	file = if (n > 1 and (FakeBase.exists!(nth) or FakeBase.exists!("${nth}.meta"))) nth else route
	if !FakeBase.exists!(file) and !FakeBase.exists!("${file}.meta") {
		Ok({ status: 404, headers: [], body: Text("{\"message\":\"Not Found\"}") })
	} else {
		meta = FakeBase.lines(FakeBase.read_or_empty!("${file}.meta"))
		status = match meta.find_first(|l| l.starts_with("status ")) {
			Ok(l) => U16.from_str(l.drop_prefix("status ")) ?? 200
			Err(_) => 200
		}
		headers = meta.keep_if(|l| l.starts_with("header ")).map(
			|l| match l.drop_prefix("header ").split_on(":") {
				[name, .. as value] => (name.trim(), Str.join_with(value, ":").trim())
				[] => ("", "")
			},
		)
		fails = meta.find_first(|l| l.starts_with("error "))
		etag = headers.find_first(|(name, _)| name == "ETag")
		sent = request_headers.find_first(|(name, _)| name == "If-None-Match")
		# Slice 200: `require <name>: <value>` (the request has this header, with this exact value) and `require-none <name>` (it has not). A request that breaks one gets 599 `wrong header`.
		header_of = |name| request_headers.find_first(|(h, _)| h.caseless_ascii_equals(name))
		broken = meta.keep_if(|l| l.starts_with("require ") or l.starts_with("require-none ")).any(
			|l| if l.starts_with("require-none ") {
				match header_of(l.drop_prefix("require-none ").trim()) {
					Ok(_) => Bool.True
					Err(_) => Bool.False
				}
			} else {
				match l.drop_prefix("require ").split_first(":") {
					Ok({ before, after }) => match header_of(before.trim()) {
						Ok((_, value)) => value != after.trim()
						Err(_) => Bool.True
					}
					Err(_) => Bool.True
				}
			},
		)
		if broken {
			Ok({ status: 599, headers: [], body: Text("wrong header") })
		} else {
			match fails {
				Ok("error timeout") => Err(Timeout)
				Ok(l) => Err(Failed(l.drop_prefix("error failed ")))
				Err(_) => match (etag, sent) {
					(Ok((_, tag)), Ok((_, same))) if tag == same => Ok({ status: 304, headers, body: Text("") })
					_ => if (status == 304 or status == 204) Ok({ status, headers, body: Text("") }) else Ok({ status, headers, body: File(file) })
				}
			}
		}
	}
}

## Slice 294: one item `<ms>=<bytes>` of `fx/progress` (a bad number is 0).
progress_item : Str -> (U64, U64)
progress_item = |item| match item.split_first("=") {
	Ok({ before, after }) => (U64.from_str(before) ?? 0, U64.from_str(after) ?? 0)
	Err(_) => (0, 0)
}

## Slice 294: the times of all the series, sorted, each once.
tick_times : List(List((U64, U64))) -> List(U64)
tick_times = |series| series.join_map(|items| items.map(|(ms, _)| ms)).sort_with(|a, b| a.order_relative_to(b)).fold([], |acc, ms| if (acc.last() == Ok(ms)) acc else acc.append(ms))

## Slice 294: the size of a series at a time: its last item at or before the time, else 0.
size_at : List((U64, U64)), U64 -> U64
size_at = |items, ms| items.keep_if(|(at, _)| at <= ms).last().map_ok(|(_, size)| size) ?? 0

## Slice 294: the last time of a series (0 for none).
series_end : List((U64, U64)) -> U64
series_end = |items| items.last().map_ok(|(ms, _)| ms) ?? 0
