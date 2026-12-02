import lib.Nightlies
import lib.LogProof

ReleasecheckTest :: [].{}

# Slice 269d1 (B2, B3; RQ24 (b); Q269d1-2 (a), the user 2026-12-02): the checks of a release row against D-ASSET and against the leaf time (IR-B4 of research/roc-0.1.0/ID-REVIEW.md). Both are exit 16, as a hash mismatch.
# These functions DO NOT EXIST yet (the module does not compile: driver l0-17). Names and types are a proposal of the test agent (TW24), the code agent may dispute (TW18):
#   Nightlies.release_asset : { tag : Str, target : Str } -> Str                    (D-ASSET: `roc-<target>-<tag>.tar.gz`, `.zip` for `windows_x86_64`)
#   Nightlies.asset_check : { tag : Str, target : Str, name : Str } -> Try({}, Fail)  (a nightly tag: always Ok, D-ASSET is for releases)
#   LogProof.time_check : { row_ms : U64, leaf_ms : I64 } -> Try({}, [TimeNewer])   (a leaf time later than the row time is TimeNewer; equal or earlier is good)
#   LogProof.time_failure : { release : Str, base : Str, index : U64, row_ms : U64, leaf_ms : I64 } -> Fail
# Texts are proposals for the review (R-OUT2).

# D-ASSET: equality with `roc-<target>-<tag>.tar.gz`, `.zip` for `windows_x86_64` (Q268-8). Not a prefix: `roc-source-*` and `*.wasm.zst` do not match.
expect {
	Nightlies.release_asset({ tag: "0.1.0", target: "linux_x86_64" }) == "roc-linux_x86_64-0.1.0.tar.gz"
		and Nightlies.release_asset({ tag: "0.1.0", target: "macos_apple_silicon" }) == "roc-macos_apple_silicon-0.1.0.tar.gz"
		and Nightlies.release_asset({ tag: "0.1.0", target: "windows_x86_64" }) == "roc-windows_x86_64-0.1.0.zip"
}

# R-CV3, Q269d1-2 (a): a release row with another asset name is exit 16 (kind Integrity), the text names both names. A nightly tag is not checked (its name is `roc_nightly-...`).
expect {
	good = Nightlies.asset_check({ tag: "0.1.0", target: "linux_x86_64", name: "roc-linux_x86_64-0.1.0.tar.gz" })
	win = Nightlies.asset_check({ tag: "0.1.0", target: "windows_x86_64", name: "roc-windows_x86_64-0.1.0.zip" })
	nightly = Nightlies.asset_check({ tag: "nightly-2026-10-12-2664a27", target: "linux_x86_64", name: "roc_nightly-linux_x86_64-2026-10-12-2664a27.tar.gz" })
	bad = [
		Nightlies.asset_check({ tag: "0.1.0", target: "linux_x86_64", name: "roc-source-0.1.0.tar.gz" }),
		Nightlies.asset_check({ tag: "0.1.0", target: "windows_x86_64", name: "roc-windows_x86_64-0.1.0.tar.gz" }),
		Nightlies.asset_check({ tag: "0.1.0", target: "linux_x86_64", name: "roc-linux_x86_64-0.1.0.tar.gz.sig" }),
		Nightlies.asset_check({ tag: "0.1.0", target: "linux_x86_64", name: "roc-linux_arm64-0.1.0.tar.gz" }),
	]
	bad_ok = bad.all(
		|got| match got {
			Ok(_) => Bool.False
			Err(f) => f.kind.code() == 16
		},
	)
	text = match bad.first() {
		Ok(Err(f)) => f.message
		_ => ""
	}
	good == Ok({}) and win == Ok({}) and nightly == Ok({}) and bad_ok and text == "0.1.0 (linux_x86_64): the registry row names the asset roc-source-0.1.0.tar.gz, but the asset of the release is roc-linux_x86_64-0.1.0.tar.gz. Talon wrote nothing."
}

# IR-B4, Q269d1-2 (a): the leaf time (milliseconds) of the log against `published_at` of the row (milliseconds). A later leaf time is `TimeNewer`: the row would make the release look older (min-release-age). Equal or earlier is good.
expect {
	row = 1796005548000
	LogProof.time_check({ row_ms: row, leaf_ms: 1796005548000 }) == Ok({})
		and LogProof.time_check({ row_ms: row, leaf_ms: 1796005547999 }) == Ok({})
		and LogProof.time_check({ row_ms: row, leaf_ms: 1796005548001 }) == Err(TimeNewer)
		and LogProof.time_check({ row_ms: row, leaf_ms: 1796457600000 }) == Err(TimeNewer)
}

# R-LV11, CLI 3 catalog: the failure of a leaf time: kind Integrity (exit 16), the times as UTC text (RFC 3339, seconds).
expect {
	f = LogProof.time_failure({ release: "0.1.0 (linux_x86_64)", base: "http://127.0.0.1:9", index: 20, row_ms: 1796005548000, leaf_ms: 1796457600000 })
	f.kind.code() == 16 and f.message == "0.1.0 (linux_x86_64): the log of http://127.0.0.1:9 has the time 2026-12-05T08:00:00Z at log index 20, later than the row time 2026-11-30T02:25:48Z. Talon wrote nothing."
}
