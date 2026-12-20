## The fields of `package.toml` in a release archive (Registry R-MD1 to R-MD3, R-MD5, R-MD7; slice 320, docs/slices/320-package-toml.md, rules P3 to P12). Pure: no effect, no platform import.
## The bytes of the file come from the archive read (`ArchiveRead.meta_of`). The TOML parser is the package `roc-toml` (by release URL).
## The effects are in `worker/IngestRoutes.roc` (the write) and `worker/ReadRoutes.roc` (the read). The tests are `worker/tests/unit/PackageMetaTest.roc` (W0) and `worker/tests/cases/ingest/a320-*` (W2).
## STUB of the test agent: each function is `crash "todo"` until the code agent writes it.
PackageMeta :: [].{

	## P3: the most bytes of the file. A file with more bytes counts as absent (R-MD5). Equal to it passes.
	max_bytes : U64
	max_bytes = 16384

	## P7: the most bytes of `license` (R-MD1 table).
	license_bytes : U64
	license_bytes = 100

	## P8: the most bytes of `docs` (R-MD1 table).
	docs_bytes : U64
	docs_bytes = 500

	## The 4 fields of one file (P5 to P8). Each one is absent (`Err(None)`, `[]` for the tags) when the file, the key or the value is missing or not valid.
	Fields : { description : Try(Str, [None]), tags : List(Str), license : Try(Str, [None]), docs : Try(Str, [None]) }

	## P4 to P10: the fields of the bytes of a `package.toml`. Never fails: a fault of the file gives all fields absent, a fault of one value gives that field absent (R-MD5).
	of_bytes : List(U8) -> PackageMeta.Fields
	of_bytes = |_bytes| crash "todo"
}
