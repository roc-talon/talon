import pf.Duration
import pf.Path
import pf.Sqlite
import pf.Sqlite.Decoder
import lib.Db
import lib.Help
import lib.Text

## The `compat.db` calls of the real `Fx` on basic-cli `Sqlite` (slice 030, R-CC8, R-TF1 to R-TF3). The SQL is here, the decisions are in `Db` and `Facts` (TW4).
## The docs of `Fx.db_query!` and `Fx.db_write!` have the steps. The spike `research/compat-db/RESULTS.md` has what `Sqlite` can do:
## basic-cli 0.26 gives one connection for each `Sqlite.open!`. Each `query!` and `write!` opens one connection and uses it for all of its statements,
## so the busy timeout (an open option) and a transaction of several statements hold; a statement with many `VALUES` rows is one write.
RealDb :: [].{

	query! : Db.Open, Db.Query => Try(Db.Answer, Db.Err)
	query! = |open, query| {
		if query_is_empty(query) {
			Ok(empty_answer(query))
		} else {
			match Path.exists!(Path.utf8(open.path)) {
				Ok(Bool.True) => match open_db!(open) {
					Err(err) => Err(err)
					Ok(db) => read_rows!(db, open, query)
				}
				Ok(Bool.False) => Ok(empty_answer(query))
				Err(PathErr(err, _)) => Err(Failed(Str.inspect(err)))
			}
		}
	}

	write! : Db.Open, Db.Write => Try({}, Db.Err)
	write! = |open, write| {
		if write_is_empty(write) {
			Ok({})
		} else {
			match nothing_to_clear!(open, write) {
				Err(err) => Err(err)
				Ok(Bool.True) => Ok({})
				Ok(Bool.False) => match make_parent!(open.path) {
					Err(err) => Err(err)
					Ok(_) => match open_db!(open) {
						Err(err) => Err(err)
						Ok(db) => match start!(db, open) {
							Err(err) => Err(err)
							Ok(version) => {
								made = if (version == 0) create!(db, open) else Ok({})
								match made {
									Err(err) => Err(err)
									Ok(_) => insert!(db, write)
								}
							}
						}
					}
				}
			}
		}
	}

	## Slice 287, R-IS6 (Design Q688 C3): `Fx.db_user_version!`. A missing file is `Ok(0)` and no file is made. Else one read-only connection reads `PRAGMA user_version` and nothing else (no WAL switch).
	## The connection is `ReadOnly` and opens the URI `file:<path>?immutable=1`: a read-only connection to a WAL-mode file makes the `-wal` and `-shm` files and leaves them after the close
	## (the L3 case `setup/sc9-check-real-db`, part 3); `immutable` makes SQLite read the file with no lock and no `-shm` file.
	user_version! : Str => Try(U64, Db.Err)
	user_version! = |path| match Path.exists!(Path.utf8(path)) {
		Ok(Bool.False) => Ok(0)
		Err(PathErr(err, _)) => Err(Failed(Str.inspect(err)))
		Ok(Bool.True) => match Sqlite.open!(Path.utf8(immutable_uri(path)), { busy_timeout: Duration.millis(Db.busy_ms), mode: ReadOnly }) {
			Err(err) => Err(err_of(err))
			Ok(db) => match db.query_one!(sql("PRAGMA user_version", []), Decoder.i64("user_version")) {
				Err(err) => Err(err_of(err))
				Ok(found) => Ok(I64.to_u64_try(found) ?? 0)
			}
		}
	}
}

# The SQLite URI of a file that is read with no lock and no `-wal` or `-shm` file (`immutable=1`). `%`, `?` and `#` of the path are escaped. A Windows path (`C:\x`) gets `/` separators and the form `file:///C:/x`.
immutable_uri : Str -> Str
immutable_uri = |path| {
	escaped = path.replace_each("%", "%25").replace_each("?", "%3f").replace_each("#", "%23").replace_each("\\", "/")
	prefix = if (escaped.starts_with("/")) "file://" else "file:///"
	"${prefix}${escaped}?immutable=1"
}

# R-SH4, R-TF7: `ClearQueue` and `Unqueue` for a file that does not exist make no file (nothing is queued).
nothing_to_clear! : Db.Open, Db.Write => Try(Bool, Db.Err)
nothing_to_clear! = |open, write| match write {
	ClearQueue => file_missing!(open)
	Unqueue(_) => file_missing!(open)
	_ => Ok(Bool.False)
}

file_missing! : Db.Open => Try(Bool, Db.Err)
file_missing! = |open| match Path.exists!(Path.utf8(open.path)) {
	Ok(found) => Ok(!found)
	Err(PathErr(err, _)) => Err(Failed(Str.inspect(err)))
}

query_is_empty : Db.Query -> Bool
query_is_empty = |query| match query {
	Facts(keys) => keys.is_empty()
	FactsOf(_) => Bool.False
	Pinned(keys) => keys.is_empty()
	QueueCount => Bool.False
	QueueRows => Bool.False
	Smoke(keys) => keys.is_empty()
}

write_is_empty : Db.Write -> Bool
write_is_empty = |write| match write {
	Facts({ rows, existing: _ }) => rows.is_empty()
	Pinned(rows) => rows.is_empty()
	ClearQueue => Bool.False
	Queue({ rows, cap: _ }) => rows.is_empty()
	Unqueue(seqs) => seqs.is_empty()
	Smoke(rows) => rows.is_empty()
}

empty_answer : Db.Query -> Db.Answer
empty_answer = |query| match query {
	Facts(_) => Facts([])
	FactsOf(_) => Facts([])
	Pinned(_) => Pinned([])
	QueueCount => QueueCount(0)
	QueueRows => QueueRows([])
	Smoke(_) => Smoke([])
}

# R-CC8: `Busy` and `Locked` are a lock that stayed held. Any other error is a failure with its text.
err_of = |err| match err {
	SqliteErr(found) => sqlite_err(found)
	other => Failed(Str.inspect(other))
}

sqlite_err : Sqlite.Err -> Db.Err
sqlite_err = |err| match err {
	Failed({ code: Busy, extended_code: _, message: _ }) => Busy
	Failed({ code: Locked, extended_code: _, message: _ }) => Busy
	Failed({ code, extended_code: _, message }) => Failed("${Str.inspect(code)}: ${message}")
	_ => Failed(err.to_str())
}

# One connection for the whole call. R-CC8: the busy timeout is an option of the connection.
open_db! : Db.Open => Try(Sqlite.Db, Db.Err)
open_db! = |open| match Sqlite.open!(Path.utf8(open.path), { busy_timeout: Duration.millis(open.busy_ms) }) {
	Ok(db) => Ok(db)
	Err(err) => Err(err_of(err))
}

# SQL that the code makes at run time, with the values of its `?` marks in order.
sql : Str, List(Sqlite.Value) -> Sqlite.Query
sql = |text, values| Sqlite.Query.new(text, values)

exec! : Sqlite.Db, Str, List(Sqlite.Value) => Try({}, Db.Err)
exec! = |db, text, values| match db.execute!(sql(text, values)) {
	Ok(_) => Ok({})
	Err(err) => Err(err_of(err))
}

# The dirs of the file (R-CC8: a write makes them). A path with no dir part needs none.
make_parent! : Str => Try({}, Db.Err)
make_parent! = |file| {
	dir = Text.dir_of(file)
	if dir.is_empty() {
		Ok({})
	} else {
		match Path.create_all!(Path.utf8(dir)) {
			Ok(_) => Ok({})
			Err(PathErr(err, _)) => Err(Failed("cannot make ${dir}: ${Str.inspect(err)}"))
		}
	}
}

# The first calls of each file (D4 of the slice, F1 and F2 of the spike): the busy timeout first (`open_db!`), then the version (a newer one stops here, before the WAL switch changes the file header), then WAL.
# A failed WAL switch is no error (R-CC8, D9). The result is the version of the file (0 for a new file).
start! : Sqlite.Db, Db.Open => Try(U64, Db.Err)
start! = |db, open| match db.query_one!(sql("PRAGMA user_version", []), Decoder.i64("user_version")) {
	Err(err) => Err(err_of(err))
	Ok(found) => {
		version = I64.to_u64_try(found) ?? 0
		if version > open.format {
			Err(TooNew(version))
		} else {
			_ = db.query_one!(sql("PRAGMA journal_mode=WAL", []), Decoder.str("journal_mode"))
			Ok(version)
		}
	}
}

read_rows! : Sqlite.Db, Db.Open, Db.Query => Try(Db.Answer, Db.Err)
read_rows! = |db, open, query| match start!(db, open) {
	Err(err) => Err(err)
	Ok(version) => if (version == 0) Ok(empty_answer(query)) else select!(db, query)
}

# R-TF2: the columns are named, never `SELECT *`.
# One query for all keys (R-EF1). The bundled SQLite is 3.49.1 and takes 32766 variables (measured, research/compat-db/RESULTS.md): 10000 fact keys use 30000. No chunks.
select! : Sqlite.Db, Db.Query => Try(Db.Answer, Db.Err)
select! = |db, query| match query {
	Facts(keys) => {
		clause = Str.join_with(keys.map(|_| "(hash = ? AND nightly = ? AND target = ?)"), " OR ")
		values = keys.map(|key| [String(key.hash), String(key.nightly), String(key.target)]).join()
		text = "SELECT hash, nightly, target, outcome, modules, closure FROM facts WHERE ${clause}"
		decoder = pair(Decoder.str("hash"), pair(Decoder.str("nightly"), pair(Decoder.str("target"), pair(Decoder.str("outcome"), pair(Decoder.str("modules"), Decoder.str("closure"))))))
		match db.query_all!(sql(text, values), decoder) {
			Err(err) => Err(err_of(err))
			Ok(rows) => Ok(Facts(rows.keep_oks(fact_of)))
		}
	}
	FactsOf(hash) => {
		text = "SELECT hash, nightly, target, outcome, modules, closure FROM facts WHERE hash = ?"
		decoder = pair(Decoder.str("hash"), pair(Decoder.str("nightly"), pair(Decoder.str("target"), pair(Decoder.str("outcome"), pair(Decoder.str("modules"), Decoder.str("closure"))))))
		match db.query_all!(sql(text, [String(hash)]), decoder) {
			Err(err) => Err(err_of(err))
			Ok(rows) => Ok(Facts(rows.keep_oks(fact_of)))
		}
	}
	Pinned(keys) => {
		clause = Str.join_with(keys.map(|_| "(tag = ? AND target = ?)"), " OR ")
		values = keys.map(|key| [String(key.tag), String(key.target)]).join()
		text = "SELECT tag, target, sha256, source FROM pinned WHERE ${clause}"
		decoder = pair(Decoder.str("tag"), pair(Decoder.str("target"), pair(Decoder.str("sha256"), Decoder.str("source"))))
		match db.query_all!(sql(text, values), decoder) {
			Err(err) => Err(err_of(err))
			Ok(rows) => Ok(Pinned(rows.keep_oks(pinned_of)))
		}
	}
	# Slice 218 (R-SM4, R-TF7): `Smoke(keys)`. A missing table gives no rows and makes none.
	Smoke(keys) => match db.query_one!(sql("SELECT count(*) AS n FROM sqlite_master WHERE type = 'table' AND name = 'smoke'", []), Decoder.i64("n")) {
		Err(err) => Err(err_of(err))
		Ok(0) => Ok(Smoke([]))
		Ok(_) => {
			clause = Str.join_with(keys.map(|_| "(hash = ? AND nightly = ? AND target = ?)"), " OR ")
			values = keys.map(|key| [String(key.hash), String(key.nightly), String(key.target)]).join()
			text = "SELECT hash, nightly, target, outcome FROM smoke WHERE ${clause}"
			decoder = pair(Decoder.str("hash"), pair(Decoder.str("nightly"), pair(Decoder.str("target"), Decoder.str("outcome"))))
			match db.query_all!(sql(text, values), decoder) {
				Err(err) => Err(err_of(err))
				Ok(rows) => Ok(Smoke(rows.keep_oks(smoke_row_of)))
			}
		}
	}
	QueueCount => match db.query_one!(sql("SELECT count(*) AS n FROM sqlite_master WHERE type = 'table' AND name = 'share_queue'", []), Decoder.i64("n")) {
		Err(err) => Err(err_of(err))
		Ok(0) => Ok(QueueCount(0))
		Ok(_) => match db.query_one!(sql("SELECT count(*) AS n FROM share_queue", []), Decoder.i64("n")) {
			Err(err) => Err(err_of(err))
			Ok(count) => Ok(QueueCount(I64.to_u64_try(count) ?? 0))
		}
	}
	QueueRows => match db.query_one!(sql("SELECT count(*) AS n FROM sqlite_master WHERE type = 'table' AND name = 'share_queue'", []), Decoder.i64("n")) {
		Err(err) => Err(err_of(err))
		Ok(0) => Ok(QueueRows([]))
		Ok(_) => {
			text = "SELECT seq, hash, nightly, target, result, talon_version, queued_at FROM share_queue ORDER BY seq"
			decoder = pair(Decoder.i64("seq"), pair(Decoder.str("hash"), pair(Decoder.str("nightly"), pair(Decoder.str("target"), pair(Decoder.str("result"), pair(Decoder.str("talon_version"), Decoder.str("queued_at")))))))
			match db.query_all!(sql(text, []), decoder) {
				Err(err) => Err(err_of(err))
				Ok(rows) => Ok(QueueRows(rows.keep_oks(queue_item_of)))
			}
		}
	}
}

# A row with a result word that this Talon does not know is ignored (as `fact_of`).
queue_item_of : (I64, (Str, (Str, (Str, (Str, (Str, Str)))))) -> Try(Db.QueueItem, [BadWord])
queue_item_of = |(seq, (hash, (nightly, (target, (result_text, (talon_version, queued_at))))))| match Db.outcome_of(result_text) {
	Ok(result) => Ok({ seq: I64.to_u64_try(seq) ?? 0, row: { hash, nightly, target, result, talon_version, queued_at } })
	Err(BadWord) => Err(BadWord)
}

# A row with an outcome word that this Talon does not know is ignored (as `fact_of`).
smoke_row_of : (Str, (Str, (Str, Str))) -> Try(Db.SmokeRow, [BadWord])
smoke_row_of = |(hash, (nightly, (target, outcome_text)))| match Db.outcome_of(outcome_text) {
	Ok(outcome) => Ok({ hash, nightly, target, outcome })
	Err(BadWord) => Err(BadWord)
}

# R-SM4, R-TF7, Q551: the table (made when it is missing), the column of Q680 (an old table), then each row with `ON CONFLICT DO NOTHING` (the first row of a key stays), all in one transaction.
smoke_insert! : Sqlite.Db, List(Db.SmokeRow) => Try({}, Db.Err)
smoke_insert! = |db, rows| {
	make = { text: "CREATE TABLE IF NOT EXISTS smoke (hash TEXT NOT NULL, nightly TEXT NOT NULL, target TEXT NOT NULL, outcome TEXT NOT NULL, talon_version TEXT NOT NULL DEFAULT '', PRIMARY KEY (hash, nightly, target)) WITHOUT ROWID", values: [], alter: Bool.False }
	inserts = rows.map(
		|row| {
			text: "INSERT INTO smoke (hash, nightly, target, outcome, talon_version) VALUES (?, ?, ?, ?, ?) ON CONFLICT DO NOTHING",
			values: [String(row.hash), String(row.nightly), String(row.target), String(Db.outcome_word(row.outcome)), String(Help.version)],
			alter: Bool.False,
		},
	)
	steps_in_transaction!(db, [make].concat(add_columns("smoke", ["talon_version"])).concat(inserts))
}

# R-TF7, Design Q680, Q685: the new columns of an old table, one `ALTER TABLE ... ADD COLUMN` for each, as steps of the transaction of the write. `duplicate column name` (the table has it) is no error.
add_columns : Str, List(Str) -> List({ text : Str, values : List(Sqlite.Value), alter : Bool })
add_columns = |table, columns| columns.map(|column| { text: "ALTER TABLE ${table} ADD COLUMN ${column} TEXT NOT NULL DEFAULT ''", values: [], alter: Bool.True })

# One transaction: the steps in order, then `COMMIT`. A failed step rolls the others back. For a step with `alter`, the error `duplicate column name` is no failure (R-TF7, Design Q685).
steps_in_transaction! : Sqlite.Db, List({ text : Str, values : List(Sqlite.Value), alter : Bool }) => Try({}, Db.Err)
steps_in_transaction! = |db, steps| match exec!(db, "BEGIN IMMEDIATE", []) {
	Err(err) => Err(err)
	Ok(_) => {
		var $failures = []
		for step in steps.append({ text: "COMMIT", values: [], alter: Bool.False }) {
			if $failures.is_empty() {
				match exec!(db, step.text, step.values) {
					Ok(_) => {}
					Err(Failed(text)) if step.alter and text.contains("duplicate column name") => {}
					Err(err) => {
						$failures = [err]
					}
				}
			}
		}
		match $failures {
			[] => Ok({})
			[err, ..] => {
				_ = exec!(db, "ROLLBACK", [])
				Err(err)
			}
		}
	}
}

pair = |first, second| first.map2(second, |a, b| (a, b))

# A row with an outcome word that this Talon does not know is no fact (R-TF2 spirit: the row is ignored).
fact_of : (Str, (Str, (Str, (Str, (Str, Str))))) -> Try(Db.Fact, [BadWord])
fact_of = |(hash, (nightly, (target, (outcome_text, (modules, closure)))))| match Db.outcome_of(outcome_text) {
	Ok(outcome) => Ok({ hash, nightly, target, outcome, modules: Db.modules_of(modules), closure })
	Err(BadWord) => Err(BadWord)
}

pinned_of : (Str, (Str, (Str, Str))) -> Try(Db.Pinned, [BadWord])
pinned_of = |(tag, (target, (sha256, source_text)))| match Db.source_of(source_text) {
	Ok(source) => Ok({ tag, target, sha256, source })
	Err(BadWord) => Err(BadWord)
}

# R-CC8, R-TF1: a new file gets the 2 tables of `Db` and the version in one transaction. A second process that does the same at the same time waits for the lock (`IF NOT EXISTS`: both can run it).
create! : Sqlite.Db, Db.Open => Try({}, Db.Err)
create! = |db, open| {
	match exec!(db, "BEGIN IMMEDIATE", []) {
		Err(err) => Err(err)
		Ok(_) => {
			steps = [
				"CREATE TABLE IF NOT EXISTS facts (hash TEXT NOT NULL, nightly TEXT NOT NULL, target TEXT NOT NULL, outcome TEXT NOT NULL, modules TEXT NOT NULL, closure TEXT NOT NULL, talon_version TEXT NOT NULL DEFAULT '', PRIMARY KEY (hash, nightly, target, closure)) WITHOUT ROWID",
				"CREATE TABLE IF NOT EXISTS pinned (tag TEXT NOT NULL, target TEXT NOT NULL, sha256 TEXT NOT NULL, source TEXT NOT NULL, channel TEXT NOT NULL DEFAULT '', channel_source TEXT NOT NULL DEFAULT '', PRIMARY KEY (tag, target)) WITHOUT ROWID",
				"PRAGMA user_version=${U64.to_str(open.format)}",
				"COMMIT",
			]
			var $failures = []
			for step in steps {
				if $failures.is_empty() {
					match exec!(db, step, []) {
						Ok(_) => {}
						Err(err) => {
							$failures = [err]
						}
					}
				}
			}
			match $failures {
				[] => Ok({})
				[err, ..] => {
					_ = exec!(db, "ROLLBACK", [])
					Err(err)
				}
			}
		}
	}
}

# R-CC8: one `INSERT` with all rows is one transaction. R-TF2: `Replace` is an upsert of the known columns, never a delete and an insert.
insert! : Sqlite.Db, Db.Write => Try({}, Db.Err)
insert! = |db, write| match write {
	# R-TF7, Design Q680, Q685: the column `talon_version` of an old table first, in the same transaction. Each row has the version of this tln, also a replace of an old row.
	Facts({ rows, existing }) => {
		marks = Str.join_with(rows.map(|_| "(?, ?, ?, ?, ?, ?, ?)"), ", ")
		conflict = match existing {
			Replace => "ON CONFLICT(hash, nightly, target, closure) DO UPDATE SET outcome = excluded.outcome, modules = excluded.modules, talon_version = excluded.talon_version"
			Keep => "ON CONFLICT DO NOTHING"
		}
		values = rows.map(fact_values).join()
		insert = { text: "INSERT INTO facts (hash, nightly, target, outcome, modules, closure, talon_version) VALUES ${marks} ${conflict}", values, alter: Bool.False }
		steps_in_transaction!(db, add_columns("facts", ["talon_version"]).append(insert))
	}
	# R-CV6, R-CH13, Design Q685: a build of a user channel writes `channel` and `channel_source`, another row the empty text. The first row of a key stays.
	Pinned(rows) => {
		marks = Str.join_with(rows.map(|_| "(?, ?, ?, ?, ?, ?)"), ", ")
		values = rows.map(pinned_values).join()
		insert = { text: "INSERT INTO pinned (tag, target, sha256, source, channel, channel_source) VALUES ${marks} ON CONFLICT DO NOTHING", values, alter: Bool.False }
		steps_in_transaction!(db, add_columns("pinned", ["channel", "channel_source"]).append(insert))
	}
	# Slice 218 (R-SM4, R-TF7): `CREATE TABLE IF NOT EXISTS smoke`, then the rows.
	Smoke(rows) => smoke_insert!(db, rows)
	Queue({ rows, cap }) => queue_insert!(db, rows, cap)
	Unqueue(seqs) => in_transaction!(
		db,
		[
			"CREATE TABLE IF NOT EXISTS share_queue (seq INTEGER PRIMARY KEY, hash TEXT NOT NULL, nightly TEXT NOT NULL, target TEXT NOT NULL, result TEXT NOT NULL, talon_version TEXT NOT NULL, queued_at TEXT NOT NULL, UNIQUE (hash, nightly, target, talon_version))",
			"DELETE FROM share_queue WHERE seq IN (${Str.join_with(seqs.map(|seq| U64.to_str(seq)), ", ")})",
		],
	)
	ClearQueue => in_transaction!(
		db,
		[
			"CREATE TABLE IF NOT EXISTS share_queue (seq INTEGER PRIMARY KEY, hash TEXT NOT NULL, nightly TEXT NOT NULL, target TEXT NOT NULL, result TEXT NOT NULL, talon_version TEXT NOT NULL, queued_at TEXT NOT NULL, UNIQUE (hash, nightly, target, talon_version))",
			"DELETE FROM share_queue",
		],
	)
}

# R-SH3, R-SH4, R-TF7: the table (made when it is missing), each row with `ON CONFLICT DO NOTHING` (the unique key keeps the first row), then the rows with the smallest `seq` go until `cap` rows stay.
# All in one transaction. `seq` is an `INTEGER PRIMARY KEY`: a new row gets the largest `seq` + 1.
queue_insert! : Sqlite.Db, List(Db.Queued), U64 => Try({}, Db.Err)
queue_insert! = |db, rows, cap| {
	make = "CREATE TABLE IF NOT EXISTS share_queue (seq INTEGER PRIMARY KEY, hash TEXT NOT NULL, nightly TEXT NOT NULL, target TEXT NOT NULL, result TEXT NOT NULL, talon_version TEXT NOT NULL, queued_at TEXT NOT NULL, UNIQUE (hash, nightly, target, talon_version))"
	cap_text = U64.to_str(cap)
	trim = "DELETE FROM share_queue WHERE seq IN (SELECT seq FROM share_queue ORDER BY seq DESC LIMIT -1 OFFSET ${cap_text})"
	match exec!(db, "BEGIN IMMEDIATE", []) {
		Err(err) => Err(err)
		Ok(_) => {
			var $failures = []
			if $failures.is_empty() {
				match exec!(db, make, []) {
					Ok(_) => {}
					Err(err) => {
						$failures = [err]
					}
				}
			}
			for row in rows {
				if $failures.is_empty() {
					values = [String(row.hash), String(row.nightly), String(row.target), String(Db.outcome_word(row.result)), String(row.talon_version), String(row.queued_at)]
					match exec!(db, "INSERT INTO share_queue (hash, nightly, target, result, talon_version, queued_at) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING", values) {
						Ok(_) => {}
						Err(err) => {
							$failures = [err]
						}
					}
				}
			}
			for step in [trim, "COMMIT"] {
				if $failures.is_empty() {
					match exec!(db, step, []) {
						Ok(_) => {}
						Err(err) => {
							$failures = [err]
						}
					}
				}
			}
			match $failures {
				[] => Ok({})
				[err, ..] => {
					_ = exec!(db, "ROLLBACK", [])
					Err(err)
				}
			}
		}
	}
}

# One transaction: the steps in order. A failed step rolls the others back.
in_transaction! : Sqlite.Db, List(Str) => Try({}, Db.Err)
in_transaction! = |db, steps| match exec!(db, "BEGIN IMMEDIATE", []) {
	Err(err) => Err(err)
	Ok(_) => {
		var $failures = []
		for step in steps.append("COMMIT") {
			if $failures.is_empty() {
				match exec!(db, step, []) {
					Ok(_) => {}
					Err(err) => {
						$failures = [err]
					}
				}
			}
		}
		match $failures {
			[] => Ok({})
			[err, ..] => {
				_ = exec!(db, "ROLLBACK", [])
				Err(err)
			}
		}
	}
}

fact_values : Db.Fact -> List(Sqlite.Value)
fact_values = |row| [
	String(row.hash),
	String(row.nightly),
	String(row.target),
	String(Db.outcome_word(row.outcome)),
	String(Db.modules_text(row.modules)),
	String(row.closure),
	String(Help.version),
]

pinned_values : Db.Pinned -> List(Sqlite.Value)
pinned_values = |row| {
	(channel, channel_source) = match row.source {
		GithubChannel(c) => (c.name, c.source)
		_ => ("", "")
	}
	[String(row.tag), String(row.target), String(row.sha256), String(Db.source_word(row.source)), String(channel), String(channel_source)]
}
