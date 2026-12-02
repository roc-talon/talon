import lib.Alert

AlertTest :: [].{}

# W0 tests of worker/lib/Alert.roc (slice 280, docs/slices/280-email-alert.md, Design Q659 and Q666, Registry R-EM1 to R-EM9). Tests marked (P) check a proposal of the text or of a name (TW24): they change at the review.
# The questions Q280-1 to Q280-9 are decided (Design Q666).

none : Alert.Facts
none = { failing: [], refused: [], dead: [], log_failed: Bool.False, cron_failed: Bool.False, log_lag_ms: 0 }

one_failing : Alert.Facts
one_failing = { ..none, failing: ["101"] }

one_refused : Alert.Facts
one_refused = { ..none, refused: [{ repo: "5", release: "9", reason: "repository-changed" }] }

one_dead : Alert.Facts
one_dead = { ..none, dead: [{ event: "release", action: "published", repo: "5", release: "9" }] }

never : Alert.Last
never = { digest: Never, fault: Never }

hour : U64
hour = 3_600_000

# R-EM1, R-PU37 row 4, Q661, Q659: the limit is 12 and the read of the failing repositories uses it. One statement, `repo_checks` only, the id as text, in `repo` order.
expect {
	q = Alert.failing_sql()
	words = ["FROM repo_checks", "fail_count >= 12", "CAST(repo AS TEXT)", "ORDER BY repo"].all(|w| q.contains(w))
	one = q.split_on(";").len() == 1 and !q.contains("JOIN") and !q.contains("repos ")
	Alert.fail_limit == 12 and words and one
}

# R-EM1 to R-EM6, Q659: no fault, no kind. Each fact of Q659 gives its own kind, in the order of Kind.
expect {
	a = Alert.kinds(none) == []
	b = Alert.kinds(one_failing) == [Failing]
	c = Alert.kinds(one_refused) == [Refused]
	d = Alert.kinds(one_dead) == [Dead]
	e = Alert.kinds({ ..none, log_failed: Bool.True }) == [LogStep]
	f = Alert.kinds({ ..none, cron_failed: Bool.True }) == [Cron]
	g = Alert.kinds({ ..none, log_lag_ms: Alert.behind_ms + 1 }) == [Behind]
	all = Alert.kinds({ failing: ["1"], refused: one_refused.refused, dead: one_dead.dead, log_failed: Bool.True, cron_failed: Bool.True, log_lag_ms: 2 * Alert.behind_ms })
	a and b and c and d and e and f and g and all == [Failing, Refused, Dead, LogStep, Cron, Behind]
}

# R-EM6, Q659: "more than 30 min" is strict. Exactly 30 min is no fault. 0 is no fault.
expect {
	at = Alert.kinds({ ..none, log_lag_ms: 1_800_000 })
	over = Alert.kinds({ ..none, log_lag_ms: 1_800_001 })
	zero = Alert.kinds({ ..none, log_lag_ms: 0 })
	Alert.behind_ms == 1_800_000 and at == [] and zero == [] and over == [Behind]
}

# R-EM7, Q659: no fault, no mail, also when no mail was ever sent.
expect Alert.plan(none, 10 * Alert.day_ms, never) == None

# R-EM7, Q659, Q666: one mail a day at most. The kinds Failing, Refused, Dead are the daily digest. Never sent: Daily. Sent 1 h ago: None. Sent 25 h ago: Daily.
expect {
	now = 100 * Alert.day_ms
	first = Alert.plan(one_failing, now, never) == Daily
	recent = Alert.plan(one_failing, now, { digest: At(now - hour), fault: Never }) == None
	old = Alert.plan(one_failing, now, { digest: At(now - 25 * hour), fault: Never }) == Daily
	refused = Alert.plan(one_refused, now, never) == Daily
	dead = Alert.plan(one_dead, now, never) == Daily
	first and recent and old and refused and dead
}

# R-EM4, R-EM5, R-EM6, R-EM7, Q659: a fault of the log or the cron is mailed at once. The mail of the digest 1 min ago does not stop it. Each of the 3 kinds. Nothing was sent at once before.
expect {
	now = 100 * Alert.day_ms
	last = { digest: At(now - 60_000), fault: Never }
	a = Alert.plan({ ..none, log_failed: Bool.True }, now, last) == Now
	b = Alert.plan({ ..none, cron_failed: Bool.True }, now, last) == Now
	c = Alert.plan({ ..none, log_lag_ms: Alert.behind_ms + 1 }, now, last) == Now
	d = Alert.plan({ ..none, log_failed: Bool.True }, now, never) == Now
	a and b and c and d
}

# R-EM7, Q659: the kinds Failing, Refused, Dead are never mailed at once, also with a fault mail that was never sent.
expect {
	now = 100 * Alert.day_ms
	last = { digest: At(now - 60_000), fault: Never }
	Alert.plan(one_failing, now, last) == None and Alert.plan(one_refused, now, never) != Now and Alert.plan(one_dead, now, never) != Now
}

# R-EM7, Q659, Q666: a log or cron fault together with a daily kind gives one mail, `Now` (one plan, one mail at a time). (Q666: the Now mail lists everything.)
expect {
	now = 100 * Alert.day_ms
	both = { ..one_failing, cron_failed: Bool.True }
	Alert.plan(both, now, never) == Now
}

# R-EM2, R-EM3 (P, TW24) The subject of the daily digest: the prefix, `digest: `, the nonzero parts in the order of Kind. A log or cron fault is listed too.
expect {
	a = Alert.mail(Daily, one_failing).subject == "[talon-registry] digest: failing 1"
	f = { failing: ["1", "2"], refused: one_refused.refused, dead: one_dead.dead, log_failed: Bool.False, cron_failed: Bool.False, log_lag_ms: 0 }
	b = Alert.mail(Daily, f).subject == "[talon-registry] digest: failing 2, refused 1, dead 1"
	c = Alert.mail(Daily, { ..one_dead, cron_failed: Bool.True }).subject == "[talon-registry] digest: dead 1, cron failed"
	a and b and c
}

# (P, TW24) The subject of the mail at once: `fault: `, the parts of the log and the cron. `log behind` shows whole minutes, rounded down (45 min 59 s is 45).
expect {
	a = Alert.mail(Now, { ..none, log_failed: Bool.True }).subject == "[talon-registry] fault: log step failed"
	b = Alert.mail(Now, { ..none, cron_failed: Bool.True }).subject == "[talon-registry] fault: cron failed"
	c = Alert.mail(Now, { ..none, log_lag_ms: 45 * 60_000 + 59_000 }).subject == "[talon-registry] fault: log behind 45 min"
	d = Alert.mail(Now, { ..one_refused, log_failed: Bool.True, log_lag_ms: 3_600_000 }).subject == "[talon-registry] fault: refused 1, log step failed, log behind 60 min"
	a and b and c and d
}

# (P, TW24) The body of a mail: one block for each kind in the order of Kind, and a final newline. A repository is its id, never a name (R-PU32). R-PU45: the reason of a refusal is the problem type.
expect {
	f = { failing: ["101", "102"], refused: one_refused.refused, dead: one_dead.dead, log_failed: Bool.True, cron_failed: Bool.True, log_lag_ms: 45 * 60_000 }
	want = "failing repos (12 or more failures in a row): 2\n  repo 101\n  repo 102\nrefused index jobs: 1\n  repo 5 release 9: repository-changed\ndead index jobs: 1\n  repo 5 release 9 release published\nlog step failed\ncron run failed\nlog checkpoint behind: 45 min\n"
	Alert.mail(Now, f).body == want and Alert.mail(Daily, f).body == want
}

# (Q666) A kind lists at most max_items items (20), then `  and N more`. 25 failing repositories: 20 lines and `  and 5 more`. The header still counts 25.
expect {
	ids = List.repeat("7", 25)
	body = Alert.mail(Daily, { ..none, failing: ids }).body
	lines = body.split_on("\n")
	Alert.max_items == 20 and body.contains("failing repos (12 or more failures in a row): 25\n") and body.contains("  repo 7\n") and body.contains("  and 5 more\n") and lines.len() == 23
}

# R-EM8, Q659, Q666 (the address is a setting): a missing setting, an empty text or a text with no `@` gives no address, so no mail. A text is trimmed. (P: the shape check.)
expect {
	missing = Alert.target(Err(MissingEnv("ALERT_TO"))) == Err(Off)
	empty = Alert.target(Ok("")) == Err(Off) and Alert.target(Ok("  \n")) == Err(Off)
	shape = Alert.target(Ok("ops-example.org")) == Err(Off)
	good = Alert.target(Ok(" ops@example.org\n")) == Ok("ops@example.org")
	missing and empty and shape and good
}

# (Q666) The stamps after a send. A failed send changes nothing, so the next run tries again. A Daily that went out sets digest. A Now that went out sets both. The plan None changes nothing.
expect {
	last = { digest: At(5), fault: At(7) }
	failed = Alert.after_send(last, Daily, 100, Bool.False) == last and Alert.after_send(last, Now, 100, Bool.False) == last
	daily = Alert.after_send(last, Daily, 100, Bool.True) == { digest: At(100), fault: At(7) }
	now = Alert.after_send(last, Now, 100, Bool.True) == { digest: At(100), fault: At(100) }
	none_plan = Alert.after_send(last, None, 100, Bool.True) == last
	failed and daily and now and none_plan
}

# R-EM7, Q666: the gate is open at 24 h or more (rolling): exactly 24 h is enough, 1 ms less is not. The same for the gate of the mail at once.
expect {
	now = 100 * Alert.day_ms
	edge = Alert.plan(one_failing, now, { digest: At(now - Alert.day_ms), fault: Never }) == Daily
	short = Alert.plan(one_failing, now, { digest: At(now - Alert.day_ms + 1), fault: Never }) == None
	lf = { ..none, log_failed: Bool.True }
	now_edge = Alert.plan(lf, now, { digest: At(now - Alert.day_ms), fault: At(now - Alert.day_ms) }) == Now
	now_short = Alert.plan(lf, now, { digest: At(now - Alert.day_ms + 1), fault: At(now - Alert.day_ms + 1) }) == None
	edge and short and now_edge and now_short
}

# R-EM7, Q666: a fault that stays is mailed again only after 24 h. A mail at once 1 h ago (it set both stamps): no new mail. 25 h ago: Now again. Fault mail 25 h ago and digest 1 h ago: the gate of the fault is open, so Now.
expect {
	now = 100 * Alert.day_ms
	lf = { ..none, cron_failed: Bool.True }
	recent = Alert.plan(lf, now, { digest: At(now - hour), fault: At(now - hour) }) == None
	old = Alert.plan(lf, now, { digest: At(now - 25 * hour), fault: At(now - 25 * hour) }) == Now
	mixed = Alert.plan(lf, now, { digest: At(now - hour), fault: At(now - 25 * hour) }) == Now
	recent and old and mixed
}

# R-EM7, Q666: a digest of a fault that is not at once, with the mail at once 1 h ago and the digest 25 h ago, goes as Daily (the stamps are separate).
expect {
	now = 100 * Alert.day_ms
	Alert.plan(one_refused, now, { digest: At(now - 25 * hour), fault: At(now - hour) }) == Daily
}

# R-EM2, R-EM3, Q666: `faults_sql` is ONE read of `faults`: kind, key, detail, in the order of kind and key.
expect {
	q = Alert.faults_sql()
	["FROM faults", "kind", "key", "detail", "ORDER BY kind, key"].all(|w| q.contains(w)) and q.split_on(";").len() == 1 and !q.contains("WHERE")
}

# R-EM2 to R-EM5, Q666: `facts` from the rows. A `refused` row has the ids in its key and the reason in its detail. A `dead` row has the ids in its key and `<event> <action>` in its detail. A `log` row is log_failed, a `cron` row
# is cron_failed. The order of the rows stays. Another kind is dropped. The ids of `failing_sql` and the lag are copied. (P: the names of the kinds and the shapes of key and detail.)
expect {
	rows = [
		{ kind: "cron", key: "0 3 * * *", detail: "x" },
		{ kind: "dead", key: "100/9001", detail: "release published" },
		{ kind: "dead", key: "100/9002", detail: "release edited" },
		{ kind: "log", key: "step", detail: "bad key" },
		{ kind: "refused", key: "5/9", detail: "repository-changed" },
		{ kind: "other", key: "k", detail: "d" },
	]
	f = Alert.facts(rows, ["101", "102"], 1234)
	a = f.failing == ["101", "102"] and f.log_lag_ms == 1234
	b = f.refused == [{ repo: "5", release: "9", reason: "repository-changed" }]
	c = f.dead == [{ event: "release", action: "published", repo: "100", release: "9001" }, { event: "release", action: "edited", repo: "100", release: "9002" }]
	d = f.log_failed and f.cron_failed
	e = Alert.facts([], [], 0) == none
	a and b and c and d and e
}

# R-EM6, Q666: the lag of the log. No leaf above the checkpoint: 0. A leaf of 45 min ago: 45 min. A leaf time after the clock: 0.
expect {
	now = 1_767_225_600_000
	none_leaf = Alert.lag_ms(now, Err(NoLeaf)) == 0
	old = Alert.lag_ms(now, Ok(1_767_225_600_000 - 2_700_000)) == 2_700_000
	future = Alert.lag_ms(now, Ok(1_767_225_600_001)) == 0
	none_leaf and old and future
}

# R-EM2, R-EM3, Q666: `record_sql` is ONE upsert on (kind, key): a new row has first_at = last_at = ?3 and count 1; a row that is there keeps first_at, sets last_at and detail, adds 1 to count.
expect {
	q = Alert.record_sql()
	ins = ["INSERT INTO faults", "kind", "key", "first_at", "last_at", "count", "detail", "?1", "?2", "?3", "?4"].all(|w| q.contains(w))
	upd = ["ON CONFLICT (kind, key) DO UPDATE SET", "last_at = excluded.last_at", "detail = excluded.detail", "count = faults.count + 1"].all(|w| q.contains(w))
	keeps = match q.split_on("DO UPDATE SET") {
		[_, after] => !after.contains("first_at")
		_ => Bool.False
	}
	ins and upd and keeps and q.split_on(";").len() == 1 and !q.contains("OR REPLACE")
}

# R-EM4, R-EM5, Q666: a log or cron job that ran ok clears its kind: ONE DELETE with ?1 the kind and no other condition.
expect {
	q = Alert.resolve_sql()
	["DELETE FROM faults", "kind = ?1"].all(|w| q.contains(w)) and q.split_on(";").len() == 1 and !q.contains("?2") and !q.contains("last_at")
}

# R-EM2, R-EM3, Q666: after a sent mail only `refused` and `dead` rows clear, and only those that the read saw (last_at at or below ?1). A row of `log` or `cron` stays.
expect {
	q = Alert.clear_sql()
	["DELETE FROM faults", "'refused'", "'dead'", "last_at <= ?1"].all(|w| q.contains(w)) and !q.contains("'log'") and !q.contains("'cron'") and q.split_on(";").len() == 1
}

# R-EM7, Q666: the stamps. `stamps_sql` reads `alert_sent`. `last` maps the channels, a missing channel is Never, another channel is dropped. `stamp_sql` is ONE upsert on `channel`.
expect {
	r = Alert.stamps_sql()
	rd = r.contains("FROM alert_sent") and r.contains("channel") and r.contains("at") and r.split_on(";").len() == 1
	both = Alert.last([{ channel: "fault", at: 7 }, { channel: "digest", at: 5 }, { channel: "x", at: 9 }]) == { digest: At(5), fault: At(7) }
	one = Alert.last([{ channel: "digest", at: 5 }]) == { digest: At(5), fault: Never }
	empty = Alert.last([]) == never
	w = Alert.stamp_sql()
	wr = ["INSERT INTO alert_sent", "channel", "?1", "?2", "ON CONFLICT (channel) DO UPDATE SET", "at = excluded.at"].all(|x| w.contains(x)) and w.split_on(";").len() == 1
	rd and both and one and empty and wr
}

# R-EM5, Q666: an ok run of one cron job clears its own row only: ONE DELETE by kind (?1) AND key (?2, the cron expression). It is not `resolve_sql` (all rows of a kind), so an ok daily run keeps a fault of the reconcile.
expect {
	q = Alert.resolve_key_sql()
	["DELETE FROM faults", "kind = ?1", "key = ?2"].all(|w| q.contains(w)) and q.split_on(";").len() == 1 and !q.contains("?3") and !q.contains("last_at") and q != Alert.resolve_sql()
}
