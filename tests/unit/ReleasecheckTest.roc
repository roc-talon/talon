import lib.Nightlies
import lib.LogProof

ReleasecheckTest :: [].{}

# Slice 269d1 (B2, B3; RQ24 (b); Q269d1-2 (a), the user 2026-12-02): the checks of a release row against D-ASSET and against the leaf time (IR-B4 of research/roc-0.1.0/ID-REVIEW.md). Both are exit 16, as a hash mismatch.
# These functions DO NOT EXIST yet (the module does not compile: driver l0-17). Names and types are a proposal of the test agent (TW24), the code agent may dispute (TW18):
#   Nightlies.release_asset : { tag : Str, target : Str } -> Str                    (D-ASSET: `roc-<target>-<tag>.tar.gz`, `.zip` for `windows_x86_64`)
#   Nightlies.asset_check : { tag : Str, target : Str, name : Str } -> Try({}, Fail)  (a nightly tag: always Ok, D-ASSET is for releases)
# Slice 269d3, section 11 (Q269d1-6 (c), the user 2026-12-03): the leaf time is NOT checked. `LogProof.time_check` and `LogProof.time_failure` go, and their 2 expects are removed (a leaf time later than the row time is good: the registry logs a release after GitHub publishes it). The case is L2 `registry/rd9-leaf-time-later-ok`.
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
