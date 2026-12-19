## The data that the Worker and the browser share: the answer of the search, and the seed
## (the part of the flags after the URL and the history index).
Api :: [].{

	Pkg : { name : Str, state : Str }

	Found : { items : List(Pkg) }

	## `at`: the time of the fetch (ms), so the query cache of the browser knows its age.
	Seed : { q : Str, at : U64, found : Found }

	seed_text : Seed -> Str
	seed_text = |s| Encoding.Json.to_str(s)

	seed_of : Str -> Try(Seed, [NoSeed])
	seed_of = |text|
		if text == "" {
			Err(NoSeed)
		} else {
			Encoding.Json.parse(text).map_err(|_| NoSeed)
		}

	## A query value: each byte but the unreserved ones is `%XX`.
	encode : Str -> Str
	encode = |s| {
		var $out = []
		for b in s.to_utf8() {
			if (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or (b >= 48 and b <= 57) or b == 45 or b == 46 or b == 95 or b == 126 {
				$out = $out.append(b)
			} else {
				$out = $out.concat([37, digit(b // 16), digit(b % 16)])
			}
		}
		Str.from_utf8_lossy($out)
	}
}

digit : U8 -> U8
digit = |v| if (v < 10) v + 48 else v + 55

expect Api.seed_of(Api.seed_text({ q: "a", at: 5, found: { items: [{ name: "x/y", state: "active" }] } })) == Ok({ q: "a", at: 5, found: { items: [{ name: "x/y", state: "active" }] } })
expect Api.encode("a b&") == "a%20b%26"
