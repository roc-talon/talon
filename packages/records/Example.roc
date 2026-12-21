## The key `example` of `package.toml` (slice 322, docs/slices/322-example-and-module-docs.md, rules X1 to X10). Pure. No dependency.
## The registry Worker keeps only the clean text (`clean`), and the website shows the parts (`parts`) of that text. One rule for both.
## The tests are `packages/records/tests/ExampleTest.roc`.
Example :: [].{

	## X6: a paragraph of plain text, or the text of one fenced block of Roc code. No markup: the page escapes each part.
	Part : [Text(Str), Code(Str)]

	## X8: the most bytes of the clean text.
	max_bytes : U64
	max_bytes = 4096

	## X8: the most code blocks.
	max_blocks : U64
	max_blocks = 8

	## X8: the most parts (paragraphs and code blocks together).
	max_parts : U64
	max_parts = 24

	## X1 to X8: the parts of an example. `Err(None)` when the text is not a valid example (R-MD5: the field is absent).
	parts : Str -> Try(List(Example.Part), [None])
	parts = |text| {
		normal = text.replace_each("\r\n", "\n").replace_each("\r", "\n")
		if has_bad_byte(normal.to_utf8()) {
			return Err(None)
		}
		found = parts_of(normal.split_on("\n"))?
		code_count = found.count_if(is_code)
		if found.is_empty() or found.len() > max_parts or code_count > max_blocks or clean_bytes(found) > max_bytes {
			Err(None)
		} else {
			Ok(found)
		}
	}

	## X9: the clean text of an example: the parts written back in one form. `parts(clean(t)) == parts(t)`.
	clean : Str -> Try(Str, [None])
	clean = |text| {
		found = parts(text)?
		Ok(Str.join_with(found.map(write_part), "\n\n"))
	}
}

# X9: one part as it is written in the clean text.
write_part : Example.Part -> Str
write_part = |part| match part {
	Text(line) => line
	Code(code) => "```roc\n${code}\n```"
}

# X8: the bytes of the clean text of the parts, with no join.
clean_bytes : List(Example.Part) -> U64
clean_bytes = |found| {
	sizes = found.map(|part| write_part(part).count_utf8_bytes())
	gaps = if (found.is_empty()) 0 else (found.len() - 1) * 2
	sizes.fold(gaps, |acc, n| acc + n)
}

is_code : Example.Part -> Bool
is_code = |part| match part {
	Code(_) => Bool.True
	Text(_) => Bool.False
}

# X3: a control byte other than LF and TAB, DEL, or the UTF-8 form of a bidi control (U+202A to U+202E: E2 80 AA to AE; U+2066 to U+2069: E2 81 A6 to A9).
has_bad_byte : List(U8) -> Bool
has_bad_byte = |bytes| {
	var $i = 0
	n = bytes.len()
	while $i < n {
		b = bytes.get($i) ?? 0
		if (b < 32 and b != 10 and b != 9) or b == 127 {
			return Bool.True
		}
		if b == 0xE2 {
			b1 = bytes.get($i + 1) ?? 0
			b2 = bytes.get($i + 2) ?? 0
			if (b1 == 0x80 and b2 >= 0xAA and b2 <= 0xAE) or (b1 == 0x81 and b2 >= 0xA6 and b2 <= 0xA9) {
				return Bool.True
			}
		}
		$i = $i + 1
	}
	Bool.False
}

# X4: a space or a tab.
is_blank_byte : U8 -> Bool
is_blank_byte = |b| b == 32 or b == 9

# X4, X6: the line with no spaces and tabs at the end.
cut_end : Str -> Str
cut_end = |line| {
	var $bytes = line.to_utf8()
	while $bytes.last().map_ok(is_blank_byte) == Ok(Bool.True) {
		$bytes = $bytes.drop_last(1)
	}
	Str.from_utf8($bytes) ?? ""
}

# X7: the line with no spaces and tabs at the two ends.
cut_both : Str -> Str
cut_both = |line| {
	var $bytes = cut_end(line).to_utf8()
	while $bytes.first().map_ok(is_blank_byte) == Ok(Bool.True) {
		$bytes = $bytes.drop_first(1)
	}
	Str.from_utf8($bytes) ?? ""
}

# X7: a paragraph: its trimmed lines joined with one space. No line: no part.
flush_text : List(Example.Part), List(Str) -> List(Example.Part)
flush_text = |found, para| if (para.is_empty()) found else found.append(Text(Str.join_with(para, " ")))

# X8: a block with no blank line at the start or the end. An empty block is no part.
flush_code : List(Example.Part), List(Str) -> List(Example.Part)
flush_code = |found, code| {
	var $lines = code
	while $lines.first() == Ok("") {
		$lines = $lines.drop_first(1)
	}
	while $lines.last() == Ok("") {
		$lines = $lines.drop_last(1)
	}
	if ($lines.is_empty()) found else found.append(Code(Str.join_with($lines, "\n")))
}

# X4 to X8: the parts of the lines. A block that is not closed: `Err(None)`.
parts_of : List(Str) -> Try(List(Example.Part), [None])
parts_of = |lines| {
	var $found = []
	var $para = []
	var $code = []
	var $in_code = Bool.False
	for line in lines {
		key = cut_end(line)
		if $in_code {
			if key == "```" {
				$found = flush_code($found, $code)
				$code = []
				$in_code = Bool.False
			} else {
				$code = $code.append(key)
			}
		} else if key == "```roc" {
			$found = flush_text($found, $para)
			$para = []
			$in_code = Bool.True
		} else {
			trimmed = cut_both(line)
			# X8 (Design Q730 (5)): a text line that is exactly the opener after the trim makes the example absent (X9: `clean` would write it as an opener).
			if trimmed == "```roc" {
				return Err(None)
			}
			if trimmed == "" {
				$found = flush_text($found, $para)
				$para = []
			} else {
				$para = $para.append(trimmed)
			}
		}
	}
	if $in_code {
		Err(None)
	} else {
		Ok(flush_text($found, $para))
	}
}
