import pf.Cmd
import pf.Path
import pf.Sleep
import pf.Utc
import RealBase
import lib.Probe
import RealLocks

## Slice 003, R-DA5, R-HF4, R-CC12: runs the children of the jobs, at most `limit` at the same time, and polls them with `poll!`.
## The poll loop writes the heartbeat of the locks that the process holds, as `lock!` does (R-CC12 point 3).
RealJobs :: [].{

	## Slice 294 (R-DA6, R-DA13): `ms` of a result is the time from the start of the call to the end of the child. With `watch`, the loop calls `tick!` about every 100 ms (5 polls of 20 ms) with the time and the size of each file of `sizes`. Slice 295: the watch carries a state from tick to tick, and the last tick is at the largest `ms` of the results.
	run_jobs! : Str, { jobs : List(Job), limit : U64, watch : Try({ sizes : List(Str), start : s, tick! : s, { ms : U64, sizes : List(U64) } => s }, [None]) } => List(JobResult)
	run_jobs! = |token, batch| {
		started = now_ms!()
		total = batch.jobs.len()
		limit = if (batch.limit == 0) 1 else batch.limit
		var $next = 0
		var $running = no_running
		var $done = no_results
		var $polls = 0
		var $state = match batch.watch {
			Ok(watch) => Ok(watch.start)
			Err(None) => Err(None)
		}
		while $next < total or !$running.is_empty() {
			while $next < total and $running.len() < limit {
				match batch.jobs.get($next) {
					Ok(job) => match start_job!(job) {
						Ok(child) => {
							$running = $running.append({ index: $next, child })
						}
						Err(text) => {
							$done = $done.append(($next, not_started(text, now_ms!().minus_saturated(started))))
						}
					}
					Err(_) => {}
				}
				$next = $next + 1
			}
			var $still = no_running
			for entry in $running {
				match entry.child.poll!() {
					Ok(Finished(out)) => {
						entry.child.close!() |> ignore
						$done = $done.append((entry.index, job_result(out, now_ms!().minus_saturated(started))))
					}
					Ok(_) => {
						$still = $still.append(entry)
					}
					Err(err) => {
						entry.child.close!() |> ignore
						$done = $done.append((entry.index, not_started(Str.inspect(err), now_ms!().minus_saturated(started))))
					}
				}
			}
			$running = $still
			if !$running.is_empty() {
				# 100 polls of 20 ms: the heartbeat of 2 s
				if $polls % 100 == 0 {
					RealLocks.heartbeat!(token)
				}
				# About 10 ticks a second (R-DA13).
				if $polls % 5 == 0 {
					match (batch.watch, $state) {
						(Ok(watch), Ok(state)) => {
							tick! = watch.tick!
							ms = now_ms!().minus_saturated(started)
							var $sizes = []
							for path in watch.sizes {
								$sizes = $sizes.append(file_size!(path))
							}
							$state = Ok(tick!(state, { ms, sizes: $sizes }))
						}
						_ => {}
					}
				}
				_ = Sleep.millis!(20)
				$polls = $polls + 1
			}
		}
		finished = $done
		# Slice 295 (R-DA11, R-DA14): a last tick at the largest `ms` of the results, so the command knows from the time of the wait whether a frame was drawn.
		match (batch.watch, $state) {
			(Ok(watch), Ok(state)) => {
				tick! = watch.tick!
				last = finished.fold(0, |top, (_, result)| if (result.ms > top) result.ms else top)
				var $sizes = []
				for path in watch.sizes {
					$sizes = $sizes.append(file_size!(path))
				}
				_ = tick!(state, { ms: last, sizes: $sizes })
			}
			_ => {}
		}
		batch.jobs.map_with_index(
			|_, i| match finished.find_first(|(index, _)| index == i) {
				Ok((_, result)) => result
				Err(_) => not_started("not run", 0)
			},
		)
	}

	## Slice 006. One child process for each probe, the stdin closed, the stdout and the stderr kept as text, a timeout
	## that kills the child (`TimedOut`). The heartbeat of the held locks goes on while the probes run (R-CC12), as in `run_jobs!`.
	## Slice 031 (R-PP6, R-PP7, R-PP5): the probes take slots from a pool of `round.pool` slots. A probe takes `spec.weight` slots (at least 1, at most the pool: a weight above the pool takes the whole pool). The probes start in the order of the list (FIFO): the next probe waits until its slots are free, and no probe behind it starts before it. A probe that hangs keeps its slots until its timeout kills it. The L3 case `fx/pl1-probe-pool` checks it.
	## Slice 294 (R-DA13, R-DA14): with `watch`, the loop calls `tick!` about every 100 ms with `ended: Err(Running)`, and once at the end with the outputs.
	probes! : Str, { pool : U64, specs : List(Probe.Spec), watch : Try({ start : s, tick! : s, { ms : U64, ended : Try(List(Probe.Output), [Running]) } => s }, [None]) } => List(Probe.Output)
	probes! = |token, round| {
		started = now_ms!()
		specs = round.specs
		total = specs.len()
		pool = if (round.pool == 0) 1 else round.pool
		var $next = 0
		var $used = 0
		var $running = no_probing
		var $done = no_outputs
		var $polls = 0
		var $state = match round.watch {
			Ok(watch) => Ok(watch.start)
			Err(None) => Err(None)
		}
		while $next < total or !$running.is_empty() {
			# FIFO: the next probe waits until its slots are free, and none behind it starts before it.
			var $waiting = Bool.False
			while $next < total and !$waiting {
				match specs.get($next) {
					Ok(spec) => {
						need = slots_of(spec, pool)
						if $used + need > pool {
							$waiting = Bool.True
						} else {
							match start_probe!(spec) {
								Ok(child) => {
									$used = $used + need
									$running = $running.append({ index: $next, child, deadline: Utc.now!().to_nanos_since_epoch() + spec.timeout.to_i128() * 1_000_000_000, need })
								}
								Err(text) => {
									$done = $done.append(($next, { ended: NotStarted(text), stdout: "", stderr: "" }))
								}
							}
							$next = $next + 1
						}
					}
					Err(_) => {
						$next = total
					}
				}
			}
			var $still = no_probing
			now = Utc.now!().to_nanos_since_epoch()
			for entry in $running {
				match entry.child.poll!() {
					Ok(Finished(out)) => {
						entry.child.close!() |> ignore
						$used = $used - entry.need
						$done = $done.append((entry.index, probe_output(out)))
					}
					Ok(_) => if now >= entry.deadline {
						entry.child.kill!() |> ignore
						entry.child.close!() |> ignore
						$used = $used - entry.need
						$done = $done.append((entry.index, { ended: TimedOut, stdout: "", stderr: "" }))
					} else {
						$still = $still.append(entry)
					}
					Err(err) => {
						entry.child.close!() |> ignore
						$used = $used - entry.need
						$done = $done.append((entry.index, { ended: NotStarted(Str.inspect(err)), stdout: "", stderr: "" }))
					}
				}
			}
			$running = $still
			if !$running.is_empty() {
				# 100 polls of 20 ms: the heartbeat of 2 s
				if $polls % 100 == 0 {
					RealLocks.heartbeat!(token)
				}
				if $polls % 5 == 0 {
					match (round.watch, $state) {
						(Ok(watch), Ok(state)) => {
							tick! = watch.tick!
							$state = Ok(tick!(state, { ms: now_ms!().minus_saturated(started), ended: Err(Running) }))
						}
						_ => {}
					}
				}
				_ = Sleep.millis!(20)
				$polls = $polls + 1
			}
		}
		finished = $done
		outputs = specs.map_with_index(
			|_, i| match finished.find_first(|(index, _)| index == i) {
				Ok((_, output)) => output
				Err(_) => { ended: NotStarted("not run"), stdout: "", stderr: "" }
			},
		)
		match (round.watch, $state) {
			(Ok(watch), Ok(state)) => {
				tick! = watch.tick!
				_ = tick!(state, { ms: now_ms!().minus_saturated(started), ended: Ok(outputs) })
			}
			_ => {}
		}
		outputs
	}
}

JobResult : { ended : [Exited(I32), Signaled(I32), NotStarted(Str)], stdout : Str, stderr_last : Str, ms : U64 }

Job : { argv : List(Str), cwd : Try(Str, [Inherit]) }

Running : { index : U64, child : Cmd.Child }

no_running : List(Running)
no_running = []

no_results : List((U64, JobResult))
no_results = []

ignore : Try(a, b) -> {}
ignore = |_| {}

not_started : Str, U64 -> JobResult
not_started = |text, ms| { ended: NotStarted(text), stdout: "", stderr_last: "", ms }

# Slice 294: the time in ms since the epoch (a difference of two calls is the time of a wait).
now_ms! : () => U64
now_ms! = || (Utc.now!().to_nanos_since_epoch() // 1_000_000).to_u64_wrap()

# Slice 294 (R-DA6): the size of the temp file of a download, 0 when it does not exist yet.
file_size! : Str => U64
file_size! = |path| match Path.size_in_bytes!(Path.utf8(path)) {
	Ok(bytes) => bytes
	Err(_) => 0
}

# One child: no stdin, its stdout and stderr are captured.
start_job! : Job => Try(Cmd.Child, Str)
start_job! = |job| match job.argv {
	[] => Err("empty command")
	[program, .. as rest] => {
		base = RealBase.command(program, rest, []).stdin(Null).stdout(Capture).stderr(Capture)
		cmd = match job.cwd {
			Ok(dir) => base.cwd(Path.utf8(dir))
			Err(Inherit) => base
		}
		match cmd.spawn!() {
			Ok(child) => Ok(child)
			Err(err) => Err(RealBase.start_err(err))
		}
	}
}

job_result : Cmd.Output, U64 -> JobResult
job_result = |out, ms| {
	lines = Str.from_utf8_lossy(out.stderr_bytes).split_on("\n").map(|line| line.trim()).keep_if(|line| !line.is_empty())
	{
		ended: match out.status {
			Exited(code) => Exited(code)
			Signaled(code) => Signaled(code)
		},
		stdout: Str.from_utf8_lossy(out.stdout_bytes),
		stderr_last: lines.last() ?? "",
		ms,
	}
}

Probing : { index : U64, child : Cmd.Child, deadline : I128, need : U64 }

# R-PP6, D10: the slots of a probe, at least 1 and at most the pool (a weight above the pool takes the whole pool).
slots_of : Probe.Spec, U64 -> U64
slots_of = |spec, pool| if (spec.weight == 0) 1 else if (spec.weight > pool) pool else spec.weight

no_probing : List(Probing)
no_probing = []

no_outputs : List((U64, Probe.Output))
no_outputs = []

# `roc` on PATH (R-PH6) in the dir of the probe. `manage_tree`: a kill also ends the children of roc (the linker).
start_probe! : Probe.Spec => Try(Cmd.Child, Str)
start_probe! = |spec| {
	cmd = RealBase.command(spec.program, spec.args, spec.env)
		.cwd(Path.utf8(spec.dir))
		.stdin(Null)
		.stdout(Capture)
		.stderr(Capture)
		.manage_tree(Bool.True)
	match cmd.spawn!() {
		Ok(child) => Ok(child)
		Err(err) => Err(RealBase.start_err(err))
	}
}

probe_output : Cmd.Output -> Probe.Output
probe_output = |out| {
	ended: match out.status {
		Exited(code) => Exited(code)
		Signaled(code) => Signaled(code)
	},
	stdout: Str.from_utf8_lossy(out.stdout_bytes),
	stderr: Str.from_utf8_lossy(out.stderr_bytes),
}
