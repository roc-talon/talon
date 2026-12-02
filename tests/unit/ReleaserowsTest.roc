import lib.Nightlies
import lib.LogProof
import lib.RegistryToolchains
import records.Tlog
import records.Toolchain

ReleaserowsTest :: [].{}

# Slice 269d1 (docs/slices/269d-release-registry-client.md, B1 to B3; the section "269d1 tests"). Pure: the rows of a registry that has a compiler RELEASE (Registry R-IK9 code 1, Design Q650, Q670) as `Nightlies` releases, and the leaf group of a release in the log check.
# The rows are in the shape of the live Worker (commit 095f306c): tag `X.Y.Z`, target `linux_x86_64`, asset_name `roc-<target>-<tag>.tar.gz` (`.zip` for `windows_x86_64`, D-ASSET), size, published_at in milliseconds, log_index.
# The data are the real data of the release 0.1.0 (research/roc-0.1.0/RELEASE.md). The functions exist: each expect here is red for a new value, not for a missing function (the missing functions are in YankrowsTest).
# Questions of the slice (TW17, not tested here): Q269d1-1 a row with a version over the limit of D-ID (`16.0.0`), Q269d1-2 a row whose asset_name is not the D-ASSET name.

h1 = "40f3e43f762dbf18597201739a6f645badcd05edbf9ea353805c5453a9336cfd"

h2 = "635c38a0128fdc77cfe4f225ecd2e213e24f04fe65e3ccbafea5ca20e041d01f"

h3 = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"

pub_010 = 1796005548000

row_of = |tag, target, asset, sha, size, at, n| { tag, target, asset_name: asset, sha256: sha, size, published_at: at, log_index: n }

r_lin = row_of("0.1.0", "linux_x86_64", "roc-linux_x86_64-0.1.0.tar.gz", h1, 95016159, pub_010, 20)

r_arm = row_of("0.1.0", "linux_arm64", "roc-linux_arm64-0.1.0.tar.gz", h2, 91136016, pub_010, 21)

r_win = row_of("0.1.0", "windows_x86_64", "roc-windows_x86_64-0.1.0.zip", h3, 92938776, pub_010, 22)

r_nightly = row_of("nightly-2026-10-12-2664a27", "linux_x86_64", "roc_nightly-linux_x86_64-2026-10-12-2664a27.tar.gz", h3, 73600000, 1791817200000, 10)

dl = |tag, name| "https://github.com/roc-lang/roc/releases/download/${tag}/${name}"

# R-CV1, R-CV2, R-CV3, R-AP50, R-AP80 (B1, B2): a row whose tag is `X.Y.Z` is a release of the host. `id` is the tag, `published_at` is the row in seconds (R-AP50: the milliseconds are cut), the asset has the `asset_name`, the `sha256` and the `size` of the row (R-AP80),
# and the URL is `https://github.com/roc-lang/roc/releases/download/<tag>/<asset>`: the repo `roc-lang/roc` follows from the form of the tag (D-LEAF), not `roc-lang/nightlies` (mutant M4). A row of another target gives no release of this host.
expect {
	got = Nightlies.from_rows({ host: LinuxX64, rows: [r_lin, r_arm, r_win] })
	want = [{ id: "0.1.0", published_at: 1796005548, asset: Ok({ name: "roc-linux_x86_64-0.1.0.tar.gz", url: dl("0.1.0", "roc-linux_x86_64-0.1.0.tar.gz"), size: 95016159, sha256: Ok(h1) }) }]
	got == want
}

# R-CV8, Q268-8 (Design Q670): the other hosts. `linux_arm64` has its own row and sha256. The Windows asset is a `.zip` (D-ASSET): the name and the URL end in `.zip`.
expect {
	arm = Nightlies.from_rows({ host: LinuxArm64, rows: [r_lin, r_arm, r_win] })
	win = Nightlies.from_rows({ host: WindowsX64, rows: [r_lin, r_arm, r_win] })
	arm_ok = arm.map(|r| (r.id, r.asset.map_ok(|a| (a.name, a.sha256, a.size)))) == [("0.1.0", Ok(("roc-linux_arm64-0.1.0.tar.gz", Ok(h2), 91136016)))]
	win_ok = win.map(|r| (r.id, r.asset.map_ok(|a| (a.name, a.url)))) == [("0.1.0", Ok(("roc-windows_x86_64-0.1.0.zip", dl("0.1.0", "roc-windows_x86_64-0.1.0.zip"))))]
	arm_ok and win_ok
}

# R-AP80, R-CV2 (as the nightly rows of slice 204b): a release row with size 0 is `NoAsset`, an `asset_name` that is not a safe path part is `NoAsset`, a sha256 that is not 64 lower-case hex digits is `Err(None)` (R-CV4 stops an install). The release stays in the list (it is listed).
expect {
	rows = [{ ..r_lin, size: 0 }]
	bad_name = [{ ..r_lin, asset_name: "a/b.tar.gz" }]
	bad_sha = [{ ..r_lin, sha256: "ABC" }]
	size_ok = Nightlies.from_rows({ host: LinuxX64, rows }) == [{ id: "0.1.0", published_at: 1796005548, asset: Err(NoAsset) }]
	name_ok = Nightlies.from_rows({ host: LinuxX64, rows: bad_name }) == [{ id: "0.1.0", published_at: 1796005548, asset: Err(NoAsset) }]
	sha_ok = Nightlies.from_rows({ host: LinuxX64, rows: bad_sha }).map(|r| r.asset.map_ok(|a| a.sha256)) == [Ok(Err(None))]
	size_ok and name_ok and sha_ok
}

# R-CV1, R-IK9, Q650 D3 (B1: "a row of another form is skipped, never an error"): only `X.Y.Z` is a release. A prerelease (`0.1.0-rc1`), a tag with `v`, a build part, a short version, the release twin `0.1.0-safe` (code 3: no release twin is listed until roc publishes one, Q268-2) and a text that is no version give no release.
# This guard is green today (each release row is skipped). The nightly row stays a nightly.
expect {
	tags = ["0.1.0-rc1", "v0.1.0", "0.1.0+hotfix", "0.1", "0.1.0-safe", "roc-0.1.0", "latest"]
	rows = tags.map(|tag| row_of(tag, "linux_x86_64", "roc-linux_x86_64-${tag}.tar.gz", h1, 1000, pub_010, 30))
	none = Nightlies.from_rows({ host: LinuxX64, rows }) == []
	with_nightly = Nightlies.from_rows({ host: LinuxX64, rows: rows.append(r_nightly) }).map(|r| r.id) == ["nightly-2026-10-12-2664a27"]
	none and with_nightly
}

# R-CV2, R-NS1: the releases of one list are in version order, whatever the order of the rows (0.1.9 before 0.1.10 by the number, not by the text). A nightly row beside them stays in the list.
# The place of a release against a nightly is not tested (RQ1, RQ20: the sort of 2 lines).
expect {
	one = |tag, n| row_of(tag, "linux_x86_64", "roc-linux_x86_64-${tag}.tar.gz", h1, 1000, pub_010, n)
	rows = [one("0.1.10", 40), one("0.1.1", 31), r_nightly, one("0.1.9", 33), one("0.1.0", 30)]
	ids = Nightlies.from_rows({ host: LinuxX64, rows }).map(|r| r.id).keep_if(|id| !id.starts_with("nightly-"))
	ids == ["0.1.0", "0.1.1", "0.1.9", "0.1.10"] and Nightlies.from_rows({ host: LinuxX64, rows }).len() == 5
}

# RQ18 (a) (the user, 2026-12-02), R-CV2, D-DONE: a release that the registry lists with rows for other targets only (0.1.0 has no `windows_arm64` asset) is LISTED: the host has the release with `asset: Err(NoAsset)`,
# so a command stops with `0.1.0 has no asset for windows_arm64` and never asks GitHub (L2 `registry/rd7-listed-no-host-row`). A candidate list (`Nightlies.candidates`) drops it, so no automatic choice takes it.
# A NIGHTLY with rows for other targets only still gives no release (R-CV2, the test of slice 204b stays).
expect {
	arm = Nightlies.from_rows({ host: WindowsArm64, rows: [r_lin, r_arm, r_win] })
	only = arm == [{ id: "0.1.0", published_at: 1796005548, asset: Err(NoAsset) }]
	candidates = Nightlies.candidates(arm) == []
	nightly_other = Nightlies.from_rows({ host: WindowsArm64, rows: [r_nightly] }) == []
	only and candidates and nightly_other
}

# R-CV6, R-IX4, R-AP80 (Q222): 2 rows of one release tag and target. The row with the smaller log index is the record (also when the later row comes first). A later row with another sha256 is one change (the release is dropped from the list, as a nightly), a later row with the same sha256 is none.
expect {
	later = { ..r_lin, sha256: h2, log_index: 25 }
	same = { ..r_lin, log_index: 26 }
	pin = |sha| { tag: "0.1.0", target: "linux_x86_64", sha256: sha, source: Registry }
	record_ok = Nightlies.from_rows({ host: LinuxX64, rows: [later, r_lin] }).map(|r| r.asset.map_ok(|a| a.sha256)) == [Ok(Ok(h1))]
	change_ok = Nightlies.row_changes({ host: LinuxX64, rows: [r_lin, later] }) == [{ first: pin(h1), now: pin(h2) }]
	swapped_ok = Nightlies.row_changes({ host: LinuxX64, rows: [later, r_lin] }) == [{ first: pin(h1), now: pin(h2) }]
	same_ok = Nightlies.row_changes({ host: LinuxX64, rows: [r_lin, same] }) == []
	record_ok and change_ok and swapped_ok and same_ok
}

# R-CV3, R-CV5: the pin of a release row for `compat.db`: one for each release with an asset and a sha256, the tag as the registry has it, the target of the host, the source `Registry` (a release is first seen from the registry, not from a GitHub digest).
expect {
	releases = Nightlies.from_rows({ host: LinuxX64, rows: [r_lin, r_nightly] })
	Nightlies.registry_pins({ host: LinuxX64, releases })
		== [
			{ tag: "0.1.0", target: "linux_x86_64", sha256: h1, source: Registry },
			{ tag: "nightly-2026-10-12-2664a27", target: "linux_x86_64", sha256: h3, source: Registry },
		]
}

# Leaf of a release (B3, R-LV2, Registry R-SG3, D-LEAF).
rel_row : Toolchain.Row
rel_row = r_lin

rel_leaf : Tlog.Leaf
rel_leaf = { grp: "roc-lang/roc:linux_x86_64", version: "0.1.0", hash: "sha256:${h1}", time: 1796005548000 }

nightly_leaf : Tlog.Leaf
nightly_leaf = { grp: "roc-lang/nightlies:linux_x86_64", version: "nightly-2026-10-12-2664a27", hash: "sha256:${h3}", time: 1791817200000 }

# R-LV2, R-SG3, R-SE11 (B3): the check of a release row. `group` is `roc-lang/roc:<target>` (a release), `version` the tag, `hash` `sha256:<hex>`; the text names the tag and the target, the log index is the row value, and `url` is the tag (the `release` of `error.details`).
# The group of a NIGHTLY stays `roc-lang/nightlies:<target>` (the group follows from the form of the tag), and so does the group of a release twin `X.Y.Z-safe` (code 3, Q267-T5: each twin is in `roc-lang/nightlies`).
expect {
	rel = LogProof.compiler_check(rel_row)
	nightly = LogProof.compiler_check(r_nightly)
	twin = LogProof.compiler_check({ ..rel_row, tag: "0.1.0-safe" })
	rel_ok = (rel.group, rel.version, rel.hash, rel.text, rel.log_index, rel.url) == ("roc-lang/roc:linux_x86_64", "0.1.0", "sha256:${h1}", "0.1.0 (linux_x86_64)", 20, "0.1.0")
	nightly_ok = (nightly.group, nightly.version) == ("roc-lang/nightlies:linux_x86_64", "nightly-2026-10-12-2664a27")
	twin_ok = (twin.group, twin.version) == ("roc-lang/nightlies:linux_x86_64", "0.1.0-safe")
	rel_ok and nightly_ok and twin_ok
}

# R-LV2, R-SG3 (B3, mutants M1 and M2): the compare of a release check and its leaf. The leaf of the release is good. A leaf with the NIGHTLY group (version and hash right) is `EntryDiffers`: the group is compared (M2).
# Another version, another hash, another target are `EntryDiffers`. A release leaf for the nightly check is `EntryDiffers` too (a release group for a nightly). The nightly check of today stays.
expect {
	rel = LogProof.compiler_check(rel_row)
	nightly = LogProof.compiler_check(r_nightly)
	got = [
		LogProof.check_leaf(rel, rel_leaf),
		LogProof.check_leaf(rel, { ..rel_leaf, grp: "roc-lang/nightlies:linux_x86_64" }),
		LogProof.check_leaf(rel, { ..rel_leaf, version: "0.1.1" }),
		LogProof.check_leaf(rel, { ..rel_leaf, hash: "sha256:${h2}" }),
		LogProof.check_leaf(rel, { ..rel_leaf, hash: h1 }),
		LogProof.check_leaf(rel, { ..rel_leaf, grp: "roc-lang/roc:linux_arm64" }),
		LogProof.check_leaf(nightly, nightly_leaf),
		LogProof.check_leaf(nightly, { ..nightly_leaf, grp: "roc-lang/roc:linux_x86_64" }),
	]
	got == [Ok({}), Err(EntryDiffers), Err(EntryDiffers), Err(EntryDiffers), Err(EntryDiffers), Err(EntryDiffers), Ok({}), Err(EntryDiffers)]
}

# R-LV2, Registry R-SG3 (B3): `check_compiler` (the compare of a row and a leaf): the group follows from the form of the tag. A release tag needs `roc-lang/roc:<target>`, a nightly tag `roc-lang/nightlies:<target>`.
expect {
	rel = { target: "linux_x86_64", tag: "0.1.0", sha256: h1 }
	nightly = { target: "linux_x86_64", tag: "nightly-2026-10-12-2664a27", sha256: h3 }
	got = [
		LogProof.check_compiler(rel, rel_leaf),
		LogProof.check_compiler(rel, { ..rel_leaf, grp: "roc-lang/nightlies:linux_x86_64" }),
		LogProof.check_compiler(nightly, nightly_leaf),
		LogProof.check_compiler(nightly, { ..nightly_leaf, grp: "roc-lang/roc:linux_x86_64" }),
	]
	got == [Ok({}), Err(EntryDiffers), Ok({}), Err(EntryDiffers)]
}

# R-LV11, CLI 3 catalog: the text of the failure of a release. `<release>` is `<tag> (<target>)`; the entry of the leaf is named in the text (T1).
expect {
	rel = LogProof.compiler_check(rel_row)
	got = LogProof.fail({ base: "http://127.0.0.1:9", release: Ok(rel), size: Ok(30) }, EntryDiffers("roc-lang/nightlies:linux_x86_64 0.1.0 sha256:${h1}"))
	got.message == "0.1.0 (linux_x86_64): the log of http://127.0.0.1:9 has another entry at log index 20: roc-lang/nightlies:linux_x86_64 0.1.0 sha256:${h1}. Talon wrote nothing."
}

# R-CV1, RQ22 (a), Q269d1-1 (a) (the user, 2026-12-02): a release row whose version is over the limits of D-ID (major above 4095, minor above 8191, patch 33554432 or more) is skipped as a row of another form. It is never selected and never an error.
# A good release row beside them stays. (`PinOrder.over_limit` exists; `from_rows` does not use it for a release yet.)
expect {
	over = ["4096.0.0", "16000.0.0", "0.8192.0", "0.1.33554432"]
	rows = over.map_with_index(|tag, i| row_of(tag, "linux_x86_64", "roc-linux_x86_64-${tag}.tar.gz", h1, 1000, pub_010, 40 + i.to_u64())).append(r_lin)
	Nightlies.from_rows({ host: LinuxX64, rows }).map(|r| r.id) == ["0.1.0"]
}
