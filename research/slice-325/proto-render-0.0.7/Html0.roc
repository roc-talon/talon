## Prototype (slice 325 v3): the tags and texts of raw HTML. Nothing of it is copied as HTML.
Html0 :: [].{

	Tok := [Text(Str), Tag({ close : Bool, name : Str, attrs : List((Str, Str)) })]

	## Comments, `<!...>`, `<?...>` and the content of `dropped` elements give nothing. Text: references decoded, white space is one space.
	tokens : Str -> List(Html0.Tok)
	tokens = |s| {
		b = s.to_utf8()
		n = b.len()
		var $i = 0
		var $from = 0
		var $out = []
		while $i < n {
			c = at(b, $i + 1)
			if at(b, $i) != '<' or !(letter(c) or c == '/' or c == '!' or c == '?') {
				$i = $i + 1
			} else {
				$out = add_text($out, b, $from, $i)
				if at(b, $i + 1) == '!' and at(b, $i + 2) == '-' and at(b, $i + 3) == '-' {
					$i = find(b, $i + 4, "-->")
				} else if c == '!' or c == '?' {
					$i = find(b, $i + 2, ">")
				} else {
					t = tag(b, $i)
					$i = t.next
					if t.name != "" {
						if !t.close and dropped.contains(t.name) {
							$i = close_of(b, $i, t.name)
						} else {
							$out = $out.append(Html0.Tok.Tag({ close: t.close, name: t.name, attrs: t.attrs }))
						}
					}
				}
				$from = $i
			}
		}
		add_text($out, b, $from, n)
	}

	attr : List((Str, Str)), Str -> Str
	attr = |attrs, name| attrs.find_first(|(k, _)| k == name).map_ok(|(_, v)| v) ?? ""

	## 1 to 4 digits, else "".
	size : Str -> Str
	size = |v| if (v != "" and v.count_utf8_bytes() <= 4 and v.to_utf8().all(|c| c >= '0' and c <= '9')) v else ""

	heading_level : Str -> U8
	heading_level = |name|
		match name {
			"h1" => 1
			"h2" => 2
			"h3" => 3
			"h4" => 4
			"h5" => 5
			"h6" => 6
			_ => 0
		}
}

dropped : List(Str)
dropped = ["script", "style", "iframe", "template", "textarea", "title", "noscript", "svg", "math", "object"]

at : List(U8), U64 -> U8
at = |b, i| b.get(i) ?? 0

letter : U8 -> Bool
letter = |c| (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z')

space : U8 -> Bool
space = |c| c == ' ' or c == '\n' or c == '\t' or c == '\r' or c == 12

cut : List(U8), U64, U64 -> Str
cut = |b, s, e| Str.from_utf8_lossy(b.sublist({ start: s, len: if (e > s) e - s else 0 }))

## The place after the next `word`, or the end.
find : List(U8), U64, Str -> U64
find = |b, from, word| {
	w = word.to_utf8()
	var $i = from
	while $i < b.len() and b.sublist({ start: $i, len: w.len() }) != w {
		$i = $i + 1
	}
	if ($i >= b.len()) b.len() else $i + w.len()
}

## The place of `</name`, or the end (the close tag then goes through `tokens` as a tag with no open tag).
close_of : List(U8), U64, Str -> U64
close_of = |b, from, name| {
	w = "</${name}".to_utf8()
	var $i = from
	while $i < b.len() and !(at(b, $i) == '<' and cut(b, $i, $i + w.len()).with_ascii_lowercased().to_utf8() == w) {
		$i = $i + 1
	}
	$i
}

tag : List(U8), U64 -> { next : U64, close : Bool, name : Str, attrs : List((Str, Str)) }
tag = |b, start| {
	n = b.len()
	close = at(b, start + 1) == '/'
	s = if (close) start + 2 else start + 1
	var $i = s
	while $i < n and !space(at(b, $i)) and at(b, $i) != '>' and at(b, $i) != '/' {
		$i = $i + 1
	}
	name = cut(b, s, $i).with_ascii_lowercased()
	var $attrs = []
	while $i < n and at(b, $i) != '>' {
		if space(at(b, $i)) or at(b, $i) == '/' {
			$i = $i + 1
		} else {
			k0 = $i
			$i = $i + 1
			while $i < n and !space(at(b, $i)) and at(b, $i) != '=' and at(b, $i) != '>' and at(b, $i) != '/' {
				$i = $i + 1
			}
			key = cut(b, k0, $i).with_ascii_lowercased()
			while space(at(b, $i)) {
				$i = $i + 1
			}
			if at(b, $i) == '=' {
				$i = $i + 1
				while space(at(b, $i)) {
					$i = $i + 1
				}
				q = at(b, $i)
				if q == '"' or q == '\'' {
					v0 = $i + 1
					$i = v0
					while $i < n and at(b, $i) != q {
						$i = $i + 1
					}
					$attrs = $attrs.append((key, decode(cut(b, v0, $i))))
					$i = $i + 1
				} else {
					v0 = $i
					while $i < n and !space(at(b, $i)) and at(b, $i) != '>' {
						$i = $i + 1
					}
					$attrs = $attrs.append((key, decode(cut(b, v0, $i))))
				}
			} else {
				$attrs = $attrs.append((key, ""))
			}
		}
	}
	{ next: if ($i >= n) n else $i + 1, close, name, attrs: $attrs }
}

add_text : List(Html0.Tok), List(U8), U64, U64 -> List(Html0.Tok)
add_text = |out, b, s, e| {
	if (e <= s) {
		return out
	}
	var $o = []
	for c in b.sublist({ start: s, len: e - s }) {
		if !space(c) {
			$o = $o.append(c)
		} else if $o.last() != Ok(' ') {
			$o = $o.append(' ')
		}
	}
	out.append(Html0.Tok.Text(decode(Str.from_utf8_lossy($o))))
}

## The common named references. The prototype has no numeric ones (the design asks for them). Another one stays as it is written (safe: the view escapes it).
decode : Str -> Str
decode = |s| {
	if !s.contains("&") {
		return s
	}
	parts = s.split_on("&")
	parts.drop_first(1).fold(parts.first() ?? "", |a, p| match p.split_first(";") {
		Ok({ before, after }) => match reference(before) {
			Ok(c) => "${a}${c}${after}"
			Err(_) => "${a}&${p}"
		}
		Err(_) => "${a}&${p}"
	})
}

reference : Str -> Try(Str, [None])
reference = |r|
	match r {
		"amp" => Ok("&")
		"lt" => Ok("<")
		"gt" => Ok(">")
		"quot" => Ok("\"")
		"apos" => Ok("'")
		"nbsp" => Ok("\u(a0)")
		"copy" => Ok("\u(a9)")
		_ => Err(None)
	}
