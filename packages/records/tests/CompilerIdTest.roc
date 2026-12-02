import records.Id

CompilerIdTest :: [].{}

# W0 tests of packages/records/Id.roc, slice 267 (Registry R-IK9, R-IK4, Design Q650 D3, Q651, Q657). Expected values come from the R-IK9 table, computed with
# JavaScript BigInt as in research/release-id/idf.mjs (ver(c, x, y, z, p) = c << 59 + x << 47 + y << 34 + z << 9 + p), not from the code.

# R-IK9 code 0, R-IK4: the id of a nightly tag is unchanged. Live ids of D1 (2026-12-01): nightly-2026-11-27-f79ae91 is 5579422150289. 5566048545575 is the R-IK4 example of IdTest.
expect (Id.compiler_id("nightly-2026-11-27-f79ae91") == Ok(5579422150289)) and (Id.compiler_id("nightly-2026-November-27-f79ae91") == Ok(5579422150289)) and (Id.compiler_id("nightly-2026-11-13-03dce41") == Ok(5575408471617)) and (Id.compiler_id("nightly-2026-10-09-258ab27") == Ok(5566048545575))

# R-IK9 code 0: compiler_id and nightly_id agree on each nightly tag.
expect ["nightly-2026-11-27-f79ae91", "nightly-2024-02-29-abcdef0", "nightly-2026-October-09-258ab27"].map(Id.compiler_id) == ["nightly-2026-11-27-f79ae91", "nightly-2024-02-29-abcdef0", "nightly-2026-October-09-258ab27"].map(|t| Id.nightly_id(t).map_err(|_| NotACompiler))

# R-IK9 code 1: a final release X.Y.Z has P = 511. 0.1.0 is 1 << 59 + 1 << 34 + 511. 0.0.0 is 1 << 59 + 511. 26.1.0 is a year major.
expect (Id.compiler_id("0.1.0") == Ok(576460769483293183)) and (Id.compiler_id("0.1.1") == Ok(576460769483293695)) and (Id.compiler_id("0.0.0") == Ok(576460752303423999)) and (Id.compiler_id("26.1.0") == Ok(580119944180531711))

# R-IK9 code 1, P: the final 0.1.0 (P 511) is above each later prerelease of 0.1.0 (P = kind * 128 + number, the largest is rc 127: P 383, id 576460769483293055).
expect match Id.compiler_id("0.1.0") {
	Ok(id) => id > 576460769483293055 and id < 576460769483293695
	Err(_) => Bool.False
}

# R-IK9 code 1: the carries. The largest patch of 0.1 is below 0.2.0, the largest of 0.8191 is below 1.0.0.
expect (Id.compiler_id("0.1.33554431") == Ok(576460786663161855)) and (Id.compiler_id("0.2.0") == Ok(576460786663162367)) and (Id.compiler_id("0.8191.33554431") == Ok(576601489791778815)) and (Id.compiler_id("1.0.0") == Ok(576601489791779327))

# R-IK9 code 1: the top release 4095.8191.33554431 is 2^60 - 1, the last id of code 1.
expect Id.compiler_id("4095.8191.33554431") == Ok(1152921504606846975)

# R-IK9 codes 2 and 3, Q657: the twin `<tag>-safe` is the plain id + 2 << 59 (1152921504606846976). The top twin is 2^61 - 1.
expect (Id.compiler_id("nightly-2026-11-27-f79ae91-safe") == Ok(1152927084028997265)) and (Id.compiler_id("nightly-2026-November-27-f79ae91-safe") == Ok(1152927084028997265)) and (Id.compiler_id("0.1.0-safe") == Ok(1729382274090140159)) and (Id.compiler_id("4095.8191.33554431-safe") == Ok(2305843009213693951))

# R-IK9, Q657: twin = plain + (2 << 59) for each plain tag of the vectors.
plain : List(Str)
plain = ["nightly-1970-01-01-0000000", "nightly-2026-11-27-f79ae91", "nightly-3405-06-14-fffffff", "0.0.0", "0.1.0", "1.0.0", "4095.8191.33554431"]

expect plain.map(|t| Id.compiler_id("${t}-safe")) == plain.map(|t| Id.compiler_id(t).map_ok(|id| id + 1152921504606846976))

# R-IK9, R-IK4, B5 (Q651 A): the date range of a nightly is 1970-01-01 to 3405-06-14. Its first id is 0, its last 2^47 - 1.
expect (Id.compiler_id("nightly-1970-01-01-0000000") == Ok(0)) and (Id.compiler_id("nightly-3405-06-14-fffffff") == Ok(140737488355327))

# R-IK9, B5 (Q651 A): no date before 1970-01-01 and none from 3405-06-15 gives a nightly id. nightly_id too (R-IK9 last sentence).
out_of_range : List(Str)
out_of_range = ["nightly-1969-12-31-fffffff", "nightly-0000-01-01-0000000", "nightly-3405-06-15-0000000", "nightly-9999-12-31-0000000"]

expect out_of_range.map(Id.nightly_id) == out_of_range.map(|_| Err(NotANightly))

expect out_of_range.concat(out_of_range.map(|t| "${t}-safe")).map(Id.compiler_id) == out_of_range.concat(out_of_range).map(|_| Err(NotACompiler))

# R-IK9, Q650 D3, Q657: texts with no id. A `v`, a leading zero, a part over its bound, a prerelease (not in slice 267), another suffix or case, a twin of a twin,
# a part that overflows U64, a missing or extra part, a space or a sign.
bad : List(Str)
bad = [
	"",
	"v0.1.0",
	"01.1.0",
	"0.01.0",
	"0.1.00",
	"4096.0.0",
	"0.8192.0",
	"0.0.33554432",
	"99999999999999999999.0.0",
	"0.1",
	"0.1.0.0",
	"0.1.",
	".1.0",
	"0.1.0 ",
	"+0.1.0",
	"-0.1.0",
	"0.1.0-rc1",
	"0.1.0-rc.1",
	"0.1.0_RC1",
	"0.1.0+build",
	"0.1.0-rc1-safe",
	"0.1.0-safe-safe",
	"0.1.0-SAFE",
	"0.1.0-",
	"-safe",
	"safe",
	"nightly-2026-11-27-f79ae91-safe-x",
	"nightly-2026-11-27-f79ae91-SAFE",
	"nightly-2026-11-27-f79ae91-safe-safe",
	"nightly-2026-11-27-f79ae91safe",
	"nightly-2026-02-30-f79ae91-safe",
	"nightly-2026-11-27-F79AE91",
	"roc-lang/roc@0.1.0",
]

expect bad.map(Id.compiler_id) == bad.map(|_| Err(NotACompiler))

# R-IK9: the line of an id is its code, but code 14 is 14 << 12 + the sub number (bits 47 to 58).
expect [5579422150289, 0, 140737488355327].map(Id.line) == [0, 0, 0]

expect [576460769483293183, 1152921504606846975].map(Id.line) == [1, 1]

expect [1152927084028997265, 1729382274090140159, 2305843009213693951].map(Id.line) == [2, 3, 3]

# R-IK9 code 14: 14 << 59 + 7 << 47 + 20780 << 28 + 5 is in the line 14 * 4096 + 7. The last id of code 14 (15 << 59 - 1) is in the line 61439, and code 15 (2^63 - 1) is the line 15.
expect [8071441272755191813, 8646911284551352319, 9223372036854775807].map(Id.line) == [57351, 61439, 15]

# R-IK9 codes 16 to 31 (an id under 0): the shift is arithmetic, as in SQLite. -1 is in the line -1, the smallest I64 in the line -16.
expect [-1, -9223372036854775808].map(Id.line) == [-1, -16]
