import Artifact
import Code
import Nullable
import Release

## The closure query (Registry 4.1, R-AP3, R-AP15 to R-AP17, R-AP29, R-AP32). Pure.
## Optional members of the request (`series`, `range`, `compilers`, `from`, `to`) are left out of the JSON when they are absent (R-AP16), and read as absent when they are missing. A member that the type does not know is ignored (R-AP44).
Closure :: [].{

	## One group of the request (R-AP16). `group` is the URL form of R-AP15.
	GroupQuery : { group : Str, series : Try(Str, [None]), range : Try(Str, [None]) }

	## The window W of compilers, as tags (R-AP16). Each end is optional.
	Window : { from : Try(Str, [None]), to : Try(Str, [None]) }

	## The body of `POST /v1/closure` (R-AP16). `compilers` is a list of windows (Design Q667): a single object on the wire reads as a list of 1, and a list of 1 is written as the single object.
	Request : { groups : List(Closure.GroupQuery), hashes : List(Str), compilers : Try(List(Closure.Window), [None]) }

	## An epoch of the registry for one target (R-AP17 `epochs`). `from` and `to` are compiler tags.
	Epoch : { target : Str, from : Str, to : Str }

	## A run (R-AP17 `runs`). `error_digest` is text or `null` (R-AP58): a required member, written as `null` for none; an empty text is a digest. `target` is a target name, `source` and `result` have the lower-case wire text.
	Run : { hash : Str, target : Str, source : Code.Source, result : Code.Result, error_digest : Try(Str, [None]), from : Str, to : Str }

	## The nearest row before or after E (R-AP17 `nearest`). `side` is `before` or `after`.
	Nearest : { hash : Str, target : Str, source : Code.Source, result : Code.Result, error_digest : Try(Str, [None]), nightly : Str, side : [Before, After] }

	## A row of `hints` (R-AP17).
	Hint : { hash : Str, nightly : Str, target : Str, pass_count : U64, fail_count : U64, crash_count : U64 }

	## An item of `checked` (R-AP29). `checked_at` is a time in milliseconds (R-AP50), `Err(None)` (null) when never read.
	Checked : { name : Str, checked_at : Try(U64, [None]), stale : Bool }

	## An item of `repos` (R-AP32). `state` is `active`, `missing` or `moved` on the wire. `successor` is a name, `Err(None)` (null) for none. `state_at` is a time in milliseconds (R-AP50).
	Repo : { name : Str, state : [Active, Missing, Moved], successor : Try(Str, [None]), state_at : U64, owner_changed : Try(Closure.OwnerChanged, [None]) }

	## Slice 247b (R-AP32, R-PU30, Design Q626): the member `owner_changed` of a `repos` item. `Err(None)` (`null`): the repo has no `transfer` and no `recreate` event (R-TP13). Else the action of the LAST such event
	## and its time in milliseconds (R-AP50): `{"action": "transfer" | "recreate", "at": <ms>}`. The writer always writes the member (`null` for none, R-AP51). The reader accepts a missing member as `null`
	## (an answer of an older Worker, R-AP44).
	OwnerChanged : { action : [Transfer, Recreate], at : U64 }

	## The wire form of `OwnerChanged`: `action` is the text `transfer` or `recreate`.
	OwnerChangedWire : { action : Str, at : U64 }

	## Slice 247b stubs (TW18). `owner_changed_to_wire` writes the object. `owner_changed_from_wire` reads it: an `action` that is not `transfer` or `recreate` is `BadJson`.
	owner_changed_to_wire : Closure.OwnerChanged -> Closure.OwnerChangedWire
	owner_changed_to_wire = |o| {
		action: match o.action {
			Transfer => "transfer"
			Recreate => "recreate"
		},
		at: o.at,
	}

	owner_changed_from_wire : Closure.OwnerChangedWire -> Try(Closure.OwnerChanged, [BadJson(Str)])
	owner_changed_from_wire = |w| match w.action {
		"transfer" => Ok({ action: Transfer, at: w.at })
		"recreate" => Ok({ action: Recreate, at: w.at })
		other => Err(bad("owner_changed action", other))
	}

	## Plumbing of the member in a `repos` item (slice 247b). The writer always writes the member, `null` for none. The reader takes a missing member as none.
	owner_to_wire : Try(Closure.OwnerChanged, [None]) -> Try(Nullable(Closure.OwnerChangedWire), [Missing])
	owner_to_wire = |o| Ok(Nullable.write(o.map_ok(owner_changed_to_wire)))

	owner_from_wire : Try(Nullable(Closure.OwnerChangedWire), [Missing]) -> Try(Try(Closure.OwnerChanged, [None]), [BadJson(Str)])
	owner_from_wire = |w| match w {
		Err(Missing) => Ok(Err(None))
		Ok(n) => match Nullable.read(n) {
			Err(None) => Ok(Err(None))
			Ok(o) => owner_changed_from_wire(o).map_ok(|v| Ok(v))
		}
	}

	## The answer of `POST /v1/closure` (R-AP17), with `repos` of R-AP32.
	## Slice 314c1 (N9, Design Q724): `apps` has the rows with a derived label (a bare app) of the hashes that the request names in `hashes`. `releases` has none of them. The member is left out when the list is empty (P1), and a missing member is the empty list.
	Answer : {
		artifacts : List(Artifact.Row),
		releases : List(Release.Row),
		apps : List(Release.Row),
		epochs : List(Closure.Epoch),
		runs : List(Closure.Run),
		nearest : List(Closure.Nearest),
		hints : List(Closure.Hint),
		log_size : U64,
		unknown : List(Str),
		checked : List(Closure.Checked),
		repos : List(Closure.Repo),
	}

	## The wire forms. A nullable or optional member is `Try(Nullable(a), [Missing])`. A closed set is text.
	GroupWire : { group : Str, series : Try(Nullable(Str), [Missing]), range : Try(Nullable(Str), [Missing]) }
	WindowWire : { from : Try(Nullable(Str), [Missing]), to : Try(Nullable(Str), [Missing]) }
	RequestWire : { groups : List(Closure.GroupWire), hashes : List(Str), compilers : Try(Nullable(Closure.WindowWire), [Missing]) }

	## Slice 283: the request with `compilers` as a list of windows (Design Q667).
	RequestListWire : { groups : List(Closure.GroupWire), hashes : List(Str), compilers : Try(Nullable(List(Closure.WindowWire)), [Missing]) }
	RunWire : { hash : Str, target : Str, source : Str, result : Str, error_digest : Nullable(Str), from : Str, to : Str }
	NearestWire : { hash : Str, target : Str, source : Str, result : Str, error_digest : Nullable(Str), nightly : Str, side : Str }
	CheckedWire : { name : Str, checked_at : Nullable(U64), stale : Bool }
	RepoWire : { name : Str, state : Str, successor : Nullable(Str), state_at : U64, owner_changed : Try(Nullable(Closure.OwnerChangedWire), [Missing]) }
	AnswerWire : {
		artifacts : List(Artifact.Wire),
		releases : List(Release.Wire),
		apps : Try(List(Release.Wire), [Missing]),
		epochs : List(Closure.Epoch),
		runs : List(Closure.RunWire),
		nearest : List(Closure.NearestWire),
		hints : List(Closure.Hint),
		log_size : U64,
		unknown : List(Str),
		checked : List(Closure.CheckedWire),
		repos : List(Closure.RepoWire),
	}

	bad : Str, Str -> [BadJson(Str)]
	bad = |what, text| BadJson("unknown ${what} ${text}")

	source_text : Code.Source -> Str
	source_text = |s| match s {
		Bot => "bot"
		Author => "author"
	}

	source_of : Str -> Try(Code.Source, [BadJson(Str)])
	source_of = |text| match text {
		"bot" => Ok(Bot)
		"author" => Ok(Author)
		_ => Err(bad("source", text))
	}

	result_of : Str -> Try(Code.Result, [BadJson(Str)])
	result_of = |text| Code.result_from_str(text).map_err(|_| bad("result", text))

	## The wire form of one `checked` item and of one `repos` item (also used by `Index`).
	checked_to_wire : Closure.Checked -> Closure.CheckedWire
	checked_to_wire = |c| { name: c.name, checked_at: Nullable.write(c.checked_at), stale: c.stale }

	checked_from_wire : Closure.CheckedWire -> Closure.Checked
	checked_from_wire = |c| { name: c.name, checked_at: Nullable.read(c.checked_at), stale: c.stale }

	repo_to_wire : Closure.Repo -> Closure.RepoWire
	repo_to_wire = |r| {
		name: r.name,
		state: match r.state {
			Active => "active"
			Missing => "missing"
			Moved => "moved"
		},
		successor: Nullable.write(r.successor),
		state_at: r.state_at,
		owner_changed: owner_to_wire(r.owner_changed),
	}

	repo_from_wire : Closure.RepoWire -> Try(Closure.Repo, [BadJson(Str)])
	repo_from_wire = |r| {
		state = match r.state {
			"active" => Ok(Active)
			"missing" => Ok(Missing)
			"moved" => Ok(Moved)
			other => Err(bad("state", other))
		}?
		owner_changed = owner_from_wire(r.owner_changed)?
		Ok({ name: r.name, state, successor: Nullable.read(r.successor), state_at: r.state_at, owner_changed })
	}

	## Slice 104b. One item of `checked` (R-AP29) or `repos` (R-AP32) as a JSON object, for the read routes (R-AP1, R-AP2, R-AP13, R-AP14). Members in the order of the derived codec (alphabetical), so 2 answers of one state have the same bytes (R-AP24). `checked_at` and `successor` are written as `null` for none (R-AP51). The decoders follow R-AP51: a missing required member, a null `name`, or an unknown `state` is `BadJson`.
	encode_checked : Closure.Checked -> Str
	encode_checked = |c| Json.to_str({ name: c.name, checked_at: Nullable.write(c.checked_at), stale: c.stale })

	decode_checked : Str -> Try(Closure.Checked, [BadJson(Str)])
	decode_checked = |text| {
		parsed : Try(Closure.CheckedWire, _)
		parsed = Json.parse(text)
		parsed.map_ok(|c| { name: c.name, checked_at: Nullable.read(c.checked_at), stale: c.stale }).map_err(|e| BadJson(Str.inspect(e)))
	}

	encode_repo : Closure.Repo -> Str
	encode_repo = |r| Json.to_str({
		name: r.name,
		state: match r.state {
			Active => "active"
			Missing => "missing"
			Moved => "moved"
		},
		successor: Nullable.write(r.successor),
		state_at: r.state_at,
		owner_changed: owner_to_wire(r.owner_changed),
	})

	decode_repo : Str -> Try(Closure.Repo, [BadJson(Str)])
	decode_repo = |text| {
		parsed : Try(Closure.RepoWire, _)
		parsed = Json.parse(text)
		match parsed {
			Err(e) => Err(BadJson(Str.inspect(e)))
			Ok(r) => {
				state = match r.state {
					"active" => Ok(Active)
					"missing" => Ok(Missing)
					"moved" => Ok(Moved)
					other => Err(bad("state", other))
				}?
				owner_changed = owner_from_wire(r.owner_changed)?
				Ok({ name: r.name, state, successor: Nullable.read(r.successor), state_at: r.state_at, owner_changed })
			}
		}
	}

	## Slice 283 (R-AP16, Design Q667): `compilers` is a single object (a list of 1) or a list of windows, in order. The limit of 4 windows is the Worker's (R-AP62).
	decode_request : Str -> Try(Closure.Request, [BadJson(Str)])
	decode_request = |text| {
		single : Try(Closure.RequestWire, _)
		single = Json.parse(text)
		match single {
			Ok(w) => Ok(request_of(w.groups, w.hashes, Nullable.read_opt(w.compilers).map_ok(|c| [c])))
			Err(e) => {
				many : Try(Closure.RequestListWire, _)
				many = Json.parse(text)
				match many {
					Ok(w) => Ok(request_of(w.groups, w.hashes, Nullable.read_opt(w.compilers)))
					Err(_) => Err(BadJson(Str.inspect(e)))
				}
			}
		}
	}

	## Slice 283 (R-AP44): a list of 1 window is written as the single object (the bytes of a client of today), 2 or more as a list.
	encode_request : Closure.Request -> Str
	encode_request = |req| {
		groups = req.groups.map(|g| { group: g.group, series: Nullable.write_opt(g.series), range: Nullable.write_opt(g.range) })
		match req.compilers {
			Ok([one]) => Json.to_str({ groups, hashes: req.hashes, compilers: Nullable.write_opt(Ok(window_to_wire(one))) })
			Ok(list) => Json.to_str({ groups, hashes: req.hashes, compilers: Nullable.write_opt(Ok(list.map(window_to_wire))) })
			Err(None) => {
				none : Try(Closure.WindowWire, [None])
				none = Err(None)
				Json.to_str({ groups, hashes: req.hashes, compilers: Nullable.write_opt(none) })
			}
		}
	}

	request_of : List(Closure.GroupWire), List(Str), Try(List(Closure.WindowWire), [None]) -> Closure.Request
	request_of = |groups, hashes, compilers| {
		groups: groups.map(|g| { group: g.group, series: Nullable.read_opt(g.series), range: Nullable.read_opt(g.range) }),
		hashes,
		compilers: compilers.map_ok(|list| list.map(|c| { from: Nullable.read_opt(c.from), to: Nullable.read_opt(c.to) })),
	}

	window_to_wire : Closure.Window -> Closure.WindowWire
	window_to_wire = |c| { from: Nullable.write_opt(c.from), to: Nullable.write_opt(c.to) }

	decode_answer : Str -> Try(Closure.Answer, [BadJson(Str)])
	decode_answer = |text| {
		parsed : Try(Closure.AnswerWire, _)
		parsed = Json.parse(text)
		match parsed {
			Err(e) => Err(BadJson(Str.inspect(e)))
			Ok(w) => {
				artifacts = w.artifacts.map_try(Artifact.from_wire)?
				runs = w.runs.map_try(|r| Ok({ hash: r.hash, target: r.target, source: source_of(r.source)?, result: result_of(r.result)?, error_digest: Nullable.read(r.error_digest), from: r.from, to: r.to }))?
				nearest = w.nearest.map_try(
					|n| Ok({
						hash: n.hash,
						target: n.target,
						source: source_of(n.source)?,
						result: result_of(n.result)?,
						error_digest: Nullable.read(n.error_digest),
						nightly: n.nightly,
						side: match n.side {
							"before" => Before
							"after" => After
							other => return Err(bad("side", other))
						},
					}),
				)?
				repos = w.repos.map_try(
					|r| Ok({
						name: r.name,
						state: match r.state {
							"active" => Active
							"missing" => Missing
							"moved" => Moved
							other => return Err(bad("state", other))
						},
						successor: Nullable.read(r.successor),
						state_at: r.state_at,
						owner_changed: owner_from_wire(r.owner_changed)?,
					}),
				)?
				Ok({
					artifacts,
					releases: w.releases.map(Release.from_wire),
					# Slice 314c1: a stub of the test agent.
					apps: [],
					epochs: w.epochs,
					runs,
					nearest,
					hints: w.hints,
					log_size: w.log_size,
					unknown: w.unknown,
					checked: w.checked.map(|c| { name: c.name, checked_at: Nullable.read(c.checked_at), stale: c.stale }),
					repos,
				})
			}
		}
	}

	encode_answer : Closure.Answer -> Str
	encode_answer = |ans| {
		wire : Closure.AnswerWire
		wire = {
			artifacts: ans.artifacts.map(Artifact.to_wire),
			releases: ans.releases.map(Release.to_wire),
			# Slice 314c1: a stub of the test agent.
			apps: Err(Missing),
			epochs: ans.epochs,
			runs: ans.runs.map(|r| { hash: r.hash, target: r.target, source: source_text(r.source), result: Code.result_to_str(r.result), error_digest: Nullable.write(r.error_digest), from: r.from, to: r.to }),
			nearest: ans.nearest.map(
				|n| {
					hash: n.hash,
					target: n.target,
					source: source_text(n.source),
					result: Code.result_to_str(n.result),
					error_digest: Nullable.write(n.error_digest),
					nightly: n.nightly,
					side: match n.side {
						Before => "before"
						After => "after"
					},
				},
			),
			hints: ans.hints,
			log_size: ans.log_size,
			unknown: ans.unknown,
			checked: ans.checked.map(|c| { name: c.name, checked_at: Nullable.write(c.checked_at), stale: c.stale }),
			repos: ans.repos.map(
				|r| {
					name: r.name,
					state: match r.state {
						Active => "active"
						Missing => "missing"
						Moved => "moved"
					},
					successor: Nullable.write(r.successor),
					state_at: r.state_at,
					owner_changed: owner_to_wire(r.owner_changed),
				},
			),
		}
		Json.to_str(wire)
	}
}
