import lib.Db
import lib.Publish
import lib.ProbeShare
import lib.ShareQueue

Gap3Test :: [].{}

# Gaps of the mutants of slice 269d3 that only an L2 case killed (M2, M8, M11) or that nothing killed (M13). Each expect passes on the unchanged code and fails on its mutant.

fact = |hash, nightly, target, outcome, closure| { hash, nightly, target, outcome, modules: [], closure }

n1 = "nightly-2026-10-12-2664a27"

# M13 (`Publish.facts` over 500: `take_last` of the kept facts becomes `take_first`). With 501 releases and no nightly, no nightly can be dropped, so the kept list has 501 facts and the limit must drop the OLDEST release (the smallest tag), as the nightlies do.
# Q269d3-2 (b): the oldest facts go first. (A mixed list of releases and nightlies has exactly 500 kept facts, so take_first and take_last give the same list: the mutant lives there.)
expect {
	rels = List.repeat("", 501).map_with_index(|_, i| "1.${(i // 100).to_str()}.${(i % 100).to_str()}")
	got = Publish.facts({ hash: "H1", stored: rels.map(|r| fact("H1", r, "any", Pass, "")) })
	got.list.len() == 500
		and got.list.map(|f| f.nightly).contains("1.0.0") == Bool.False
		and got.list.map(|f| f.nightly).contains("1.5.0")
}

# M11 (`Publish.goes`: a listed `-safe` twin does not go). Q277c-3 (b), R-AP71: a fact on a twin that the list of the run has goes; a twin that the list does not have, and a run with no list, stay local.
expect {
	twin = "${n1}-safe"
	stored = [fact("H1", n1, "any", Pass, ""), fact("H1", twin, "any", Pass, "")]
	listed = Publish.facts({ hash: "H1", stored, listed: [n1, twin] }).list.map(|f| f.nightly)
	unlisted = Publish.facts({ hash: "H1", stored, listed: [n1] }).list.map(|f| f.nightly)
	none = Publish.facts({ hash: "H1", stored }).list.map(|f| f.nightly)
	listed == [n1, twin] and unlisted == [n1] and none == [n1] and Publish.goes(twin, [twin]) and !Publish.goes(twin, [])
}

# M8 (`closure_request`: the window of the twins first). Slice 269d3: the order of the windows is the releases, the plain nightlies, then the twins, whatever the order of the facts.
expect {
	twin = "nightly-2026-10-13-bbbbbbb-safe"
	plain = "nightly-2026-10-14-38a3029"
	facts = [fact("H1", twin, "any", Pass, ""), fact("H1", plain, "any", Pass, ""), fact("H1", "0.2.0", "any", Pass, ""), fact("H1", n1, "any", Pass, "")]
	got = ProbeShare.closure_request({ hash: "H1", facts, recorded: [twin, plain, "0.2.0", n1] })
	got.compilers == Ok([{ from: Ok("0.2.0"), to: Ok("0.2.0") }, { from: Ok(n1), to: Ok(plain) }, { from: Ok(twin), to: Ok(twin) }])
}

# M2 (ShareQueue filter 3: the `-safe` twin of a nightly is not accepted). Slice 277c, Q277-16 (b): a recorded twin is queued, an unrecorded one is not, and a release twin text (`0.1.0-safe`) never is.
expect {
	art = { hash: "H1", kind: Package, exposed: [], platform_hash: Err(None), roc_pin: Err(None), size: 10, deps: [], target_names: [] }
	answer = { artifacts: [art], releases: [], epochs: [], runs: [], nearest: [], hints: [], log_size: 40, unknown: [], checked: [], repos: [] }
	on = { share: Ok(Bool.True), registry: Url("https://registry.example.org"), offline: Bool.False, env: [] }
	twin = "${n1}-safe"
	good = |id, recorded| { origin: Probed, probe: Unit, compiler: { id, recorded }, hash: "H1", target: "any", outcome: Pass, machine_error: Bool.False }
	admit = |id, recorded| ShareQueue.admit({ sharing: on, fact: good(id, recorded), answers: [answer], headers: [], domain: [], talon_version: "0.9.0", queued_at: "2026-11-03T10:00:00Z" })
	admit(twin, Bool.True) == Queue({ hash: "H1", nightly: twin, target: "any", result: Pass, talon_version: "0.9.0", queued_at: "2026-11-03T10:00:00Z" })
		and admit(twin, Bool.False) == Skip(Compiler)
		and admit("0.1.0-safe", Bool.True) == Skip(Compiler)
}
