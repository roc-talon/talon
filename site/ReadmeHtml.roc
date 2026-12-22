## The tags and texts of the raw HTML of a README (slice 325, S-98). Nothing of it is copied as HTML. Worker only.
ReadmeHtml :: [].{

	## The references of a text and of an attribute value are decoded. A name is in lower case.
	Tok := [Text(Str), Tag({ close : Bool, name : Str, attrs : List((Str, Str)) })].{
		is_eq : _
	}

	## Comments, `<!...>`, `<?...>`, the content of a `dropped` element and a tag with no `>` (Q-325-21) give nothing.
	tokens : Str -> List(ReadmeHtml.Tok)
	tokens = |html| {
		b = html.to_utf8()
		n = b.len()
		var $i = 0
		# The start of the text that is not in `$out` yet.
		var $from = 0
		var $out = []
		while $i < n {
			c = at(b, $i + 1)
			if at(b, $i) != '<' or !(letter(c) or c == '/' or c == '!' or c == '?') {
				$i = $i + 1
			} else {
				$out = add_text($out, b, $from, $i)
				if c == '!' and at(b, $i + 2) == '-' and at(b, $i + 3) == '-' {
					# From `$i + 2`: `<!-->` is a whole comment.
					$i = after(b, $i + 2, "-->")
				} else if c == '!' or c == '?' {
					$i = after(b, $i + 2, ">")
				} else {
					match read_tag(b, $i) {
						Err(Open) => {
							$i = n
						}
						Ok(t) => {
							$i = t.next
							if !t.close and dropped.contains(t.name) {
								$i = end_of(b, $i, t.name)
							} else if t.name != "" {
								$out = $out.append(ReadmeHtml.Tok.Tag({ close: t.close, name: t.name, attrs: t.attrs }))
							}
						}
					}
				}
				$from = $i
			}
		}
		add_text($out, b, $from, n)
	}

	## The value of the first attribute with this name, "" for none.
	attr : List((Str, Str)), Str -> Str
	attr = |attrs, name| attrs.find_first(|(k, _)| k == name).map_ok(|(_, v)| v) ?? ""

	## 1 to 4 digits, else "".
	size : Str -> Str
	size = |v| if (v.count_utf8_bytes() <= 4 and v.to_utf8().all(digit)) v else ""

	## 1 to 6 for `h1` to `h6`, else 0.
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

	## The white space of HTML.
	space : U8 -> Bool
	space = |c| c == ' ' or c == '\n' or c == '\t' or c == '\r' or c == 12
}

dropped : List(Str)
dropped = ["script", "style", "iframe", "template", "textarea", "title", "noscript", "svg", "math", "object"]

## The byte at `i`, 0 after the end.
at : List(U8), U64 -> U8
at = |b, i| b.get(i) ?? 0

digit : U8 -> Bool
digit = |c| c >= '0' and c <= '9'

letter : U8 -> Bool
letter = |c| (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z')

## The text of the bytes `s..e`. The scan cuts at ASCII bytes only.
part : List(U8), U64, U64 -> Str
part = |b, s, e| Str.from_utf8_lossy(b.sublist({ start: s, len: if (e > s) e - s else 0 }))

add_text : List(ReadmeHtml.Tok), List(U8), U64, U64 -> List(ReadmeHtml.Tok)
add_text = |out, b, s, e| if (e <= s) out else out.append(ReadmeHtml.Tok.Text(decode(part(b, s, e))))

## The place after the next `word`, or the end.
after : List(U8), U64, Str -> U64
after = |b, from, word| {
	w = word.to_utf8()
	var $i = from
	while $i < b.len() and b.sublist({ start: $i, len: w.len() }) != w {
		$i = $i + 1
	}
	if ($i >= b.len()) b.len() else $i + w.len()
}

## The place after the close tag of a dropped element, or the end.
end_of : List(U8), U64, Str -> U64
end_of = |b, from, name| {
	n = b.len()
	len = name.count_utf8_bytes()
	var $i = from
	while $i < n {
		if at(b, $i) == '<' and at(b, $i + 1) == '/' and part(b, $i + 2, $i + 2 + len).with_ascii_lowercased() == name {
			c = at(b, $i + 2 + len)
			if c == '>' or c == '/' or ReadmeHtml.space(c) {
				return after(b, $i, ">")
			}
		}
		$i = $i + 1
	}
	n
}

## The tag at `start` (a `<`), with the quote rules of HTML. `Open`: the text ends before its `>`.
read_tag : List(U8), U64 -> Try({ next : U64, close : Bool, name : Str, attrs : List((Str, Str)) }, [Open])
read_tag = |b, start| {
	n = b.len()
	close = at(b, start + 1) == '/'
	s = if (close) start + 2 else start + 1
	var $i = s
	while $i < n and !ends_name(at(b, $i)) {
		$i = $i + 1
	}
	name = part(b, s, $i).with_ascii_lowercased()
	var $attrs = []
	while $i < n and at(b, $i) != '>' {
		if ReadmeHtml.space(at(b, $i)) or at(b, $i) == '/' {
			$i = $i + 1
		} else {
			k0 = $i
			$i = $i + 1
			while $i < n and at(b, $i) != '=' and !ends_name(at(b, $i)) {
				$i = $i + 1
			}
			key = part(b, k0, $i).with_ascii_lowercased()
			$i = past_space(b, $i)
			if at(b, $i) != '=' {
				$attrs = $attrs.append((key, ""))
			} else {
				$i = past_space(b, $i + 1)
				q = at(b, $i)
				quoted = q == '"' or q == '\''
				v0 = if (quoted) $i + 1 else $i
				$i = v0
				while $i < n and (if (quoted) at(b, $i) != q else !ReadmeHtml.space(at(b, $i)) and at(b, $i) != '>') {
					$i = $i + 1
				}
				$attrs = $attrs.append((key, decode(part(b, v0, $i))))
				if quoted {
					$i = $i + 1
				}
			}
		}
	}
	if ($i >= n) Err(Open) else Ok({ next: $i + 1, close, name, attrs: $attrs })
}

ends_name : U8 -> Bool
ends_name = |c| ReadmeHtml.space(c) or c == '>' or c == '/'

past_space : List(U8), U64 -> U64
past_space = |b, from| {
	var $i = from
	while ReadmeHtml.space(at(b, $i)) {
		$i = $i + 1
	}
	$i
}

## Each reference that `reference` knows, one time. Another one stays as it is written.
decode : Str -> Str
decode = |s| {
	parts = s.split_on("&")
	var $out = parts.first() ?? ""
	for p in parts.drop_first(1) {
		(char, rest) = match p.split_first(";") {
			Ok(cut) => match reference(cut.before) {
				Ok(c) => (c, cut.after)
				Err(_) => ("&", p)
			}
			Err(_) => ("&", p)
		}
		$out = $out.concat(char).concat(rest)
	}
	$out
}

reference : Str -> Try(Str, [Unknown])
reference = |name|
	match name {
		"amp" => Ok("&")
		"lt" => Ok("<")
		"gt" => Ok(">")
		"quot" => Ok("\"")
		"apos" => Ok("'")
		"nbsp" => Ok("\u(a0)")
		"copy" => Ok("\u(a9)")
		_ => match name.to_utf8() {
			['#', 'x', .. as hex] | ['#', 'X', .. as hex] => number(hex, 16)
			['#', .. as digits] => number(digits, 10)
			_ => Err(Unknown)
		}
	}

## The character of a numeric reference. U+FFFD for 0, a surrogate and a number over U+10FFFF, as HTML says.
number : List(U8), U32 -> Try(Str, [Unknown])
number = |digits, base| {
	if digits.is_empty() {
		return Err(Unknown)
	}
	var $n = 0
	for c in digits {
		d = if digit(c) {
			c - '0'
		} else if c >= 'a' and c <= 'f' {
			c - 'a' + 10
		} else if c >= 'A' and c <= 'F' {
			c - 'A' + 10
		} else {
			255
		}
		if d.to_u32() >= base {
			return Err(Unknown)
		}
		$n = ($n * base + d.to_u32()).min(0x110000)
	}
	bad = $n == 0 or $n > 0x10FFFF or ($n >= 0xD800 and $n <= 0xDFFF)
	Ok(utf8(if (bad) 0xFFFD else $n))
}

utf8 : U32 -> Str
utf8 = |c| {
	low = |shift| (c // shift % 64 + 128).to_u8_wrap()
	bytes = if c < 0x80 {
		[c.to_u8_wrap()]
	} else if c < 0x800 {
		[(c // 64 + 0xC0).to_u8_wrap(), low(1)]
	} else if c < 0x10000 {
		[(c // 4096 + 0xE0).to_u8_wrap(), low(64), low(1)]
	} else {
		[(c // 262144 + 0xF0).to_u8_wrap(), low(4096), low(64), low(1)]
	}
	Str.from_utf8_lossy(bytes)
}

expect ReadmeHtml.tokens("&#0;&#xD800;&#x110000;&#99999999999;&#x1F426;&#233;&#x20AC;") == [ReadmeHtml.Tok.Text("\u(fffd)\u(fffd)\u(fffd)\u(fffd)\u(1f426)\u(e9)\u(20ac)")]
expect ReadmeHtml.tokens("&#;&#x;&#12a;") == [ReadmeHtml.Tok.Text("&#;&#x;&#12a;")]
expect ReadmeHtml.tokens("a<!-->b<!--->c") == [ReadmeHtml.Tok.Text("a"), ReadmeHtml.Tok.Text("b"), ReadmeHtml.Tok.Text("c")]
