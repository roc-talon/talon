## Slice 329a (Design Q735, docs/slices/329-version-in-prefix.md V1, V2, V7): the stable prefix of a file prefix. Pure.
## The registry, `tln` and the site use this one function, so the three give the same group and name for the same file.
import semver.Semver

VersionPrefix :: [].{

	## V1, V2: `prefix` is a raw file prefix, `version` the version text of the release (`0.5.0`, `0.6.0-rc1`). The result is the stable prefix.
	## The raw prefix is `H S E`: `H` is empty or ends with a character that is no ASCII letter and no ASCII digit, `S` is `[v]X_Y_Z[-PRE]` with the version of the release (`-PRE` equal to the
	## pre-release text of `version`), `E` is one of `-`, `_`, `.`. When it matches the result is `H`, else `prefix` as it is.
	## A `version` that is not a semver gives `prefix` as it is (T3).
	strip : { prefix : Str, version : Str } -> Str
	strip = |{ prefix, version }| match Semver.parse(version) {
		Err(_) => prefix
		Ok(v) => {
			bytes = prefix.to_utf8()
			match bytes.last() {
				Ok(e) if e == '-' or e == '_' or e == '.' => {
					body = Str.from_utf8_lossy(bytes.drop_last(1))
					core = "${v.major().to_str()}_${v.minor().to_str()}_${v.patch().to_str()}"
					pre = v.pre_release()
					segments = if (pre.is_empty()) [core] else [core, "${core}-${Str.join_with(pre, ".")}"]
					all = segments.concat(segments.map(|s| "v${s}"))
					match all.keep_oks(|s| head_of(body, s)).first() {
						Ok(head) => head
						Err(_) => prefix
					}
				}
				_ => prefix
			}
		}
	}

	# `H` when `body` is `H` + `segment` and `H` is empty or ends with a character that is no ASCII letter and no ASCII digit.
	head_of : Str, Str -> Try(Str, [NoMatch])
	head_of = |body, segment| {
		if !body.ends_with(segment) {
			return Err(NoMatch)
		}
		head = body.drop_suffix(segment)
		match head.to_utf8().last() {
			Err(_) => Ok(head)
			Ok(b) if is_alnum(b) => Err(NoMatch)
			Ok(_) => Ok(head)
		}
	}

	is_alnum : U8 -> Bool
	is_alnum = |b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9')
}
