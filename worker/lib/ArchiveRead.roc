import tar.Tar
import records.Sorted
import header.Header
import header.PackageUrl
import base58.Base58
import records.Artifact
import records.Code
import Problem
import Reads
import PackageMeta

## The archive read of a package asset (Registry R-PU38, Design 2, R-GA2, R-PK5, R-PK8; slice 111). Pure: the steps of one read and their checks.
## `worker/Archive.roc` (`Archive.read!`) orders the effects: the HTTP read, `Native.Blake3` and `Native.ZstdStream`. The tests are W0 (`worker/tests/unit/ArchiveReadTest.roc`)
## and W2 (`worker/tests/cases/archive/`, through the test app `worker/archive-test.roc`).
##
## The state holds only the packed byte count, the tar reader, the header file `main.roc`, the paths, the entries of the nested headers (slice 314a), the first refusal (R-PU38 row 1),
## and the bytes of `package.toml` (slice 320, at most `max_meta_bytes`). It never holds a chunk, and never the bytes of another file.
##
## Path entries (slice 314a, docs/slices/314a-path-entries.md, Design Q723). `main.roc` can come after the files that it names, and the archive is read once. So:
##
## | `main.roc` in the read | Another file that ends with `.roc` |
## | --- | --- |
## | Not complete yet (`Unknown`) | At most 1 MiB: collected, its header is parsed, and only the entries or the fault are kept (`Nested`). Larger: only its size is kept |
## | Complete, with a path entry (`HasPath`) | The same |
## | Complete, with no path entry (`NoPath`: each release of before) | Not collected. What was kept is dropped |
##
## `finish` then walks from `main.roc` through the kept entries (`walk_paths`): breadth first, each file once, at most `max_nested` files.
##
## | Step | Function | Rule |
## | --- | --- | --- |
## | Before the body read | `check_length` of the `Content-Length` header | Row 2 |
## | Each packed chunk, before any other work on it | `count` with the chunk length. `Err(TooLarge)` stops the read at once: no more hash, no more decode. | Row 2 |
## | Each decoded chunk, while `reading` is true | `push`: the tar reader (`tar_limits`, `choose`), and for each member: the kind, `Tar.check_portable_path`, a duplicate key, a member below a file | Rows 5, 6, 7, 12, 17 |
## | A zstd error (push or close) | `unzip_failed` | Row 3 (`WindowTooLarge`), row 10 |
## | The end of the body | `finish` with the 32 digest bytes and the hash of the URL | Rows 4 to 7, R-RE1, R-RE19, R-RE20 |
##
## After a refusal of `push` or `unzip_failed`, `reading` is false: the effect code gives no more bytes to the zstd decoder and the tar reader, but it still reads the
## body to its end and gives each chunk to BLAKE3 and to `count` (row 4: "the header read can end early, but the hash reads to the end").
## The tar can also end (two zero blocks) before the body ends: `reading` stays true. `push` counts the bytes after the end (row 5) and checks that each of them is zero
## (row 6), but it does not give them to the tar reader (row 20, Design Q737: the bench measured 29 s of CPU for 1 GiB of them in the tar reader). The hash reads them (row 4).
##
## The order of the refusals that `finish` gives (row 9): a hash that is not the hash of the URL first, then the first refusal of the read, then the end
## check of the tar (`Tar.finish`), then no header file, then the header. `TooLarge` of `count` never reaches `finish`.
ArchiveRead :: {
	# The backing fields are private: the code agent can change them. The functions below are fixed.
	packed : U64,
	# Q441: the count of all decoded bytes given to `push` (members, headers, padding, the bytes after the tar end), kept between chunks.
	# Q737: it is also the offset in the decoded stream, because the tar reader gets each byte up to its end.
	decoded : U64,
	tar : Tar,
	header : Try(List(U8), [None]),
	# Only the paths below `targets/` (for `target_names`).
	paths : List(Str),
	# The path keys of the members, the file members (key to path), and the dirs above the members (key to the path of the first member below).
	seen : Set(Str),
	files : Dict(Str, Str),
	below : Dict(Str, Str),
	refused : Try(ArchiveRead.Refusal, [None]),
	# Slice 314a, P15: what the read knows of the path entries of `main.roc`.
	main : [Unknown, NoPath, HasPath],
	# What is known of each other `.roc` file, by its path (`clean`), and the bytes of entries that the nested headers had (`max_kept_bytes`).
	nested : Dict(Str, Nested),
	kept : U64,
	# Slice 320: the bytes of `package.toml`, at most `max_meta_bytes`. Empty: no file.
	meta : List(U8),
}.{

	## Row 2: the most bytes of the `.tar.zst` asset. 100 MB is 100,000,000 bytes (row 15).
	max_packed_bytes : U64
	max_packed_bytes = 100000000

	## Row 3: the largest zstd window, the hard limit of `Native.ZstdStream` (its default). `Archive.read!` opens the stream with `open!` (the default limit).
	max_window_bytes : U64
	max_window_bytes = 8388608

	## Row 5: the sum of the member sizes (512 MiB, Design Q737: equal to `max_decoded_bytes`, because the members are a part of the decoded bytes), the members,
	## the bytes of one path (as `roc unbundle`), and the header file (1 MiB).
	max_unpacked_bytes : U64
	max_unpacked_bytes = 536870912

	max_members : U64
	max_members = 10000

	max_path_bytes : U64
	max_path_bytes = 255

	max_header_bytes : U64
	max_header_bytes = 1048576

	## Q441, Q737, row 5: the most decoded bytes of one read, all of them (members, headers, padding and the bytes after the tar end): 512 MiB, the limit of roc for a bundle
	## that it downloads or unbundles (`base.max_bundle_expanded_bytes`), which counts the same bytes. Over it: `TooLargeUnpacked(max_decoded_bytes)`. Equal to it passes.
	max_decoded_bytes : U64
	max_decoded_bytes = 536870912

	## Slice 123 (platform 0.0.3): the most output bytes of one `Native.ZstdStream.feed!` call, so a chunk with a high ratio (a long run of zeros) never makes a list of more than this.
	## 64 KiB, the size of a `Body.chunk!` chunk.
	feed_bytes : U64
	feed_bytes = 65536

	## Slice 314a, P8: the most nested headers of one bundle. `main.roc` is not one of them, and a file counts once.
	max_nested : U64
	max_nested = 32

	## Slice 320, P2, P3: the member `package.toml` at the archive root is collected up to this many bytes (16 KiB, R-MD5). A larger file is skipped, not refused.
	max_meta_bytes : U64
	max_meta_bytes = 16384

	## Slice 320, P2: the member path of the metadata file (R-MD2): the exact path, at the archive root.
	meta_path : Str
	meta_path = "package.toml"

	## Row 7: the header file is the member `main.roc` at the archive root.
	header_path : Str
	header_path = "main.roc"

	## Why the asset is not a candidate (R-PU6). `problem` gives the problem of each.
	Refusal : [
		# Row 2. `from`: the `Content-Length` header (before the read) or the count of the bytes read (at the chunk that went over the limit).
		TooLarge({ bytes : U64, from : [ContentLength, Count] }),
		# Row 2: a `Content-Length` of digits over the U64 range. The payload is the header text as sent.
		TooLargeHeader(Str),
		# Row 3
		WindowTooLarge,
		# Row 10: the other zstd errors of `Native.ZstdStream`
		BadZstd([BadFrame, Truncated, Unsupported, OutputLimit]),
		# Row 5, Q441: the decoded bytes of the read (all of them) are over the limit. The payload is the limit (`max_decoded_bytes`).
		TooLargeUnpacked(U64),
		# Rows 5 and 6: a limit or a strict error of roc-tar
		BadTar(Tar.Error),
		# Row 6: a path that `Tar.check_portable_path` refuses
		BadPath({ path : Str, problem : [EmptyPath, TooLong, Absolute, DriveLetter, ParentDir, DotPart, ReservedName, EndsWithSpace, EndsWithPeriod, ReservedChar(U8), Backslash] }),
		# Rows 6, 12: a member that is not a file (type `0` or NUL) or a dir (type `5`). roc-tar gives `File` also for type `7` (contiguous): that member is
		# `NotAFile({ path, kind: Other('7') })` (roc-tar 0.0.2 gives the type byte as `entry.type_byte`).
		NotAFile({ path : Str, kind : Tar.Kind }),
		# Row 17: a member whose `path_key` is the key of a member before it. The payload is the path of the later member, as in the archive.
		Duplicate(Str),
		# Row 17: a member below a file member: `path` is the member below (the file `a` and the member `a/b`, in any order), `file` is the file. Paths as in the archive.
		UnderFile({ path : Str, file : Str }),
		# Row 7: no member `main.roc`
		NoHeader,
		# Rows 7, 16, Design R-PK5: `main.roc` is not UTF-8, or `Header.parse` refuses it. An app with no platform is accepted (row 16).
		BadHeader([NotUtf8, NoHeader, BadHeader(U64)]),
		# Row 14: a `deps` entry that does not start with `https://`, that `PackageUrl.parse` refuses (except `NoVersion`), or whose hash is not base58 of 32 bytes.
		BadDep({ alias : Str, url : Str }),
		# Row 13, Design Q400: 2 or more platform entries in the header (roc refuses them: `multiple_platforms`). The payload is the aliases of the platform entries, in header order.
		MultiplePlatforms(List(Str)),
		# Row 4
		HashMismatch({ expected : Str, actual : Str }),
		# Slice 314a, P15: the entries of the nested headers have more bytes than the limit. The payload is the limit.
		KeptOver(U64),
		# Slice 314a, P2 to P5, P8, P9: a path entry that does not hold. `holder` is the file that has the entry, `value` is the text as written.
		PathEntry({ holder : Str, alias : Str, value : Str, why : ArchiveRead.PathWhy }),
		# Slice 314a, P6: the nested header `holder` has a URL that `main.roc` does not have.
		HiddenUrl({ holder : Str, alias : Str, url : Str }),
		# Slice 314a, P6 (Q314a-4): an entry of the nested header `holder` with an empty value. The text is that of `BadDep`.
		BadNestedDep({ holder : Str, alias : Str, url : Str }),
	]

	## Slice 314a: the failed condition of a path entry. The payload `path` is the resolved member path.
	PathWhy : [
		# P5
		PlatformWord,
		# P2
		Fault(ArchiveRead.PathFault),
		# P3
		Missing(Str),
		Directory(Str),
		# P4: the name, then P9: the size, then P4: the header
		NotRoc(Str),
		TooBig({ path : Str, bytes : U64 }),
		NotPackage({ path : Str, kind : [App, Platform] }),
		NoPackage({ path : Str, err : [NotUtf8, NoHeader, BadHeader(U64)] }),
		# P8
		TooMany,
	]

	## The fields of the header (R-RE1, R-RE19, R-AP49, row 13). `exposed` is empty for an app. `platform_hash` is the hash of the platform URL of an app (`None` for an app
	## with no platform, row 16, and for a package and a platform). `roc_pin` is the value of the entry `roc`. `deps` has one item for each other entry, in header order:
	## not the platform entry of an app, not `roc`. A platform entry of a package or a platform header is a `deps` item with `is_platform` `true` (row 13, R-AP81). Each other dep has `false`. Two or more platform entries (any kind) are `MultiplePlatforms`.
	Fields : { kind : Code.Kind, exposed : List(Str), platform_hash : Try(Str, [None]), roc_pin : Try(Str, [None]), deps : List(Artifact.Dep) }

	## The limits of the tar reader (row 5): `max_members`, `max_path_bytes`, `max_unpacked_bytes` as `max_total_size`. The other limits are the defaults of roc-tar.
	## Slice 314a: `max_collect_bytes` is the sum of the sizes of all collected files, not the memory (the reader drops each file before the next). Its default (16 MiB) would refuse a bundle with
	## more `.roc` text than that before `main.roc`, so it is `max_unpacked_bytes` too.
	tar_limits : Tar.Limits
	tar_limits = Tar.Limits.{ max_members: 10000, max_path_bytes: 255, max_total_size: max_unpacked_bytes, max_collect_bytes: max_unpacked_bytes }

	## The choice of the tar reader for each member: `Collect(max_header_bytes)` for a file whose path key with no case fold is `main.roc` (row 17:
	## `main.roc`, `main.roc/` is a dir, `MAIN.ROC` is not the header), and for each other file that `collect_choice` collects (slice 314a). `Skip` for each other member.
	## `known` is the state before the chunk, so it can be older than the member: then the reader collects a file too many, never one too few, and `on_event` decides with the state of now.
	choose : { main : [Unknown, NoPath, HasPath], kept : U64 }, Tar.Entry -> Tar.Action
	choose = |known, entry| {
		if entry.kind != File {
			return Skip
		}
		name = clean(entry.path)
		if name == header_path {
			return Collect(max_header_bytes)
		}
		# Slice 320: the exact path. In each state of `main`: the file can come after `main.roc`. A larger file is no error of the tar reader.
		if entry.path == meta_path {
			return if (entry.size <= max_meta_bytes) Collect(max_meta_bytes) else Skip
		}
		match collect_choice({ name, size: entry.size, main: known.main, kept: known.kept, limit: max_kept_bytes }) {
			Collect => Collect(max_header_bytes)
			Skip => Skip
		}
	}

	## Slice 320, P3 to P12: the fields of the `package.toml` that the read has seen. No file, or a file that is not complete in the state: all fields absent. It does not depend on the order of the members or the size of the chunks.
	## The parse is here and not in `push`: the caller calls it after `finish`, so only bytes with the right hash are parsed (row 4).
	meta_of : ArchiveRead -> PackageMeta.Fields
	meta_of = |state| PackageMeta.of_bytes(state.meta)

	## Slice 322: all keys of the `package.toml` that the read has seen (`PackageMeta.read`). `file_of(state).fields == meta_of(state)`.
	file_of : ArchiveRead -> PackageMeta.File
	file_of = |state| PackageMeta.read(state.meta)

	## The state before the first chunk.
	empty : () -> ArchiveRead
	empty = || {
		packed: 0,
		decoded: 0,
		tar: Tar.new(tar_limits),
		header: Err(None),
		paths: [],
		seen: Set.empty(),
		files: Dict.empty(),
		below: Dict.empty(),
		refused: Err(None),
		main: Unknown,
		nested: Dict.empty(),
		kept: 0,
		meta: [],
	}

	## Slice 313a, J14 and slice 314a: the state before the first chunk of a kind read (`Archive.read_kind!`). It collects only `main.roc`, and a `package.toml` before it (at most 16 KiB, never parsed): a kind read checks no path entry.
	empty_kind : () -> ArchiveRead
	empty_kind = || { ..empty(), main: NoPath }

	## The hash text of an asset URL: the last path segment with no `.tar.zst` (Design 2). `NoHash` when the URL has no such segment.
	url_hash : Str -> Try(Str, [NoHash])
	url_hash = |url| {
		last = url.split_on("/").last() ?? ""
		# Slice 273b: the trailing base58 run, with no file prefix.
		hash = PackageUrl.parse("https://h/1.0.0/${last}").map_ok(|p| p.hash()) ?? ""
		if (last.ends_with(".tar.zst") and hash != "") Ok(hash) else Err(NoHash)
	}

	## Slice 314a, P2 (docs/slices/314a-path-entries.md, condition 1): why a path entry is not a path inside the bundle. `DriveLetter`: the path starts with a letter and `:` (it wins for `C:\x`).
	## `Absolute`: the path starts with `/`. `Backslash`: the path has a `\`. `Leaves`: after `.` and `..` are resolved from the directory of the header file, a `..` goes above the root of the bundle.
	PathFault : [Absolute, Leaves, Backslash, DriveLetter]

	## Slice 314a, P2 (condition 1): the member path that the entry `value` names, from the header file `from` (a member path such as `main.roc` or `a/b/main.roc`).
	## The result has `/` between its parts, and has no `.` part and no `..` part. Pure: it never looks at the archive.
	resolve_path : Str, Str -> Try(Str, ArchiveRead.PathFault)
	resolve_path = |from, value| {
		match value.to_utf8() {
			[c, ':', ..] if (c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') => return Err(DriveLetter)
			['/', ..] => return Err(Absolute)
			bytes => if bytes.contains('\\') {
				return Err(Backslash)
			}
		}
		var $out = parts(from).drop_last(1)
		for part in parts(value) {
			if part == ".." {
				if $out.is_empty() {
					return Err(Leaves)
				}
				$out = $out.drop_last(1)
			} else if part != "." {
				$out = $out.append(part)
			}
		}
		Ok(Str.join_with($out, "/"))
	}

	## Slice 314a, P15 (answer Q314a-1): the most bytes of kept entries (alias and value text of all collected nested headers): 8 MiB.
	max_kept_bytes : U64
	max_kept_bytes = 8388608

	## Slice 314a, P15: the choice for a file member that is not `main.roc`. `main` is what the read knows: `Unknown` (`main.roc` is not complete yet), `NoPath` (complete, no path entry), `HasPath`.
	## `Collect` only for a name that ends with `.roc`, a `size` of at most `max_header_bytes`, `main` that is not `NoPath`, and `kept` not over `limit` (the parameter is `max_kept_bytes` in the real read).
	## `kept` equal to `limit` still collects: the entries of the next file can go over the limit, and the reader must see it.
	collect_choice : { name : Str, size : U64, main : [Unknown, NoPath, HasPath], kept : U64, limit : U64 } -> [Skip, Collect]
	collect_choice = |m| if (m.main != NoPath and m.name.ends_with(".roc") and m.size <= max_header_bytes and m.kept <= m.limit) Collect else Skip

	## Slice 314a, P15: the verdict at the end of the read. `offered` is the bytes of entries that the nested headers had (the reader kept no more than `limit`). Over `limit` with a path entry in `main.roc`:
	## `Err(KeptOver(limit))`. With no path entry in `main.roc` it has no effect.
	kept_verdict : U64, U64, Bool -> Try({}, ArchiveRead.Refusal)
	kept_verdict = |offered, limit, has_path| if (has_path and offered > limit) Err(KeptOver(limit)) else Ok({})

	## Row 2, before the read: the value of `Content-Length`. No header passes (the count still applies). A value of decimal digits over `max_packed_bytes` is
	## `TooLarge({ bytes, from: ContentLength })`. A value that is not decimal digits passes (proposal: workerd checks the framing; the count still applies).
	check_length : Try(Str, [NotFound]) -> Try({}, ArchiveRead.Refusal)
	check_length = |value| match value {
		Ok(text) if text != "" and text.to_utf8().all(|b| b >= '0' and b <= '9') => {
			# A run of digits that does not fit in a U64 is over the limit too.
			match U64.from_str(text) {
				Ok(bytes) => if (bytes > max_packed_bytes) Err(TooLarge({ bytes, from: ContentLength })) else Ok({})
				Err(_) => Err(TooLargeHeader(text))
			}
		}

		_ => Ok({})
	}

	## Row 2, while the read goes on: add the bytes of one packed chunk. Over `max_packed_bytes` in all is `TooLarge({ bytes: <the new total>, from: Count })`.
	count : ArchiveRead, U64 -> Try(ArchiveRead, ArchiveRead.Refusal)
	count = |state, bytes| {
		total = state.packed + bytes
		if (total > max_packed_bytes) Err(TooLarge({ bytes: total, from: Count })) else Ok({ ..state, packed: total })
	}

	## True while no refusal is kept: the effect code gives the decoded bytes to `push` only then.
	reading : ArchiveRead -> Bool
	reading = |state| state.refused.is_err()

	## Give decoded bytes (any size, also empty) to the tar reader. For each member (`Entry` event), in this order: a kind that is not `File` or `Dir`, or type `7`,
	## is `NotAFile` (row 12); a path that `Tar.check_portable_path` refuses is `BadPath`; a `path_key` seen before is `Duplicate`; a member below a file, or a file
	## above a member seen before, is `UnderFile` (row 17). An error of `Tar.push` is `BadTar`.
	## The first refusal is kept, and the state reads no more bytes. The `Content` of `main.roc` is the header file. The `Content` of another file is a nested header (`on_nested`, slice 314a).
	## Q441: the bytes are counted first, all of them, with the count kept in the state between calls. A total over `max_decoded_bytes` is `TooLargeUnpacked`:
	## the tar reader never gets the chunk that crosses the limit, and the state reads no more.
	## Q737, row 20: after the end of the tar (two zero blocks), the tar reader gets no more bytes. A byte that is not zero is `BadTar(DataAfterEnd)`, with its offset
	## in the decoded stream, as roc-tar gives it. A chunk with the end blocks and bytes after them goes to the tar reader whole.
	push : ArchiveRead, List(U8) -> ArchiveRead
	push = |state, bytes| {
		if !reading(state) {
			return state
		}
		total = state.decoded + bytes.len()
		if total > max_decoded_bytes {
			return { ..state, decoded: total, refused: Ok(TooLargeUnpacked(max_decoded_bytes)) }
		}
		ended = match state.tar.finish() {
			Ok(summary) => summary.end == TwoZeroBlocks
			Err(_) => Bool.False
		}
		if !ended {
			return tar_push({ ..state, decoded: total }, bytes)
		}
		# Q737: `find_first_index` was the fastest check that was measured (the W0 run 10 s, against 31 s for a list compare with a constant list of 64 KiB zeros;
		# W2 `pu38-zero-run` 0.8 s, against 1.0 s).
		match bytes.find_first_index(|b| b != 0) {
			Err(NotFound) => { ..state, decoded: total }
			Ok(k) => { ..state, decoded: total, refused: Ok(BadTar(DataAfterEnd({ offset: state.decoded + k }))) }
		}
	}

	# The tar reader part of `push`. The bytes are counted already.
	tar_push : ArchiveRead, List(U8) -> ArchiveRead
	tar_push = |state, bytes| {
		if !reading(state) {
			return state
		}
		known = { main: state.main, kept: state.kept }
		match state.tar.push(bytes, |entry| choose(known, entry)) {
			Ok((tar, events)) => {
				next = { ..state, tar }
				events.fold(next, |s, event| if (reading(s)) on_event(s, event) else s)
			}

			# roc-tar gives no events before its error. A second read in blocks of 512 bytes gives the members before the error,
			# so that the first refusal is in stream order (row 9) for each chunk size.
			Err(_) if bytes.len() > 512 => bytes.chunks_of(512).fold(state, |s, piece| tar_push(s, piece))
			Err(e) => { ..state, refused: Ok(BadTar(e)) }
		}
	}

	## Keep a zstd error of `Native.ZstdStream.push!` or `close!`: `WindowTooLarge` (row 3), else `BadZstd`. A refusal kept before stays.
	unzip_failed : ArchiveRead, [OutputLimit, WindowTooLarge, BadFrame, Truncated, Unsupported] -> ArchiveRead
	unzip_failed = |state, err| {
		refusal = match err {
			WindowTooLarge => WindowTooLarge
			OutputLimit => BadZstd(OutputLimit)
			BadFrame => BadZstd(BadFrame)
			Truncated => BadZstd(Truncated)
			Unsupported => BadZstd(Unsupported)
		}
		if (reading(state)) { ..state, refused: Ok(refusal) } else state
	}

	## The end of the read: the 32 bytes of the BLAKE3 digest and the hash of the URL. The order of the checks is in the module comment.
	## `Ok` gives the artifact record: `hash` (the hash of the URL), `size` (the packed byte count), the `Fields`, and `target_names`.
	finish : ArchiveRead, List(U8), Str -> Try(Artifact.Row, ArchiveRead.Refusal)
	finish = |state, digest, hash| {
		actual = Base58.encode_hash(digest) ?? ""
		if actual != hash {
			return Err(HashMismatch({ expected: hash, actual }))
		}
		match state.refused {
			Ok(refusal) => return Err(refusal)
			Err(None) => {}
		}
		_ = state.tar.finish() ? BadTar
		header = state.header ? |_| NoHeader
		if state.main == HasPath {
			# Slice 314a: the limit first (over it the kept entries are not complete), then the walk.
			kept_verdict(state.kept, max_kept_bytes, Bool.True)?
			walk_paths(state, header)?
		}
		fields = header_fields(header)?
		Ok({
			hash,
			kind: fields.kind,
			exposed: fields.exposed,
			platform_hash: fields.platform_hash,
			roc_pin: fields.roc_pin,
			size: state.packed,
			deps: fields.deps,
			target_names: target_names(fields.kind, state.paths),
		})
	}

	## Slice 313a, J14 (Q313-5): true when the header file `main.roc` is complete in the state (its member has all its bytes). Then `Archive.read_kind!` stops the zstd and the tar work and goes on with BLAKE3 only.
	header_seen : ArchiveRead -> Bool
	header_seen = |state| state.header.is_ok()

	## Slice 313a, J14 (Q313-5): the kind of the bytes of `main.roc`, the first keyword only. No check of the deps, the pin, the platform entry or a path entry (an app is never a dependency; its own ingest checks them).
	## Not UTF-8, no header, a header that does not parse: the same refusals as `header_fields` (`BadHeader`).
	kind_of_header : List(U8) -> Try(Code.Kind, ArchiveRead.Refusal)
	kind_of_header = |bytes| {
		header = parse_header(bytes) ? BadHeader
		match header.kind() {
			App => Ok(App)
			Package => Ok(Package)
			Platform(_) => Ok(Platform)
		}
	}

	## Slice 313a, J14: the end of a kind read. The hash of the whole download is checked first (as `finish`). A complete `main.roc` gives its kind (a later refusal of the same chunk does not count: the result must not depend on the chunk size).
	## No complete `main.roc`: the refusal kept, else `NoHeader`. The tar end (`Tar.finish`) is not checked: the read stops after the header.
	finish_kind : ArchiveRead, List(U8), Str -> Try(Code.Kind, ArchiveRead.Refusal)
	finish_kind = |state, digest, hash| {
		actual = Base58.encode_hash(digest) ?? ""
		if actual != hash {
			return Err(HashMismatch({ expected: hash, actual }))
		}
		match state.header {
			Ok(bytes) => kind_of_header(bytes)
			Err(None) => match state.refused {
				Ok(refusal) => Err(refusal)
				Err(None) => Err(NoHeader)
			}
		}
	}

	## Row 7, R-PK5, R-RE1, R-RE19, R-AP49: the fields of the bytes of `main.roc`, with `Header.parse` of roc-app-header and `PackageUrl.parse` for each dep.
	## A dep URL that `PackageUrl.parse` reads gives the group `url_form`, the series and the version `X.Y.Z`. A URL with no version (`NoVersion`) gives the group of
	## R-AP49 (the URL with no scheme and no last segment), and no series and no version. Row 14: a dep that does not start with `https://`, each other error of
	## `PackageUrl.parse`, and a hash text that `Reads.hash_of_text` refuses (short, bad, or padded) are `BadDep`.
	## Slice 314a, P1: a path entry (`is_path`) gives no field: no `deps` row, no `platform_hash`. Its conditions are not checked here: they need the other files (`finish`, `walk_paths`).
	header_fields : List(U8) -> Try(ArchiveRead.Fields, ArchiveRead.Refusal)
	header_fields = |bytes| {
		header = parse_header(bytes) ? BadHeader
		kind = match header.kind() {
			App => App
			Package => Package
			Platform(_) => Platform
		}
		var $platform_hash = Err(None)
		var $roc_pin = Err(None)
		var $deps = []
		var $platforms = []
		for entry in header.entries() {
			if entry.name == "roc" and !entry.is_platform {
				$roc_pin = Ok(entry.value)
			} else if is_path(entry.value) {
				{}
			} else if entry.is_platform and kind == App {
				# Row 18: the platform URL of an app gets the checks of a dep (row 14).
				$platform_hash = Ok(dep_of(entry.name, entry.value, entry.is_platform)?.hash)
			} else {
				$deps = $deps.append(dep_of(entry.name, entry.value, entry.is_platform)?)
			}
			if entry.is_platform {
				$platforms = $platforms.append(entry.name)
			}
		}
		if $platforms.len() >= 2 {
			return Err(MultiplePlatforms($platforms))
		}
		exposed = if (kind == App) [] else header.exposed()
		Ok({ kind, exposed, platform_hash: $platform_hash, roc_pin: $roc_pin, deps: $deps })
	}

	## Row 17: the key of a member path: the parts between `/` with no empty part, joined by `/`, each ASCII `A` to `Z` as `a` to `z`. `a//b`, `a/b/` and `A/B` have the key `a/b`.
	path_key : Str -> Str
	path_key = |path| Str.join_with(parts(path), "/").with_ascii_lowercased()

	## R-RE20, R-IK7: the target names of a platform: for each path `targets/<name>/<more>`, the `<name>` when it matches `[a-z0-9]{1,32}`
	## (`Code.is_new_target_name`, or a known target). Distinct, sorted by bytes. Empty for an app and a package. A name that does not match (`macos-sysroot`) is skipped (row 11).
	target_names : Code.Kind, List(Str) -> List(Str)
	target_names = |kind, paths| {
		if kind != Platform {
			return []
		}
		names = paths.fold(
			Set.empty(),
			|set, path| match target_of(path) {
				Ok(name) => set.insert(name)
				Err(None) => set
			},
		)
		Sorted.sort_with(names.to_list(), Artifact.compare)
	}

	## The problem of a refusal (R-AP21): 422 `not-a-candidate` with the `detail` of the slice file (section 5) for each refusal. `HashMismatch` too (row 8).
	problem : ArchiveRead.Refusal -> Problem
	problem = |refusal| Problem.new(NotACandidate, detail(refusal))

	## The problem of a failed asset read: 502 `upstream` (a proposal; slice 112 can map a 404 in another way).
	upstream_problem : [Status(U16), NoAnswer, BodyRead] -> Problem
	upstream_problem = |err| {
		text = match err {
			Status(status) => "the asset read failed with status ${status.to_str()}"
			NoAnswer => "the asset read failed: no answer"
			BodyRead => "the asset read failed: the body stopped"
		}
		Problem.new(Upstream, text)
	}
}

# The parts of a path between `/`, with no empty part (row 17).
parts : Str -> List(Str)
parts = |path| path.split_on("/").keep_if(|part| part != "")

# A member path with no empty part, in the case of the archive: `a//b` and `a/b/` are `a/b`.
clean : Str -> Str
clean = |path| Str.join_with(parts(path), "/")

# Slice 314a, section 2: the value of a path entry has no `://` and is not empty.
is_path : Str -> Bool
is_path = |value| value != "" and !value.contains("://")

# The header of the bytes of a file (rows 7, 16).
parse_header : List(U8) -> Try(Header, [NotUtf8, NoHeader, BadHeader(U64)])
parse_header = |bytes| {
	text = Str.from_utf8(bytes) ? |_| NotUtf8
	match Header.parse(text) {
		Ok(h) => Ok(h)
		Err(NoHeader) => Err(NoHeader)
		Err(BadHeader({ offset })) => Err(BadHeader(offset))
	}
}

# The keys of the dirs above a key: `a/b/c` gives `a` and `a/b`.
above : Str -> List(Str)
above = |key| {
	ps = key.split_on("/")
	var $dirs = []
	for n in 1.U64..<ps.len() {
		$dirs = $dirs.append(Str.join_with(ps.take_first(n), "/"))
	}
	$dirs
}

# The checks of one event of the tar reader (rows 6, 12, 17).
on_event : ArchiveRead, Tar.Event -> ArchiveRead
on_event = |state, event| match event {
	Content(entry, data) => {
		name = clean(entry.path)
		if name == ArchiveRead.header_path {
			on_main(state, data)
		} else if entry.path == ArchiveRead.meta_path {
			{ ..state, meta: data }
		} else {
			on_nested(state, name, data)
		}
	}
	Entry(entry) => match check_member(state, entry) {
		Ok(next) => next
		Err(refusal) => { ..state, refused: Ok(refusal) }
	}
}

check_member : ArchiveRead, Tar.Entry -> Try(ArchiveRead, ArchiveRead.Refusal)
check_member = |state, entry| {
	path = entry.path
	# roc-tar gives `File` also for type 7 (contiguous). The type byte of the header is `entry.type_byte` since roc-tar 0.0.2 (row 12).
	# `Tar.roc_accepts` is not used: it accepts a symbolic link with a safe target, and row 12 refuses each symbolic link.
	kind = if (entry.kind == File and entry.type_byte == '7') Other('7') else entry.kind
	match kind {
		File | Dir => {}
		_ => return Err(NotAFile({ path, kind }))
	}
	Tar.check_portable_path(path) ? |problem| BadPath({ path, problem })
	key = ArchiveRead.path_key(path)
	if state.seen.contains(key) {
		return Err(Duplicate(path))
	}
	dirs = above(key)
	for dir in dirs {
		match state.files.get(dir) {
			Ok(file) => return Err(UnderFile({ path, file }))
			Err(_) => {}
		}
	}
	is_file = kind == File
	if is_file {
		match state.below.get(key) {
			Ok(under) => return Err(UnderFile({ path: under, file: path }))
			Err(_) => {}
		}
	}
	# Slice 314a, P9: the size of a `.roc` file that is too large for a header (`main.roc` of that size is an error of the tar reader).
	name = clean(path)
	too_big = is_file and entry.size > ArchiveRead.max_header_bytes and state.main != NoPath and name.ends_with(".roc")
	Ok({
		..state,
		nested: if (too_big) state.nested.insert(name, TooBig(entry.size)) else state.nested,
		seen: state.seen.insert(key),
		files: if (is_file) state.files.insert(key, path) else state.files,
		below: dirs.fold(state.below, |d, dir| if (d.contains(dir)) d else d.insert(dir, path)),
		paths: if (path.starts_with("targets/")) state.paths.append(path) else state.paths,
	})
}

# ---- the path entries (slice 314a, docs/slices/314a-path-entries.md, Design Q723) ----

# What the read keeps of a `.roc` file that is not `main.roc`. `Entries`: the packed entries (`pack`) of a `package` header. `TooBig`: the size of a file over `max_header_bytes`, which is not collected (P9).
Nested : [Entries(List(U8)), TooBig(U64), NotPackage([App, Platform]), NoPackage([NotUtf8, NoHeader, BadHeader(U64)])]

# One entry of a header, as `pack` keeps it.
PathItem : { name : Str, value : Str, is_platform : Bool }

# `main.roc` is complete: is there a path entry? With none, what was kept is dropped and nothing more is collected. A header that does not parse has none (`finish` refuses it).
# A kind read starts with `NoPath` (`empty_kind`) and looks at no entry.
on_main : ArchiveRead, List(U8) -> ArchiveRead
on_main = |state, data| {
	with_header = { ..state, header: Ok(data) }
	if state.main == NoPath {
		return with_header
	}
	has_path = match parse_header(data) {
		Ok(h) => h.entries().any(|e| !is_pin(e.name, e.is_platform) and is_path(e.value))
		Err(_) => Bool.False
	}
	if (has_path) { ..with_header, main: HasPath } else { ..with_header, main: NoPath, nested: Dict.empty(), kept: 0 }
}

# A collected file that is not `main.roc`: keep its entries or its fault (P15). `kept` counts the entries of all nested headers until it is over the limit, so the result does not depend on their order.
# Over the limit the kept entries are dropped: `kept_verdict` refuses, or `main.roc` has no path entry.
on_nested : ArchiveRead, Str, List(U8) -> ArchiveRead
on_nested = |state, name, data| {
	if state.main == NoPath or state.kept > ArchiveRead.max_kept_bytes {
		return state
	}
	keep = |fact| { ..state, nested: state.nested.insert(name, fact) }
	match parse_header(data) {
		Err(err) => keep(NoPackage(err))
		Ok(h) => match h.kind() {
			App => keep(NotPackage(App))
			Platform(_) => keep(NotPackage(Platform))
			Package => {
				entries = h.entries()
				kept = state.kept + entries.fold(0.U64, |n, e| n + e.name.count_utf8_bytes() + e.value.count_utf8_bytes())
				if (kept > ArchiveRead.max_kept_bytes) { ..state, nested: Dict.empty(), kept } else { ..state, nested: state.nested.insert(name, Entries(pack(entries.map(|e| { name: e.name, value: e.value, is_platform: e.is_platform })))), kept }
			}
		}
	}
}

# The entries in one new list of bytes: for each entry the name, 0xFE (a `platform` entry) or 0xFF, the value, 0xFF. These bytes are never in UTF-8 text.
# A list of records would keep the bytes of the file (the texts of a header are slices of it), and takes about 30 bytes for an entry of 1 byte, so 8 MiB of entries would not fit in the isolate.
pack : List(PathItem) -> List(U8)
pack = |entries| {
	size = entries.fold(0.U64, |n, e| n + e.name.count_utf8_bytes() + e.value.count_utf8_bytes() + 2)
	var $out = List.with_capacity(size)
	for e in entries {
		$out = $out.concat(e.name.to_utf8()).append(if (e.is_platform) 0xFE else 0xFF).concat(e.value.to_utf8()).append(0xFF)
	}
	$out
}

unpack : List(U8) -> List(PathItem)
unpack = |bytes| {
	text = |start, end| Str.from_utf8_lossy(bytes.sublist({ start, len: end - start }))
	var $items = []
	var $start = 0
	var $mid = Err(None)
	var $i = 0
	for b in bytes {
		if b >= 0xFE {
			match $mid {
				Err(None) => {
					$mid = Ok({ at: $i, is_platform: b == 0xFE })
				}
				Ok({ at, is_platform }) => {
					$items = $items.append({ name: text($start, at), value: text(at + 1, $i), is_platform })
					$mid = Err(None)
					$start = $i + 1
				}
			}
		}
		$i = $i + 1
	}
	$items
}

# The entry `roc` is a compiler pin (row 13), not a package.
is_pin : Str, Bool -> Bool
is_pin = |name, is_platform| name == "roc" and !is_platform

# The files that the walk knows, in the order in which they are named (the queue), and the same as a set.
Walk : { queue : List(Str), named : Set(Str) }

# P2 to P9: the walk from the header of `main.roc`, breadth first: the entries of `main.roc` in header order, then the entries of each named file. The first fault wins (P7).
# A URL entry of `main.roc` is checked at its place (row 14). Each file is in the queue once, and the queue has at most `max_nested` files, so the walk ends.
walk_paths : ArchiveRead, List(U8) -> Try({}, ArchiveRead.Refusal)
walk_paths = |state, main_bytes| {
	main = parse_header(main_bytes) ? BadHeader
	main_kind = match main.kind() {
		App => App
		Package => Package
		Platform(_) => Platform
	}
	var $urls = Set.empty()
	var $walk = { queue: [], named: Set.empty() }
	for e in main.entries() {
		if is_pin(e.name, e.is_platform) {
			{}
		} else if is_path(e.value) {
			$walk = name_file(state, main_kind, $walk, ArchiveRead.header_path, { name: e.name, value: e.value, is_platform: e.is_platform })?
		} else {
			_ = dep_of(e.name, e.value, e.is_platform)?
			# P6: only a dep or the platform counts. A URL in the entry `roc` of `main.roc` is no dep, so `tln` does not see it.
			$urls = $urls.insert(e.value)
		}
	}
	var $i = 0
	while $i < $walk.queue.len() {
		holder = $walk.queue.get($i) ?? ""
		entries = match state.nested.get(holder) {
			Ok(Entries(bytes)) => unpack(bytes)
			_ => []
		}
		for e in entries {
			if e.value.contains("://") {
				if !$urls.contains(e.value) {
					return Err(HiddenUrl({ holder, alias: e.name, url: e.value }))
				}
			} else if is_pin(e.name, e.is_platform) {
				{}
			} else if e.value == "" {
				return Err(BadNestedDep({ holder, alias: e.name, url: e.value }))
			} else {
				$walk = name_file(state, main_kind, $walk, holder, e)?
			}
		}
		$i = $i + 1
	}
	Ok({})
}

# One path entry of the header file `holder`, in the order P5, P2, P3, P4 (the name), P9, P4 (the header), P8. A new file goes to the end of the queue.
name_file : ArchiveRead, Code.Kind, Walk, Str, PathItem -> Try(Walk, ArchiveRead.Refusal)
name_file = |state, main_kind, walk, holder, e| {
	bad = |why| PathEntry({ holder, alias: e.name, value: e.value, why })
	if e.is_platform {
		return Err(bad(PlatformWord))
	}
	path = ArchiveRead.resolve_path(holder, e.value) ? |fault| bad(Fault(fault))
	if walk.named.contains(path) {
		return Ok(walk)
	}
	key = ArchiveRead.path_key(path)
	match state.files.get(key) {
		# The name is exact: the key folds the case.
		Ok(member) => if clean(member) != path {
			return Err(bad(Missing(path)))
		}
		Err(_) => return Err(bad(if (path == "" or state.seen.contains(key) or state.below.contains(key)) Directory(if (path == "") "." else path) else Missing(path)))
	}
	if path == ArchiveRead.header_path {
		# A cycle to `main.roc`: it is read already, and it is not a nested header (P8).
		return match main_kind {
			Package => Ok(walk)
			App => Err(bad(NotPackage({ path, kind: App })))
			Platform => Err(bad(NotPackage({ path, kind: Platform })))
		}
	}
	if !path.ends_with(".roc") {
		return Err(bad(NotRoc(path)))
	}
	match state.nested.get(path) {
		Ok(Entries(_)) => {}
		Ok(TooBig(bytes)) => return Err(bad(TooBig({ path, bytes })))
		Ok(NotPackage(kind)) => return Err(bad(NotPackage({ path, kind })))
		Ok(NoPackage(err)) => return Err(bad(NoPackage({ path, err })))
		# Not possible: each `.roc` file is in `nested` when `main.roc` has a path entry. Refuse, never accept.
		Err(_) => return Err(bad(Missing(path)))
	}
	if walk.queue.len() >= ArchiveRead.max_nested {
		return Err(bad(TooMany))
	}
	Ok({ queue: walk.queue.append(path), named: walk.named.insert(path) })
}

# One `deps` row (row 14, R-RE19, R-AP49).
dep_of : Str, Str, Bool -> Try(Artifact.Dep, ArchiveRead.Refusal)
dep_of = |alias, url, is_platform| {
	bad = BadDep({ alias, url })
	if !url.starts_with("https://") {
		return Err(bad)
	}
	dep = match PackageUrl.parse(url) {
		Ok(u) => {
			v = u.version()
			{ alias, hash: u.hash(), group: u.url_form(), series: Ok(u.series()), version: Ok("${v.major.to_str()}.${v.minor.to_str()}.${v.patch.to_str()}"), url, is_platform }
		}

		Err(NoVersion) => {
			hash = ArchiveRead.url_hash(url) ? |_| bad
			group = url.drop_prefix("https://").drop_suffix("${hash}.tar.zst")
			{ alias, hash, group, series: Err(None), version: Err(None), url, is_platform }
		}

		Err(_) => return Err(bad)
	}
	match Reads.hash_of_text(dep.hash) {
		Ok(_) => Ok(dep)
		Err(_) => Err(bad)
	}
}

# The target name of a path `targets/<name>/<more>` (R-RE20, R-IK7, row 11).
target_of : Str -> Try(Str, [None])
target_of = |path| match parts(path) {
	["targets", name, ..] if Code.is_new_target_name(name) and (parts(path).len() > 2 or path.ends_with("/")) => Ok(name)
	_ => Err(None)
}

detail : ArchiveRead.Refusal -> Str
detail = |refusal| match refusal {
	TooLarge({ bytes, from: ContentLength }) => "the asset has ${bytes.to_str()} bytes (Content-Length), more than the limit of ${ArchiveRead.max_packed_bytes.to_str()} bytes"
	TooLarge({ bytes, from: Count }) => "the asset has more than the limit of ${ArchiveRead.max_packed_bytes.to_str()} bytes (the read stopped at ${bytes.to_str()} bytes)"
	TooLargeHeader(text) => "the asset has more than ${ArchiveRead.max_packed_bytes.to_str()} bytes (Content-Length ${text})"
	WindowTooLarge => "the zstd window of the asset is larger than ${ArchiveRead.max_window_bytes.to_str()} bytes"
	BadZstd(err) => {
		why = match err {
			BadFrame => "a damaged frame"
			Truncated => "the stream ends inside a frame"
			Unsupported => "a frame needs a dictionary"
			OutputLimit => "a block gives too many bytes"
		}
		"the asset is not a valid zstd stream: ${why}"
	}

	TooLargeUnpacked(limit) => "the unpacked archive has more than ${limit.to_str()} bytes"
	BadTar(err) => Tar.err_to_str(err)
	BadPath({ path, problem }) => "the archive has a path that roc unbundle refuses (${path_why(problem)}): ${path}"
	NotAFile({ path, kind }) => "the archive has ${kind_text(kind)}, not a file: ${path}"
	Duplicate(path) => "the archive has the path ${path} two times"
	UnderFile({ path, file }) => "the archive has ${path} below the file ${file}"
	NoHeader => "the archive has no main.roc at its root"
	BadHeader(err) => {
		"main.roc has no valid header: ${header_why(err)}"
	}

	BadDep({ alias, url }) => bad_dep_text("main.roc", alias, url)
	MultiplePlatforms(aliases) => "main.roc has more than one platform entry (roc refuses it: multiple_platforms): ${Str.join_with(aliases, ", ")}"
	KeptOver(limit) => "the package headers of the bundle have more than ${limit.to_str()} bytes of entries"
	PathEntry({ holder, alias, value, why }) => "${holder} has a path entry ${alias} (${value}): ${entry_why(why)}"
	HiddenUrl({ holder, alias, url }) => "${holder} has a header entry ${alias} with the URL ${url} that main.roc does not have: a path entry must hide no URL"
	BadNestedDep({ holder, alias, url }) => bad_dep_text(holder, alias, url)
	HashMismatch({ expected, actual }) => "the BLAKE3 hash of the asset is ${actual}, not the hash ${expected} of the URL"
}

# P3 (TW24): a padded hash in a dep names the text of roc. Any other bad dep has the old text.
bad_dep_text : Str, Str, Str -> Str
bad_dep_text = |holder, alias, url| {
	hash = ArchiveRead.url_hash(url) ?? ""
	match Reads.hash_of_text(hash) {
		Err(Padded(roc_text)) => "${holder} has a header entry ${alias} whose hash has leading 1 characters that roc does not write; the text of this hash is ${roc_text}: ${url}"
		_ => "${holder} has a header entry ${alias} that is not a package URL with a hash: ${url}"
	}
}

header_why : [NotUtf8, NoHeader, BadHeader(U64)] -> Str
header_why = |err| match err {
	NotUtf8 => "it is not UTF-8"
	NoHeader => "it starts with no app, package or platform header"
	BadHeader(offset) => "the header stops to be valid at byte ${offset.to_str()}"
}

# Slice 314a, section 4 of the slice file.
entry_why : ArchiveRead.PathWhy -> Str
entry_why = |why| match why {
	PlatformWord => "the entry has the word platform: a path entry names a package, not a platform"
	Fault(Absolute) => "the path is not relative"
	Fault(Leaves) => "the path leaves the bundle"
	Fault(Backslash) => "the path has a backslash"
	Fault(DriveLetter) => "the path starts with a drive letter"
	Missing(path) => "the bundle has no file ${path}"
	Directory(path) => "${path} is a directory, not a file"
	NotRoc(path) => "the file ${path} is not a .roc file"
	TooBig({ path, bytes }) => "the file ${path} has ${bytes.to_str()} bytes, more than the header limit of ${ArchiveRead.max_header_bytes.to_str()} bytes"
	NotPackage({ path, kind: App }) => "the file ${path} has an app header, not a package header"
	NotPackage({ path, kind: Platform }) => "the file ${path} has a platform header, not a package header"
	NoPackage({ path, err }) => "the file ${path} has no valid header: ${header_why(err)}"
	TooMany => "more than ${ArchiveRead.max_nested.to_str()} nested headers"
}

path_why : [EmptyPath, TooLong, Absolute, DriveLetter, ParentDir, DotPart, ReservedName, EndsWithSpace, EndsWithPeriod, ReservedChar(U8), Backslash] -> Str
path_why = |problem| match problem {
	EmptyPath => "empty"
	TooLong => "more than 255 bytes"
	Absolute => "absolute"
	DriveLetter => "a drive letter"
	ParentDir => "a .. part"
	DotPart => "a . part"
	ReservedName => "a Windows reserved name"
	EndsWithSpace => "a part ends with a space"
	EndsWithPeriod => "a part ends with a period"
	ReservedChar(c) => "the character ${byte_text(c)}"
	Backslash => "a backslash"
}

kind_text : Tar.Kind -> Str
kind_text = |kind| match kind {
	Symlink => "a symbolic link"
	HardLink => "a hard link"
	Other(c) => "a member of type ${byte_text(c)}"
	File => "a file"
	Dir => "a dir"
}

byte_text : U8 -> Str
byte_text = |c| Str.from_utf8([c]) ?? c.to_str()
