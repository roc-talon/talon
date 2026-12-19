## The URL paths of the package pages. Pure. Rules S-40 to S-43.
##
## | Rule | Text |
## | --- | --- |
## | S-40 | A package path is `/packages/{owner}/{repo}` or `/packages/{owner}/{repo}/{shown}`. `package_path` prints it. The letter case is kept. |
## | S-41 | `parse` reads such a path. Another path, an empty part, or a trailing `/` after the last part is `Err(NoMatch)`. A path with a query or a `#` is not parsed here. |
## | S-42 | An unsafe part (not empty, not `.`, not `..`, no `/`, no `\`, no NUL byte: Design R-SE18) is refused: `package_path` gives `Err(Unsafe)`, and `parse` gives `Err(NoMatch)`. |
## | S-43 | A part is percent-encoded in the printed path (each byte but `A-Z a-z 0-9 - . _ ~` is `%XX`, upper case hex). `parse` decodes it first, then checks S-42, so `%2F` is a `/` and is refused. A bad escape is `Err(NoMatch)`. |
Paths :: [].{

	Target : { owner : Str, repo : Str, shown : Try(Str, [None]) }

	package_path : Paths.Target -> Try(Str, [Unsafe])
	package_path = |t| {
		parts = match t.shown {
			Ok(s) => [t.owner, t.repo, s]
			Err(_) => [t.owner, t.repo]
		}
		if (parts.any(|x| !Paths.safe(x))) Err(Unsafe) else Ok("/packages/${Str.join_with(parts.map(Paths.encode), "/")}")
	}

	parse : Str -> Try(Paths.Target, [NoMatch])
	parse = |path| {
		segments = path.split_on("/")
		match segments {
			["", "packages", o, r] => Paths.target(o, r, Err(None))
			["", "packages", o, r, s] => Paths.target(o, r, Ok(s))
			_ => Err(NoMatch)
		}
	}

	## Decode the three parts, check each one (S-43, S-42).
	target : Str, Str, Try(Str, [None]) -> Try(Paths.Target, [NoMatch])
	target = |o, r, s| {
		owner = Paths.decode(o)?
		repo = Paths.decode(r)?
		shown = match s {
			Ok(x) => Ok(Paths.decode(x)?)
			Err(_) => Err(None)
		}
		all_ok = Paths.safe(owner) and Paths.safe(repo) and (
			match shown {
				Ok(x) => Paths.safe(x)
				Err(_) => Bool.True
			}
		)
		if (all_ok) Ok({ owner, repo, shown }) else Err(NoMatch)
	}

	## S-42 (Design R-SE18).
	safe : Str -> Bool
	safe = |part| !part.is_empty() and part != "." and part != ".." and !part.contains("/") and !part.contains("\\") and !part.contains("\u(0)")

	hex_digit : U8 -> U8
	hex_digit = |n| if (n < 10) 48 + n else 55 + n

	unreserved : U8 -> Bool
	unreserved = |b| (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or (b >= 48 and b <= 57) or b == 45 or b == 46 or b == 95 or b == 126

	## S-21, S-43: each byte but `A-Z a-z 0-9 - . _ ~` is `%XX` (upper case hex).
	encode : Str -> Str
	encode = |text| {
		bytes = text.to_utf8().join_map(
			|b|
				if (Paths.unreserved(b)) [b]
				else [37, Paths.hex_digit(b // 16), Paths.hex_digit(b % 16)],
		)
		Str.from_utf8_lossy(bytes)
	}

	hex_value : U8 -> Try(U8, [Bad])
	hex_value = |b|
		if (b >= 48 and b <= 57) Ok(b - 48)
		else if (b >= 65 and b <= 70) Ok(b - 55)
		else if (b >= 97 and b <= 102) Ok(b - 87)
		else Err(Bad)

	## S-43: the percent-decoding. A bad escape or text that is not UTF-8 is `NoMatch`.
	decode : Str -> Try(Str, [NoMatch])
	decode = |text| Paths.decode_bytes(text.to_utf8(), [])

	decode_bytes : List(U8), List(U8) -> Try(Str, [NoMatch])
	decode_bytes = |rest, done| match rest {
		[] => Str.from_utf8(done).map_err(|_| NoMatch)
		[37, h, l, .. as tail] => match (Paths.hex_value(h), Paths.hex_value(l)) {
			(Ok(a), Ok(b)) => Paths.decode_bytes(tail, done.append(a * 16 + b))
			_ => Err(NoMatch)
		}
		[37, .. as _tail] => Err(NoMatch)
		[b, .. as tail] => Paths.decode_bytes(tail, done.append(b))
	}
}
