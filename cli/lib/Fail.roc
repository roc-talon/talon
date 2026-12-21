import records.Closure as Wire
import Kind
import JsonDoc

## A failure that Talon finds: its kind, a message for a person, and optional details for `--json` (R-J5).
## Slice 036b (R-AL5, R-AL6, R-PH13): `again` is `Ok` for a failure of the ladder that is about the tuple (kind `NoTuple`): the oracle loop can try another tuple. `blamed` are the hashes of the releases that the ladder blames (`[]`: the whole tuple),
## `probes` is the number of probes that the command had started when the ladder failed (the ladder fills it). `Err(None)` is any other failure: it ends the command. It is never in `--json`.
Fail := {
	kind : Kind,
	message : Str,
	details : Try(JsonDoc, [NoDetails]),
	again : Try({ blamed : List(Str), probes : U64 }, [None]),
	ran : Try(Fail.Ran, [None]) ?? Err(None),

	## Slice 222 (Design Q542): `Ok(range)` for the refusal of `Consent.range_refused` (no installed compiler in the range of `[toolchain] roc`), so a command can read the range as data. Never in `--json`.
	refused_range : Try(Str, [None]) ?? Err(None),

	## Slice 225 (R-RG9, Design Q601): `Ok(cause)` for a read that gave no answer (or a 5xx) from the built-in default registry: the command can go on in `direct`. Never in `--json`.
	fallback : Try(Str, [None]) ?? Err(None),

	## Slice 225 (R-RG9, Design Q601 item 3): `Ok` for a failure of a run that fell back to `direct`. `Out` puts the note `registry-direct` in `error.details.notes` (`--json`), so each command has it from this one field.
	fell : Try({ registry : Str, cause : Str }, [None]) ?? Err(None),

	## Slice 209b (R-SM6, R-EP7, Design Q557): `Ok` for the drop of a tuple for a `bot` smoke fail of the build key (the release URL `id` of the platform, its `hash`, the compiler `nightly` and the build `target`). The command gives the smoke checks of that platform to the next search (`Matrix.smoke_checks`). Never in `--json`.
	smoke : Try({ id : Str, hash : Str, nightly : Str, target : Str }, [None]) ?? Err(None),

	## Slice 263 (R-IX6, R-DI12, R-FE7): `Ok(url)` for the failure of an offline run for a release archive that is not in `packages/`. The pick skips that candidate. Never in `--json`.
	missing : Try(Str, [None]) ?? Err(None),

	## Slice 226: true for the one failure of the project search that found nothing (no `--file`, no member file, no workspace: `Project.find`). A bundle operand then takes the no-project path. Never in `--json`.
	no_project : Bool ?? Bool.False,

	## Slice 328 (Design Q733, R-DT5): the releases that the registry accepted (an ingest answer 200 or 201) before the failure, as `owner/repo` and version, in the order of the ingests. The read sets it. Never in `--json`.
	ingested : List({ id : Str, version : Str }) ?? [],

	## Slice 328 (Design Q733, R-DT5): `ingested` of a `--dry-run`, which the command sets. `Out.fail` prints the line `dry run: the registry was told about ...` after the error, and `--json` has it in `error.details.notes`.
	told : List({ id : Str, version : Str }) ?? [],
}.{
	is_eq : _

	## Slice 206e4 (R-SH4, R-AP30, Design Q533, Q541): what a run that sent a registry request (a closure query) gives to the end of the command, also when it fails: the share hooks (the index notes, the send of the queue) run after the output and after the failure text.
	## `origin` is the registry, `share` the key of `config.toml`, `offline`, `env` and `now` the facts of the run, `answers` the closure answers of the run (the held move has 2). `headers` are the kind and the target names of the hashes with no `artifacts` row (Design Q450, Q535; `ShareHook.headers_of`, `[]` from `ran_of`). `notes` is true for a command that prints the index notes, `noted` is true when it has printed them already.
	## It is never in `--json` and never changes the exit code. `Err(None)` is a run that sent no request.
	Ran : { origin : Str, share : Try(Bool, [Unset]), offline : Bool, env : List((Str, Str)), now : U64, answers : List(Wire.Answer), notes : Bool, noted : Bool, headers : List({ hash : Str, kind : [Package, Platform, App], names : List(Str) }), built : List(Fail.Built), audit : List(JsonDoc), owners : List(JsonDoc) }

	## Slice 218 (R-SM1, R-SM2, R-SM3, Design Q549): a build of ladder step 3 that the command ran or skipped (R-BS1), for the smoke build after the work. `key` is (platform hash, compiler id, build target). `url` is the URL of the platform of the built tuple (Q549), `text` the header text of the platform that the build read (Q535: no second read). `program` (an installed toolchain, or the `roc` on `PATH`, so the compiler of the key has a program), `env`, `slots` and `timeout` are those of the ladder run.
	Built : { key : { hash : Str, nightly : Str, target : Str }, url : Str, text : Str, program : Str, env : List((Str, Str)), slots : U64, timeout : U64 }

	new : Kind, Str -> Fail
	new = |kind, message| Fail.{ kind, message, details: Err(NoDetails), again: Err(None) }

	## A failure of the ladder that is about the tuple (slice 036b): `Fail.new` of kind `NoTuple`, and `again` with the hashes that the ladder blames.
	of_tuple : Str, List(Str) -> Fail
	of_tuple = |message, blamed| { ..Fail.new(NoTuple, message), again: Ok({ blamed, probes: 0 }) }

	## The ladder tells the command how many probes had started (slice 036b, R-P5): `probes` of `again`. A failure with no `again` stays as it is.
	with_probes : Fail, U64 -> Fail
	with_probes = |fail, probes| match fail.again {
		Ok(again) => { ..fail, again: Ok({ ..again, probes }) }
		Err(None) => fail
	}

	## Slice 337 (R-LY11, Design Q741): the failure with the line `searched` after the message, on a new line. An empty line changes nothing.
	with_searched : Fail, Str -> Fail
	with_searched = |fail, text| if (text.is_empty()) fail else { ..fail, message: "${fail.message}\n${text}" }

	## Slice 337 (R-LY11): the message of a stop with its end `tail` rewritten to `new_tail`, and the line `searched` (if the message has it) kept as the last line. `Err(NoMatch)` when the text before that line does not end with `tail`.
	swap_tail : Fail, Str, Str -> Try(Fail, [NoMatch])
	swap_tail = |fail, tail, new_tail| {
		parts = fail.message.split_on("\n  searched: ")
		body = parts.first() ?? ""
		kept = match parts {
			[_, rest] => "\n  searched: ${rest}"
			_ => ""
		}
		if (body.ends_with(tail)) Ok({ ..fail, message: "${body.drop_suffix(tail)}${new_tail}${kept}" }) else Err(NoMatch)
	}

	## Slice 209b: the failure of a tuple that carries the key of its smoke fail (`smoke`).
	with_smoke : Fail, { id : Str, hash : Str, nightly : Str, target : Str } -> Fail
	with_smoke = |fail, key| { ..fail, smoke: Ok(key) }

	## Slice 225: the failure of a run that fell back (`fell` `Ok`), else the failure as it is.
	with_fell : Fail, Try({ registry : Str, cause : Str }, [None]) -> Fail
	with_fell = |fail, fell| match fell {
		Ok(f) => { ..fail, fell: Ok(f) }
		Err(None) => fail
	}

	## Slice 328: the failure with more accepted ingests before the ones that it has (`ingested`).
	with_ingested : Fail, List({ id : Str, version : Str }) -> Fail
	with_ingested = |fail, before| if (before.is_empty()) fail else { ..fail, ingested: before.concat(fail.ingested) }

	## Slice 328 (R-DT5): the text after a `--dry-run` that sent ingests: `dry run: the registry was told about <owner/repo> <version> (a public release; nothing local changed)`. More releases: the versions of one name
	## after the name, `, ` between them (`acme/limit 2.0.0, 1.0.0 (public releases; nothing local changed)`), in the order of the ingests. A proposal (TW24). No release: `Err(None)`.
	told_text : List({ id : Str, version : Str }) -> Try(Str, [None])
	told_text = |rows| {
		ids = rows.fold([], |seen, r| if (seen.contains(r.id)) seen else seen.append(r.id))
		parts = ids.map(|id| "${id} ${Str.join_with(rows.keep_if(|r| r.id == id).map(|r| r.version), ", ")}")
		match rows {
			[] => Err(None)
			[_] => Ok("dry run: the registry was told about ${Str.join_with(parts, ", ")} (a public release; nothing local changed)")
			_ => Ok("dry run: the registry was told about ${Str.join_with(parts, ", ")} (public releases; nothing local changed)")
		}
	}

	## Slice 231 (R-TF8, Design Q607, Q609): the hint for a value of a known key that a newer tln may know.
	newer_hint : Str
	newer_hint = "A newer tln may know this value. Update tln: tln tool update talon"

	## Slice 231 (R-TF8): the failure with the hint as a second line of the message. The kind stays.
	with_hint : Fail -> Fail
	with_hint = |fail| { ..fail, message: "${fail.message}\n${Fail.newer_hint}" }

	## The last stderr line of a failure: `tln: error[<kind>]: <message>` (R-E4).
	line : Fail -> Str
	line = |fail| "tln: error[${fail.kind.name()}]: ${fail.message}"
}
