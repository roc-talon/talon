## The effects of the email alert (Registry R-EM1 to R-EM9; Design Q666; slice 280, docs/slices/280-email-alert.md). The decisions and the SQL texts are in `lib/Alert.roc` (pure, W0).
## The tests are W2: `worker/tests/cases/alert/`. `main.roc` declares `AlertFx.mail`. `LogWriter.run!` calls `check!` after its step.
import pf.Worker
import pf.D1
import pf.Email
import pf.Env
import pf.Log
import pf.Sql
import pf.Time
import lib.Alert

AlertFx :: [].{

	## R-EM8: the binding `ALERT` (`[[send_email]]` with no destination address). The address is the secret `ALERT_TO`.
	mail : Email
	mail = Email.binding("ALERT")

	db = D1.binding("DB")

	## R-EM8: the sender.
	sender : Str
	sender = "alerts@roc-talon.org"

	## R-EM2 to R-EM5: record a fault. A failed write is a warn line only.
	fault! : Str, Str, Str => {}
	fault! = |kind, key, detail| match db.run!(Alert.record_sql(), (kind, key, Time.now_ms!(), detail)) {
		Ok(_) => {}
		Err(e) => Log.warn!("alert fault write failed", { error: Str.inspect(e) })
	}

	## R-EM4: an ok run of the log job clears the faults of the kind.
	resolve! : Str => {}
	resolve! = |kind| match db.run!(Alert.resolve_sql(), [kind]) {
		Ok(_) => {}
		Err(e) => Log.warn!("alert fault clear failed", { error: Str.inspect(e) })
	}

	## R-EM5: a run of a cron job. `Err` records its fault (key: the cron expression), `Ok` clears its row. The result is not changed.
	guard! : (Worker.Scheduled => Try({}, e)), Worker.Scheduled => Try({}, e)
	guard! = |job!, s| {
		result = job!(s)
		match result {
			Ok(_) => match db.run!(Alert.resolve_key_sql(), ("cron", s.cron())) {
				Ok(_) => {}
				Err(e) => Log.warn!("alert fault clear failed", { error: Str.inspect(e) })
			}
			Err(e) => fault!("cron", s.cron(), Str.inspect(e))
		}
		result
	}

	## R-EM7: the check after the log step. `size`: the size of the checkpoint after the step, `Err` when the step failed (no lag then).
	## At most one mail. A failed read, an off address or a failed send changes no stamp and no row.
	check! : Try(U64, _) => {}
	check! = |size| {
		now = Time.now_ms!()
		# ONE read batch: the failing repositories, the faults, the stamps and the oldest leaf above the checkpoint.
		above : U64
		above = match size {
			Ok(n) => n
			Err(_) => 9_223_372_036_854_775_807
		}
		stmts = [
			Sql.stmt(Alert.failing_sql(), Sql.none),
			Sql.stmt(Alert.faults_sql(), Sql.none),
			Sql.stmt(Alert.stamps_sql(), Sql.none),
			Sql.stmt("SELECT time FROM log WHERE idx > ?1 ORDER BY idx LIMIT 1", [above]),
		]
		match db.batch!(stmts) {
			Ok([a, b, c, d]) => {
				failing : Try(List({ repo : Str }), _)
				failing = a.all()
				rows : Try(List(Alert.Row), _)
				rows = b.all()
				stamps : Try(List({ channel : Str, at : U64 }), _)
				stamps = c.all()
				leaves : Try(List({ time : I64 }), _)
				leaves = d.all()
				match (failing, rows, stamps, leaves) {
					(Ok(f), Ok(r), Ok(st), Ok(l)) => {
						leaf : Try(I64, _)
						leaf = match l {
							[first, ..] => Ok(first.time)
							[] => Err(NoLeaf)
						}
						facts = Alert.facts(r, f.map(|x| x.repo), Alert.lag_ms(now, leaf))
						sent = Alert.last(st)
						how = Alert.plan(facts, now, sent)
						if how != None {
							send!(how, facts, sent, now)
						}
					}
					_ => Log.warn!("alert read failed", {})
				}
			}
			_ => Log.warn!("alert read failed", {})
		}
	}

	send! : Alert.Plan, Alert.Facts, Alert.Last, U64 => {}
	send! = |how, facts, sent, now| {
		setting = Env.secret!("ALERT_TO").map_ok(|s| s.reveal())
		match Alert.target(setting) {
			Err(Off) => Log.warn!("alert off", {})
			Ok(to) => {
				text = Alert.mail(how, facts)
				match AlertFx.mail.send!({ from: sender, to: [to], subject: text.subject, text: text.body }) {
					Err(e) => Log.error!("alert send failed", { error: Str.inspect(e) })
					Ok(_) => {
						after = Alert.after_send(sent, how, now, Bool.True)
						stamp = |channel, was, is| if (was == is) [] else [Sql.stmt(Alert.stamp_sql(), (channel, at_of(is)))]
						stmts = stamp("digest", sent.digest, after.digest).concat(stamp("fault", sent.fault, after.fault)).append(Sql.stmt(Alert.clear_sql(), [now]))
						match db.batch!(stmts) {
							Ok(_) => {}
							Err(e) => Log.error!("alert stamp failed", { error: Str.inspect(e) })
						}
					}
				}
			}
		}
	}

	at_of : Alert.Stamp -> U64
	at_of = |stamp| match stamp {
		At(t) => t
		Never => 0
	}
}
