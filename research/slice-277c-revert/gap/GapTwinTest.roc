import lib.Evidence
import lib.Matrix

GapTwinTest :: [].{}

# Slice 277c mutation gaps (research/slice-277c-revert/RESULT.md). Proposal for the test agent: move the 3 expects into SafeEvidenceNewTest (l0-19).
# Rules: A18 U4 R-EF1 Q277c-1 (a) Q277c-5 (a) R-OUT2 (TW24).

c2 = "nightly-2026-10-03-ccccccc"

c2s = "nightly-2026-10-03-ccccccc-safe"

lfact = |hash, nightly, target, outcome| { hash, nightly, target, outcome, modules: [], closure: "" }

rel = |id, secs| { id, published_at: 1790812800 + secs, asset: Err(NoAsset) }

# G1 (mutant M2, `Facts.twin_local`: per hash only). Q277c-1 (a): the key is (hash, target). A local fact of the twin for (H1, linux) does not hide the plain local fact of (H1, any). The 9 rows of `SafeEvidenceNewTest` use the target `any` for all
# the facts but one build row, so a per-hash fallback is not seen.
expect {
	tl = |local, rows| Matrix.twin_local({ held: c2s, local, rows })
	got_local = tl([lfact("H1", c2, "any", Pass), lfact("H1", c2s, "linux_x86_64", Fail)], [])
	want_local = [lfact("H1", c2, "any", Pass), lfact("H1", c2s, "linux_x86_64", Fail), lfact("H1", c2s, "any", Pass)]
	# the same with a registry row of the twin for (H1, linux_x86_64): `own` is per (hash, target) too
	got_rows = tl([lfact("H1", c2, "any", Pass)], [{ hash: "H1", nightly: c2s, target: "linux_x86_64", source: Bot, result: Fail, error_digest: Err(None) }])
	want_rows = [lfact("H1", c2, "any", Pass), lfact("H1", c2s, "any", Pass)]
	dbg (got_local, got_rows)
	got_local == want_local and got_rows == want_rows
}

# G2 (mutant M6, `Matrix.rank2`: a twin key takes no plain rows). The decision of a held twin in the ladder: the answer has a run of the PLAIN id only, the key is on the twin, `domain` is the twin only (`Ladder.known_facts!`).
# The twin gets a rank 2 fact from the plain row (Q663 part 5). No test calls `Matrix.rank2`; `twin_rows` is tested alone.
expect {
	answer = { artifacts: [], releases: [], epochs: [], runs: [{ hash: "H1", target: "any", source: Bot, result: Pass, error_digest: Err(None), from: c2, to: c2 }], nearest: [], hints: [], log_size: 1, unknown: [], checked: [], repos: [] }
	key = { hash: "H1", nightly: c2s, target: "any" }
	got = Matrix.rank2({ answer, domain: [rel(c2s, 0)], local: [], keys: [key] })
	plain_key = Matrix.rank2({ answer, domain: [rel(c2, 0)], local: [], keys: [{ hash: "H1", nightly: c2, target: "any" }] })
	dbg (got.facts, plain_key.facts)
	got.facts == [lfact("H1", c2s, "any", Pass)] and plain_key.facts == [lfact("H1", c2, "any", Pass)]
}

# G3 (mutant M16, `Evidence.safe_line`: the Env text). `TALON_SAFE_ROC=1` names the environment in place of `safe-roc = true in config.toml`. The L2 case `evidence/sf32-why-twin` runs with the setting in config.toml and with `TALON_SAFE_ROC=0` only.
expect {
	env = Evidence.safe_line({ twin: c2s, plain: c2, source: "the global default", from: Env })
	config = Evidence.safe_line({ twin: c2s, plain: c2, source: "the global default", from: Config })
	dflt = Evidence.safe_line({ twin: c2s, plain: c2, source: "the global default", from: Default })
	env == "roc: ${c2s}, the -safe twin of ${c2} (the global default); TALON_SAFE_ROC=1"
		and config == "roc: ${c2s}, the -safe twin of ${c2} (the global default); safe-roc = true in config.toml"
		and dflt == config
}
