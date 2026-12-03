import lib.Nightlies
import lib.Toolchain

StartpickTest :: [].{}

# Slice 269d2 (B7, RQ6 (c), Q651 (F); TW24: the text is a proposal of the test agent, the review can change it). The note of the start default (`setup`, `init`, R-SO14) when the pick is a nightly and the list HAS a release candidate that no gate allowed (min-release-age, the switch, a yank).
# The caller prints it on stderr as `note: <text>` (`RocInstall.print_note!`; `--quiet` hides it as each note, R-FL4). This function DOES NOT EXIST yet (the module does not compile: driver l0-21). Name and type are a proposal (TW18: the code agent may dispute):
#   Toolchain.start_note : { id : Str, releases : List(Nightlies.Release) } -> Try(Str, [None])     `releases` is the whole list of the host (the candidates), `id` is the pick.
# A pick that is a release: no note. A nightly pick and a list with no release (a list from before the release rows, or the GitHub list when roc-lang/roc cannot be read): no note, nothing changes for nightlies only. A prerelease or a version over the limits is no candidate (never selected).

sha = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

rel : Str -> Nightlies.Release
rel = |id| { id, published_at: 1_000_000, asset: Ok({ name: "x-${id}.tar.gz", url: "http://127.0.0.1:1/dl/${id}", size: 454, sha256: Ok(sha) }) }

expect {
	n = "nightly-2026-10-20-aaaaaaa"
	text = "no compiler release is old enough or allowed. Talon takes the newest allowed nightly: ${n}."
	rows = [
		("a nightly while a release is listed", Toolchain.start_note({ id: n, releases: [rel("nightly-2026-10-09-258ab27"), rel("0.1.2"), rel(n)] }), Ok(text)),
		("a release pick", Toolchain.start_note({ id: "0.1.1", releases: [rel("0.1.1"), rel(n)] }), Err(None)),
		("nightlies only", Toolchain.start_note({ id: n, releases: [rel("nightly-2026-10-09-258ab27"), rel(n)] }), Err(None)),
		("a prerelease is no candidate", Toolchain.start_note({ id: n, releases: [rel("0.1.0-RC2"), rel(n)] }), Err(None)),
		("a version over the limits is no candidate", Toolchain.start_note({ id: n, releases: [rel("4096.0.0"), rel(n)] }), Err(None)),
		("an empty list", Toolchain.start_note({ id: n, releases: [] }), Err(None)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CV1 RQ1 (a) Q649 (slice 269d2, B7; gap of mutant M1): `Toolchain.newest_auto`. The 2 tag forms of one nightly (same day, same sha) are ONE compiler (`Pin.same_id`), so `Pin.newest` finds them equal. On a tie the LATER id of `ids` wins (the old rule: the last id of `auto`).
expect {
	long_form = "nightly-2026-July-23-abc1234"
	num_form = "nightly-2026-07-23-abc1234"
	pick = |ids| Toolchain.newest_auto({ ids, times: [] })
	pick([long_form, num_form]) == Ok(num_form) and pick([num_form, long_form]) == Ok(long_form)
}
