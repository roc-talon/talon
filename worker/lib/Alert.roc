## The decisions of the email alert (Design Q659, Q666, Registry R-EM1 to R-EM9; slice 280, docs/slices/280-email-alert.md). Pure: no `Fx`, no clock, no binding, no address.
## W0: `worker/tests/unit/AlertTest.roc`. The effects (the D1 reads of the facts, the `send_email` binding, the stamps) are a later slice part, with their own tests.
## Every body that is not a constant of the design is a stub until the code agent writes it (TW18).
## Parts marked (P) are proposals of the text or of a name (TW24): the human accepts or changes them at the review. The questions Q280-1 to Q280-9 are decided (Design Q666).
Alert :: [].{

	## R-PU37 row 4, Q661: a repository is a fault from the 12th failure in a row (`repo_checks.fail_count` of 12 or more).
	fail_limit : U64
	fail_limit = 12

	## Q659: the log checkpoint is a fault when it is behind the D1 log for MORE than 30 min (strict).
	behind_ms : U64
	behind_ms = 1_800_000

	## Q659: one mail a day at most. A day is 24 h in ms. Q666: the gate is open when the last mail is 24 h old or more (rolling, exactly 24 h is enough).
	day_ms : U64
	day_ms = 86_400_000

	## (Q666) The most items that a mail lists for one kind. The rest is one line `  and N more`.
	max_items : U64
	max_items = 20

	## The faults of Q659. The order here is the order of the lines of a mail.
	Kind : [Failing, Refused, Dead, LogStep, Cron, Behind]

	## What D1 and the log state say now (Q659 "Faults in the mail"). No name of a repository (R-PU32): ids as text (a 64-bit id travels as text).
	## `failing`: the `repo` ids with `fail_count` >= `fail_limit`, in `repo` order. `refused`: the index jobs that the shared flow refused, with the problem `type` (R-PU45 "Refusals").
	## `dead`: the messages of the dead-letter queue (R-PU45). `log_failed`: a log step failed. `cron_failed`: a cron run failed.
	## `log_lag_ms`: the age of the oldest leaf in D1 above the checkpoint size, 0 when the checkpoint has all leaves. The facts come from `repo_checks` (`failing_sql`), the table `faults` (`faults_sql`, `facts`) and the log (`lag_ms`).
	Facts : {
		failing : List(Str),
		refused : List({ repo : Str, release : Str, reason : Str }),
		dead : List({ event : Str, action : Str, repo : Str, release : Str }),
		log_failed : Bool,
		cron_failed : Bool,
		log_lag_ms : U64,
	}

	## The time of a mail that was sent, in ms. Q666: the table `alert_sent` (`stamps_sql`, `last`, `stamp_sql`).
	Stamp : [Never, At(U64)]

	## (Q666) The last mail of each channel. `digest`: the last mail of the daily kind. `fault`: the last mail at once.
	Last : { digest : Stamp, fault : Stamp }

	## Q659: `None` no mail. `Daily` the digest, at most one a day. `Now` one mail at once, for a fault of the log or the cron.
	Plan : [None, Daily, Now]

	## R-PU37 row 4, Q659: ONE read of the failing repositories. No parameter. Column `repo` as text (`CAST(repo AS TEXT)`). Order by `repo`. It reads `repo_checks` only (no `repos` name, R-PU32).
	failing_sql : () -> Str
	failing_sql = || "SELECT CAST(repo AS TEXT) AS repo FROM repo_checks WHERE fail_count >= 12 ORDER BY repo"

	## Q659: the faults that `facts` shows, in the order of `Kind`. `Behind` only when `log_lag_ms` is more than `behind_ms`.
	kinds : Alert.Facts -> List(Alert.Kind)
	kinds = |f| {
		pairs = [
			(Failing, !f.failing.is_empty()),
			(Refused, !f.refused.is_empty()),
			(Dead, !f.dead.is_empty()),
			(LogStep, f.log_failed),
			(Cron, f.cron_failed),
			(Behind, f.log_lag_ms > behind_ms),
		]
		pairs.keep_if(|p| p.1).map(|p| p.0)
	}

	## Q659, Q666 (the rule and the gates: a gate is open when the stamp is `Never` or 24 h old or more): `Now` when a log or cron fault (`LogStep`, `Cron`, `Behind`) is there and the gate of `last.fault` is open, whatever `last.digest` says.
	## Else `Daily` when any fault is there and the gate of `last.digest` is open. Else `None`. No fault: `None`. A fault of the kinds `Failing`, `Refused`, `Dead` alone is never `Now`.
	plan : Alert.Facts, U64, Alert.Last -> Alert.Plan
	plan = |f, now, sent| {
		ks = Alert.kinds(f)
		open = |stamp| match stamp {
			Never => Bool.True
			At(t) => now >= t and now - t >= day_ms
		}
		urgent = ks.contains(LogStep) or ks.contains(Cron) or ks.contains(Behind)
		if ks.is_empty() {
			None
		} else if urgent and open(sent.fault) {
			Now
		} else if open(sent.digest) {
			Daily
		} else {
			None
		}
	}

	## (P, TW24) The text of the mail for a plan that is not `None`. The subject is `[talon-registry] ` and `digest: ` or `fault: ` and the short part of each kind in the order of `Kind`, joined with `, `:
	## `failing N`, `refused N`, `dead N`, `log step failed`, `cron failed`, `log behind M min` (M = `log_lag_ms` / 60000, rounded down). Both plans list every fault that `kinds` gives.
	## The body has the lines of each kind in the same order, and ends with a newline. The shapes are in the slice file section 4.
	mail : Alert.Plan, Alert.Facts -> { subject : Str, body : Str }
	mail = |how, f| {
		ks = Alert.kinds(f)
		head = if (how == Now) "[talon-registry] fault: " else "[talon-registry] digest: "
		part = |k| match k {
			Failing => "failing ${f.failing.len().to_str()}"
			Refused => "refused ${f.refused.len().to_str()}"
			Dead => "dead ${f.dead.len().to_str()}"
			LogStep => "log step failed"
			Cron => "cron failed"
			Behind => "log behind ${(f.log_lag_ms // 60_000).to_str()} min"
		}
		block = |k| match k {
			Failing => capped("failing repos (12 or more failures in a row): ${f.failing.len().to_str()}", f.failing.map(|r| "  repo ${r}"))
			Refused => capped("refused index jobs: ${f.refused.len().to_str()}", f.refused.map(|r| "  repo ${r.repo} release ${r.release}: ${r.reason}"))
			Dead => capped("dead index jobs: ${f.dead.len().to_str()}", f.dead.map(|d| "  repo ${d.repo} release ${d.release} ${d.event} ${d.action}"))
			LogStep => "log step failed\n"
			Cron => "cron run failed\n"
			Behind => "log checkpoint behind: ${(f.log_lag_ms // 60_000).to_str()} min\n"
		}
		{ subject: head.concat(Str.join_with(ks.map(part), ", ")), body: Str.join_with(ks.map(block), "") }
	}

	## R-EM9: the header, at most `max_items` lines, then `  and N more`. Each line ends with a newline.
	capped : Str, List(Str) -> Str
	capped = |header, lines| {
		shown = lines.take_first(max_items)
		more = if (lines.len() > max_items) "  and ${(lines.len() - max_items).to_str()} more\n" else ""
		"${header}\n${Str.join_with(shown.map(|l| "${l}\n"), "")}${more}"
	}

	## Q659 (the address is a Worker setting, never in the repository): the address from the setting. A missing setting, an empty text or a text with no `@` is `Err(Off)`: no mail is sent.
	## The text is trimmed. (P: the shape check.)
	target : Try(Str, _) -> Try(Str, [Off])
	target = |setting| match setting {
		Ok(text) => {
			t = text.trim()
			if (t.contains("@")) Ok(t) else Err(Off)
		}
		Err(_) => Err(Off)
	}

	## (Q666) The stamps after a send. A failed send changes nothing (the next run tries again). `Daily` that went out sets `digest`. `Now` that went out sets `fault` and `digest` (its mail lists everything).
	after_send : Alert.Last, Alert.Plan, U64, Bool -> Alert.Last
	after_send = |prev, how, now, ok| if ok {
		match how {
			None => prev
			Daily => { ..prev, digest: At(now) }
			Now => { digest: At(now), fault: At(now) }
		}
	} else {
		prev
	}

	## One row of the table `faults` (Q666): `kind` is `refused`, `dead`, `log` or `cron` (P: the names). `key` and `detail` (P: the shapes): `refused`: key `<repo id>/<release id>` (GitHub ids as text), detail the problem
	## type (R-PU45 "Refusals"). `dead`: key `<repo id>/<release id>`, detail `<event> <action>`. `log`: key `step`. `cron`: key the cron expression of the failed run. A key that has no `/` gives empty ids.
	Row : { kind : Str, key : Str, detail : Str }

	## Q666: ONE read of the table `faults`: the columns `kind`, `key`, `detail` of all rows, `ORDER BY kind, key`. No parameter.
	faults_sql : () -> Str
	faults_sql = || "SELECT kind, key, detail FROM faults ORDER BY kind, key"

	## Q666: the facts from the rows of `faults` (in the order of the read), the ids of `failing_sql` and the lag of the log (`lag_ms`). A `refused` row is `{ repo, release, reason }`, a `dead` row is
	## `{ event, action, repo, release }`. Any `log` row is `log_failed`, any `cron` row is `cron_failed`. A row of another kind is dropped.
	facts : List(Alert.Row), List(Str), U64 -> Alert.Facts
	facts = |rows, failing, lag| {
		of = |k| rows.keep_if(|r| r.kind == k)
		ids = |key| match key.split_on("/") {
			[a, b] => (a, b)
			_ => ("", "")
		}
		words = |detail| match detail.split_on(" ") {
			[a, b] => (a, b)
			_ => (detail, "")
		}
		{
			failing,
			refused: of("refused").map(|r| { repo: ids(r.key).0, release: ids(r.key).1, reason: r.detail }),
			dead: of("dead").map(|r| { event: words(r.detail).0, action: words(r.detail).1, repo: ids(r.key).0, release: ids(r.key).1 }),
			log_failed: !of("log").is_empty(),
			cron_failed: !of("cron").is_empty(),
			log_lag_ms: lag,
		}
	}

	## Q666, R-EM6: the age of the oldest leaf in D1 above the checkpoint size, from the clock and the `time` of that leaf (ms). `Err` (no such leaf, the checkpoint has all leaves): 0. A leaf time after the clock: 0.
	lag_ms : U64, Try(I64, _) -> U64
	lag_ms = |now, leaf| match leaf {
		Ok(t) if t >= 0 and t.to_u64_wrap() <= now => now - t.to_u64_wrap()
		_ => 0
	}

	## Q666: record a fault. Parameters ?1 kind, ?2 key, ?3 now, ?4 detail. ONE upsert on `(kind, key)`: a new row has `first_at` = `last_at` = ?3 and `count` 1. A row that is there keeps `first_at`,
	## sets `last_at` to ?3 and `detail` to ?4, and adds 1 to `count`.
	record_sql : () -> Str
	record_sql = || "INSERT INTO faults (kind, key, first_at, last_at, count, detail) VALUES (?1, ?2, ?3, ?3, 1, ?4) ON CONFLICT (kind, key) DO UPDATE SET last_at = excluded.last_at, detail = excluded.detail, count = faults.count + 1"

	## Q666: a log or cron job that ran ok clears its fault. Parameter ?1 the kind (`log` or `cron`). ONE `DELETE` of all rows of that kind.
	resolve_sql : () -> Str
	resolve_sql = || "DELETE FROM faults WHERE kind = ?1"

	## R-EM5: an ok run of one cron job clears its own row only. Parameters ?1 kind, ?2 key (the cron expression).
	resolve_key_sql : () -> Str
	resolve_key_sql = || "DELETE FROM faults WHERE kind = ?1 AND key = ?2"

	## Q666: a refused job or a dead message clears after a sent mail reports it. Parameter ?1 the time of the read of the facts (ms). ONE `DELETE` of the rows of the kinds `refused` and `dead` with `last_at` at or
	## below ?1 (a fault that came after the read stays). It never deletes a row of the kind `log` or `cron`.
	clear_sql : () -> Str
	clear_sql = || "DELETE FROM faults WHERE kind IN ('refused', 'dead') AND last_at <= ?1"

	## Q666: ONE read of the table `alert_sent`: the columns `channel`, `at`. No parameter.
	stamps_sql : () -> Str
	stamps_sql = || "SELECT channel, at FROM alert_sent"

	## Q666: the stamps from the rows (`channel` `digest` or `fault`, `at` in ms). A channel with no row is `Never`. A row of another channel is dropped.
	last : List({ channel : Str, at : U64 }) -> Alert.Last
	last = |rows| {
		at = |name| match rows.find_first(|r| r.channel == name) {
			Ok(r) => At(r.at)
			Err(_) => Never
		}
		{ digest: at("digest"), fault: at("fault") }
	}

	## Q666: write one stamp. Parameters ?1 channel, ?2 at. ONE upsert on `channel` (`ON CONFLICT (channel) DO UPDATE`).
	stamp_sql : () -> Str
	stamp_sql = || "INSERT INTO alert_sent (channel, at) VALUES (?1, ?2) ON CONFLICT (channel) DO UPDATE SET at = excluded.at"
}
