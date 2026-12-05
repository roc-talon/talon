import pf.Cmd
import pf.Http
import pf.Env
import pf.Path
import pf.Sleep
import pf.Stderr
import pf.Stdin
import pf.Stdout
import pf.System
import http.Request
import http.Response
import lib.Fx
import lib.Temp
import RealBase
import RealDb
import RealFiles
import RealJobs
import RealLocks

## The real `Fx` on basic-cli (TESTING.md 2.3). It has no Talon logic (TW4): each call is
## one platform effect, or one small child process. L3 tests it with `cli/fxprobe.roc`.
RealFx :: [].{

	## The real `Fx`. `args` are the arguments that `main!` got, as text.
	## It is effectful (slice 002): the real `Fx` can draw a token of the process (`Random.seed_u64!`) for the locks (R-CC12).
	make! : List(Str) => Fx
	make! = |args| {
		token = Temp.hex(RealBase.draw!())
		real_fx(args, token)
	}
}

real_fx : List(Str), Str => Fx
real_fx = |args, token| Fx.{
	args!: || args,
	env_all!: RealBase.env_all!,
	cwd!: cwd!,
	tty!: tty!,
	clock!: RealBase.clock!,
	read_files!: RealFiles.read_files!,
	write_atomic!: RealFiles.write_atomic!,
	out!: |text| {
		_ = Stdout.write!(text)
	},
	err!: |text| {
		_ = Stderr.write!(text)
	},
	ask!: ask!,
	list_dirs!: RealFiles.list_dirs!,
	delete!: RealFiles.delete!,
	canonical!: RealFiles.canonical!,
	lock!: |item, mode| RealLocks.take_lock!(token, item, mode),
	unlock!: RealLocks.release_lock!,
	http_get!: http_get!,
	http_get_bytes!: http_get_bytes!,
	http_send!: http_send!,
	http_all!: |batch| http_all!(token, batch),
	sleep!: sleep!,
	programs!: programs!,
	spawn_all!: |batch| RealJobs.run_jobs!(token, batch),
	rename!: rename!,
	make_dirs!: make_dirs!,
	random!: RealBase.draw!,
	probes!: |round| RealJobs.probes!(token, round),
	copy_tree!: RealFiles.copy_tree!,
	platform!: platform!,
	sha256_file!: RealFiles.sha256_file!,
	path_roc!: RealFiles.path_roc!,
	program_name!: program_name!,
	exec!: exec!,
	copy_file!: RealFiles.copy_file!,
	hard_link!: RealFiles.hard_link!,
	tree_info!: RealFiles.tree_info!,
	db_query!: RealDb.query!,
	db_write!: RealDb.write!,
	db_user_version!: RealDb.user_version!,
	exec_in!: exec_in!,
	spawn_detached!: spawn_detached!,
	windows!: windows!,
	draw!: draw!,
}

## Slice 050c, R-ST10: is this machine Windows (basic-cli `System.target!`).
windows! : () => Bool
windows! = || match System.target!().os() {
	Windows(_) => Bool.True
	_ => Bool.False
}

## Slice 294 (CLI R-DA13): one frame on stderr, in one write: the cursor up `up` rows, then each row as `\r<row>ESC[K`, a line end between rows.
draw! : { up : U64, rows : List(Str) } => {}
draw! = |frame| {
	esc = "\u(1b)"
	head = if (frame.up > 0) "${esc}[${frame.up.to_str()}A" else ""
	body = Str.join_with(frame.rows.map(|row| "\r${row}${esc}[K"), "\n")
	_ = Stderr.write!("${head}${body}")
}

## Slice 023, R-HF9: the program name as typed (basic-cli `Env.program_name!`). The empty text when the system does not tell.
program_name! : () => Str
program_name! = || match Env.program_name!() {
	Ok(name) => name.display()
	Err(_) => ""
}

## Slice 023, R-HF6, R-E1: one child with the terminal of the process (basic-cli `Cmd.run!` with inherited stdio). `Exited(code)`, or `Signaled(signal)` (slice 087).
## `Cmd.exec_exit_code!` is not used: it gives an error for a child that a signal ended.
exec! : { argv : List(Str), env : List((Str, Str)) } => Try([Exited(I32), Signaled(I32)], [NotStarted(Str)])
exec! = |run| match run.argv {
	[] => Err(NotStarted("no program"))
	[program, .. as rest] => {
		cmd = RealBase.command(program, rest, run.env).stdin(Inherit).stdout(Inherit).stderr(Inherit)
		match cmd.run!() {
			Ok(out) => match out.status {
				Exited(code) => Ok(Exited(code))
				Signaled(signal) => Ok(Signaled(signal))
			}
			Err(err) => Err(NotStarted(RealBase.run_err(err)))
		}
	}
}

## Slice 057, R-RUN5, R-RUN8, R-RUN9: `exec!` in the directory `cwd` (basic-cli `Cmd.cwd`). The same exit code rule.
exec_in! : { argv : List(Str), env : List((Str, Str)), cwd : Str } => Try([Exited(I32), Signaled(I32)], [NotStarted(Str)])
exec_in! = |run| match run.argv {
	[] => Err(NotStarted("no program"))
	[program, .. as rest] => {
		cmd = RealBase.command(program, rest, run.env).cwd(Path.utf8(run.cwd)).stdin(Inherit).stdout(Inherit).stderr(Inherit)
		match cmd.run!() {
			Ok(out) => match out.status {
				Exited(code) => Ok(Exited(code))
				Signaled(signal) => Ok(Signaled(signal))
			}
			Err(err) => Err(NotStarted(RealBase.run_err(err)))
		}
	}
}

## Slice 051, R-RM5: one child that goes on after `tln` ends. `Cmd.spawn!` of basic-cli ends the child when its handle is released, so the real call needs a launcher (`sh -c` and `&`, `cmd.exe /d /c start "" /b`): see Q-RM1 of the slice file. Unix: `sh` tests the program, then starts it in the background with no stdio, and ends at once (exit 127: the program is missing). Windows: `cmd.exe /d /c start "" /b`.
spawn_detached! : { argv : List(Str), env : List((Str, Str)) } => Try({}, [NotStarted(Str)])
spawn_detached! = |run| match run.argv {
	[] => Err(NotStarted("no program"))
	argv => {
		launcher = match System.target!().os() {
			Windows(_) => ["cmd.exe", "/d", "/c", "start", "", "/b"].concat(argv)
			_ => ["sh", "-c", "command -v \"\$1\" >/dev/null 2>&1 || exit 127; \"\$@\" </dev/null >/dev/null 2>&1 &", "sh"].concat(argv)
		}
		match launcher {
			[program, .. as rest] => {
				cmd = RealBase.command(program, rest, run.env).stdin(Null).stdout(Capture).stderr(Capture)
				match cmd.run!() {
					Ok(out) => match out.status {
						Exited(0) => Ok({})
						Exited(127) => Err(NotStarted("${argv.first() ?? ""}: no such program"))
						other => Err(NotStarted("the launcher ended with ${Str.inspect(other)}"))
					}
					Err(err) => Err(NotStarted(RealBase.run_err(err)))
				}
			}
			[] => Err(NotStarted("no program"))
		}
	}
}

cwd! : () => Str
cwd! = || match Env.cwd!() {
	Ok(path) => path.display()
	Err(_) => ""
}

## R-HF1. Until basic-cli has `isatty`: one child with inherited stdin and stderr. `test -t` gives
## 0 for a terminal. The child writes `<stdin> <stderr>` to the captured stdout, as two exit codes.
## Slice 294, Design R-HF13: the same child then writes the answer of `stty size` with the terminal (`<rows> <columns>`, empty when there is none).
## The width is `COLUMNS` when it is a number above 0, else the columns of `stty size`, else 80. Slice 295 (Design Q702): the height is `LINES` when it is a number
## above 0, else the rows of the same `stty size`, else 24.
## On Windows Talon takes both as a terminal (R-HF1, CLI 4, R-NR1), and the width is `COLUMNS`, else 80, the height `LINES`, else 24.
tty! : () => { stdin : Bool, stderr : Bool, width : U64, height : U64 }
tty! = || {
	env = RealBase.env_all!()
	number = |name| match env.find_first(|(key, _)| key == name) {
		Ok((_, text)) => U64.from_str(text.trim()) ?? 0
		Err(_) => 0
	}
	columns = number("COLUMNS")
	lines = number("LINES")
	pick = |given, stty, default| if (given > 0) given else if (stty > 0) stty else default
	match System.target!().os() {
		Windows(_) => { stdin: Bool.True, stderr: Bool.True, width: pick(columns, 0, 80), height: pick(lines, 0, 24) }
		_ => {
			cmd = RealBase.command("sh", ["-c", "test -t 0; i=$?; test -t 2; echo $i $?; { stty size </dev/tty; } 2>/dev/null"], [])
				.stdin(Inherit)
				.stderr(Inherit)
				.stdout(Capture)
			match cmd.run!() {
				Ok(out) => {
					text_lines = Str.from_utf8_lossy(out.stdout_bytes).trim().split_on("\n")
					first = (text_lines.first() ?? "").trim()
					size = match text_lines.get(1) {
						Ok(line) => match line.trim().split_on(" ") {
							[rows, cols] => { rows: U64.from_str(rows) ?? 0, cols: U64.from_str(cols) ?? 0 }
							_ => { rows: 0, cols: 0 }
						}
						Err(_) => { rows: 0, cols: 0 }
					}
					{ stdin: first.starts_with("0 "), stderr: first.ends_with(" 0"), width: pick(columns, size.cols, 80), height: pick(lines, size.rows, 24) }
				}
				Err(_) => { stdin: Bool.False, stderr: Bool.False, width: pick(columns, 0, 80), height: pick(lines, 0, 24) }
			}
		}
	}
}

ask! : Str => Try(Str, [EndOfInput])
ask! = |prompt| {
	_ = Stderr.write!(prompt)
	match Stdin.line!() {
		Ok(line) => Ok(line)
		Err(_) => Err(EndOfInput)
	}
}

## Slice 261c (R-LV7, TESTING.md 2.3): `http_get!` with the body as bytes (the log tiles). The timeout and the errors are those of `http_get!`.
http_get_bytes! : { url : Str, headers : List((Str, Str)) } => Try({ status : U16, headers : List((Str, Str)), body : List(U8) }, [Timeout, Failed(Str)])
http_get_bytes! = |req| {
	base = Request.from_method(GET).with_uri(req.url).with_timeout(TimeoutMilliseconds(20000))
	request = req.headers.fold(base, |r, (name, value)| r.add_header(name, value))
	match Http.send!(request, {}) {
		Ok(response) => Ok({
			status: Response.status(response),
			headers: Response.headers(response).map(|h| (h.name, h.value)),
			body: Response.body(response),
		})
		Err(InvalidUrl(_)) => Err(Failed("invalid URL"))
		Err(HttpErr(Timeout)) => Err(Timeout)
		Err(HttpErr(NetworkError)) => Err(Failed("network error"))
		Err(HttpErr(BadBody)) => Err(Failed("bad body"))
		Err(HttpErr(Other(bytes))) => Err(Failed(Str.from_utf8_lossy(bytes)))
		Err(HttpErr(other)) => Err(Failed(Str.inspect(other)))
		Err(Interrupted) => Err(Failed("interrupted"))
	}
}

## Slice 003. One GET with a timeout of 20 s (R-CC12). The headers are the pairs of the request. No Talon logic: the pure code of
## `Github` and `Net` decides what the answer means.
http_get! : { url : Str, headers : List((Str, Str)) } => Try({ status : U16, headers : List((Str, Str)), body : Str }, [Timeout, Failed(Str)])
http_get! = |req| {
	base = Request.from_method(GET).with_uri(req.url).with_timeout(TimeoutMilliseconds(20000))
	request = req.headers.fold(base, |r, (name, value)| r.add_header(name, value))
	match Http.send!(request, {}) {
		Ok(response) => match Str.from_utf8(Response.body(response)) {
			Ok(body) => Ok({
				status: Response.status(response),
				headers: Response.headers(response).map(|h| (h.name, h.value)),
				body,
			})
			Err(_) => Err(Failed("bad body"))
		}
		Err(InvalidUrl(_)) => Err(Failed("invalid URL"))
		Err(HttpErr(Timeout)) => Err(Timeout)
		Err(HttpErr(NetworkError)) => Err(Failed("network error"))
		Err(HttpErr(BadBody)) => Err(Failed("bad body"))
		Err(HttpErr(Other(bytes))) => Err(Failed(Str.from_utf8_lossy(bytes)))
		Err(HttpErr(other)) => Err(Failed(Str.inspect(other)))
		Err(Interrupted) => Err(Failed("interrupted"))
	}
}

## Slice 200. One request with a method, a body and a timeout for the whole answer (R-DA9). `Fx` adds no header. An empty `body` is no body.
http_send! : { method : [Get, Post, Put, Delete], url : Str, headers : List((Str, Str)), body : Str, timeout_s : U64 } => Try({ status : U16, headers : List((Str, Str)), body : Str }, [Timeout, Failed(Str)])
http_send! = |req| {
	method = match req.method {
		Get => GET
		Post => POST
		Put => PUT
		Delete => DELETE
	}
	base = Request.from_method(method).with_uri(req.url).with_timeout(TimeoutMilliseconds(req.timeout_s * 1000))
	with_headers = req.headers.fold(base, |r, (name, value)| r.add_header(name, value))
	request = if (req.body.is_empty()) with_headers else with_headers.with_body(req.body.to_utf8())
	match Http.send!(request, {}) {
		Ok(response) => match Str.from_utf8(Response.body(response)) {
			Ok(body) => Ok({
				status: Response.status(response),
				headers: Response.headers(response).map(|h| (h.name, h.value)),
				body,
			})
			Err(_) => Err(Failed("bad body"))
		}
		Err(InvalidUrl(_)) => Err(Failed("invalid URL"))
		Err(HttpErr(Timeout)) => Err(Timeout)
		Err(HttpErr(NetworkError)) => Err(Failed("network error"))
		Err(HttpErr(BadBody)) => Err(Failed("bad body"))
		Err(HttpErr(Other(bytes))) => Err(Failed(Str.from_utf8_lossy(bytes)))
		Err(HttpErr(other)) => Err(Failed(Str.inspect(other)))
		Err(Interrupted) => Err(Failed("interrupted"))
	}
}

HttpRequest : { method : [Get, Post, Put, Delete], url : Str, headers : List((Str, Str)), body : Str, timeout_s : U64 }

HttpAnswer : Try({ status : U16, headers : List((Str, Str)), body : Str }, [Timeout, Failed(Str)])

## Slice 200, R-DA5, R-DA8, R-CC2. At most `limit` `curl` children at the same time (a limit of 0 runs 1), the results in the order of the list.
## A request with `Authorization` or `Talon-Contributor` is not sent: `Failed("credential")`. A body is a file in `tmp_dir`, removed after the batch.
http_all! : Str, { requests : List(HttpRequest), limit : U64, tmp_dir : Str } => List(HttpAnswer)
http_all! = |token, batch| {
	if batch.requests.is_empty() {
		[]
	} else {
		var $made = Bool.False
		var $files = []
		var $jobs = []
		var $slots = []
		for req in batch.requests {
			if has_credential(req.headers) {
				$slots = $slots.append(Err(Failed("credential")))
			} else {
				body_arg = if req.body.is_empty() {
					Ok([])
				} else {
					if !$made {
						_ = Path.create_all!(Path.utf8(batch.tmp_dir))
						$made = Bool.True
					}
					file = "${batch.tmp_dir}/http-${Temp.hex(RealBase.draw!())}"
					$files = $files.append(file)
					match Path.write_bytes!(Path.utf8(file), req.body.to_utf8()) {
						Ok(_) => Ok(["--data-binary", "@${file}"])
						Err(_) => Err(Failed("body file"))
					}
				}
				match body_arg {
					Ok(body_args) => {
						$slots = $slots.append(Ok($jobs.len()))
						$jobs = $jobs.append({ argv: curl_argv(req, body_args), cwd: Err(Inherit) })
					}
					Err(failure) => {
						$slots = $slots.append(Err(failure))
					}
				}
			}
		}
		results = RealJobs.run_jobs!(token, { jobs: $jobs, limit: batch.limit, watch: Err(None) })
		for file in $files {
			_ = Path.delete!(Path.utf8(file))
		}
		$slots.map(
			|slot| match slot {
				Ok(i) => match results.get(i) {
					Ok(result) => curl_answer(result)
					Err(_) => Err(Failed("not run"))
				}
				Err(failure) => Err(failure)
			},
		)
	}
}

has_credential : List((Str, Str)) -> Bool
has_credential = |headers| headers.any(
	|(name, _)| {
		lower = name.with_ascii_lowercased()
		lower == "authorization" or lower == "talon-contributor"
	},
)

curl_argv : HttpRequest, List(Str) -> List(Str)
curl_argv = |req, body_args| {
	method = match req.method {
		Get => "GET"
		Post => "POST"
		Put => "PUT"
		Delete => "DELETE"
	}
	head = ["curl", "--silent", "--show-error", "--include", "--proto", "=https,http", "--max-time", req.timeout_s.to_str(), "--request", method, "-H", "Expect:"]
	with_headers = req.headers.fold(head, |args, (name, value)| args.concat(["-H", "${name}: ${value}"]))
	with_headers.concat(body_args).concat(["--url", req.url])
}

## The answer of a `curl --include` child: the status line and the headers (a `1xx` block is skipped), then the body.
curl_answer : { ended : [Exited(I32), Signaled(I32), NotStarted(Str)], stdout : Str, stderr_last : Str, ms : U64 } -> HttpAnswer
curl_answer = |result| match result.ended {
	NotStarted(text) => Err(Failed(text))
	Signaled(_) => Err(Failed("curl was ended by a signal"))
	Exited(28) => Err(Timeout)
	Exited(0) => match parse_include(result.stdout) {
		Ok(answer) => Ok(answer)
		Err(_) => Err(Failed("bad answer"))
	}
	Exited(code) => Err(Failed("curl exit ${code.to_str()}: ${result.stderr_last}"))
}

parse_include : Str -> Try({ status : U16, headers : List((Str, Str)), body : Str }, [BadAnswer])
parse_include = |text| {
	if !text.starts_with("HTTP/") {
		Err(BadAnswer)
	} else {
		match text.split_first("\r\n\r\n") {
			Ok({ before, after }) => {
				lines = before.split_on("\r\n")
				status = match lines.first() {
					Ok(line) => match line.split_on(" ").get(1) {
						Ok(code) => U16.from_str(code) ?? 0
						Err(_) => 0
					}
					Err(_) => 0
				}
				if status >= 100 and status < 200 {
					parse_include(after)
				} else {
					headers = lines.drop_first(1).keep_oks(
						|line| match line.split_first(":") {
							Ok({ before: name, after: value }) => Ok((name.trim(), value.trim()))
							Err(_) => Err(BadAnswer)
						},
					)
					Ok({ status, headers, body: after })
				}
			}
			Err(_) => Err(BadAnswer)
		}
	}
}

## Slice 200. Waits `ms` milliseconds (basic-cli `Sleep.millis!`).
sleep! : U64 => {}
sleep! = |ms| {
	_ = Sleep.millis!(ms)
}

## Whether each program is on `PATH` (basic-cli `Cmd.check_available!`).
programs! : List(Str) => List(Bool)
programs! = |names| {
	var $found = []
	for name in names {
		$found = $found.append(Cmd.check_available!(name))
	}
	$found
}

## `rename`. `Exists` is `AlreadyExists`, and also "directory not empty" (the system gives it for a directory that is the target).
rename! : { from : Str, to : Str } => Try({}, [NotFound, Exists, Denied, Other(Str)])
rename! = |move| match Path.rename!(Path.utf8(move.from), Path.utf8(move.to)) {
	Ok(_) => Ok({})
	Err(PathErr(AlreadyExists, _)) => Err(Exists)
	Err(PathErr(NotFound, _)) => Err(NotFound)
	Err(PathErr(PermissionDenied, _)) => Err(Denied)
	Err(PathErr(Other(text), _)) => if (text.contains("not empty") or text.contains("exists")) Err(Exists) else Err(Other(text))
	Err(PathErr(other, _)) => Err(Other(Str.inspect(other)))
}

make_dirs! : List(Str) => Try({}, [Denied, Other(Str)])
make_dirs! = |dirs| {
	var $failure = Ok({})
	for dir in dirs {
		if $failure == Ok({}) {
			$failure = match Path.create_all!(Path.utf8(dir)) {
				Ok(_) => Ok({})
				Err(PathErr(PermissionDenied, _)) => Err(Denied)
				Err(PathErr(err, _)) => Err(Other(Str.inspect(err)))
			}
		}
	}
	$failure
}

# R-CV8: the system of this machine, with the names of `Fx`. basic-cli 0.26 runs only on x64 and arm64 of Linux, macOS and Windows, so it never gives `Other`.
platform! : () => { os : [Linux, Macos, Windows, Other(Str)], arch : [X64, Arm64, Other(Str)] }
platform! = || {
	found = System.target!()
	{
		os: match found.os() {
			Linux(_) => Linux
			MacOS(_) => Macos
			Windows(_) => Windows
		},
		arch: match found.arch() {
			X64 => X64
			Arm64 => Arm64
		},
	}
}
