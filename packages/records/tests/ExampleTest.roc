import records.Example

ExampleTest :: [].{}

# W0 tests of slice 322 (docs/slices/322-example-and-module-docs.md, rules X2 to X9): the key `example` of `package.toml`. All of X2 to X9 are proposals of the slice file (TW24).
# X8 (Design Q730 (3)): an example with text and no code block is valid.
# Red now: `Example.parts` and `Example.clean` are `crash "todo"`.

lines : List(Str) -> Str
lines = |parts| Str.join_with(parts, "\n")

fence = "```"

block : Str -> Str
block = |code| "${fence}roc\n${code}\n${fence}"

read_line = lines(["Read a line:", "", "${fence}roc", "main! = |_| {", "\tStdout.line!(\"hi\")", "}", fence, "", "Then run it."])

read_line_parts = [Text("Read a line:"), Code("main! = |_| {\n\tStdout.line!(\"hi\")\n}"), Text("Then run it.")]

# X5 to X8: text, a code block, text. The code keeps its tabs.
expect Example.parts(read_line) == Ok(read_line_parts)

# X7: the lines of a paragraph are trimmed and joined with one space. Blank lines end a paragraph, and so does a fence.
expect Example.parts(lines(["One", "  two  ", "three", "", "", "Four", "${fence}roc", "x", fence])) == Ok([Text("One two three"), Text("Four"), Code("x")])

# X2: CRLF and a lone CR are line ends.
expect Example.parts(read_line.replace_each("\n", "\r\n")) == Ok(read_line_parts)
expect Example.parts(read_line.replace_each("\n", "\r")) == Ok(read_line_parts)

# X4, X5: a fence with another language, or a bare fence in the text, is plain text.
expect Example.parts(lines(["${fence}sh", "npm i", fence, "", block("x")])) == Ok([Text("${fence}sh npm i ${fence}"), Code("x")])

# X4: spaces and tabs after a fence are allowed. A fence with a space before it is not a fence.
expect Example.parts(lines(["${fence}roc  ", "x", "${fence}\t"])) == Ok([Code("x")])
expect Example.parts(lines([" ${fence}sh", "x", fence, block("y")])) == Ok([Text("${fence}sh x ${fence}"), Code("y")])

# X8 (Design Q730 (5)): a text line that is exactly the opener after trimming (it had a space or a tab before it, so X4 makes it text) makes the example absent.
# Reason (X9): alone in a paragraph, `clean` would write it as a real opener. The rule holds for the line in any paragraph, so that it is simple.
# Slice 322 before Q730 (5): this input gave `[Text("```roc x ```"), Code("y")]`.
expect Example.parts(lines([" ${fence}roc", "x", fence, block("y")])) == Err(None)
expect Example.parts(lines(["Text", "", " ${fence}roc", "", block("y")])) == Err(None)
expect Example.parts(lines(["Text", "\t${fence}roc  ", "more"])) == Err(None)
expect Example.clean(lines(["Text", "", "  ${fence}roc"])) == Err(None)

# X8, X9 (Q730 (5)): a lone bare fence in text does not have this problem: in the clean text it is in text again, and X5 keeps it text. It stays valid.
expect Example.parts(lines(["Text", "", " ${fence}", "", block("y")])) == Ok([Text("Text"), Text(fence), Code("y")])
expect Example.parts(lines([block("x"), "", fence])) == Ok([Code("x"), Text(fence)])

# X8: a line that only starts with the opener is text, also after trimming.
expect Example.parts(lines([" ${fence}roc x", "", block("y")])) == Ok([Text("${fence}roc x"), Code("y")])

# X9 (Q730 (5)): the round trip on the edge inputs: when `clean` gives a text, its parts are the parts of the input.
round_trip : Str -> Bool
round_trip = |t| match Example.clean(t) {
	Ok(c) => Example.parts(c) == Example.parts(t)
	Err(None) => Example.parts(t) == Err(None)
}

expect
	[
		lines(["Text", "", " ${fence}roc", "", block("y")]),
		lines([" ${fence}roc"]),
		lines(["Text", "", " ${fence}", "", block("y")]),
		lines([block("x"), "", fence]),
		lines([block("x"), "", " ${fence}", "", "after"]),
		lines(["${fence}sh", "", "x", "", fence]),
		lines([block(" ${fence}"), "", block("${fence}roc")]),
		lines([" ${fence}roc x"]),
	].all(round_trip)

# X9 (Q730 (5)): an input that was a counterexample: `parts(clean(t)) != parts(t)` before the rule, now the example is absent.
expect Example.parts(lines(["Text", "", " ${fence}roc", "", "x", "", fence])) == Err(None)

# X6: in a block, only a bare fence ends it. A line `roc fence` in a block is code.
expect Example.parts(lines(["${fence}roc", "a", "${fence}roc", "b", fence])) == Ok([Code("a\n${fence}roc\nb")])

# X6: a block that is not closed: the example is absent (R-MD5).
expect Example.parts(lines(["Text", "", "${fence}roc", "x"])) == Err(None)

# X8: the blank lines at the start and the end of a block are dropped, a blank line inside stays, spaces at the end of a line are cut, the indent stays.
expect Example.parts(lines(["${fence}roc", "", "\tx = 1  ", "", "\ty = 2", "", fence])) == Ok([Code("\tx = 1\n\n\ty = 2")])

# X8: an empty block is dropped.
expect Example.parts(lines(["Text", "", "${fence}roc", "  ", fence, "", block("z")])) == Ok([Text("Text"), Code("z")])

# X1, X6: no markup. HTML and Markdown marks are plain text, kept as they are (the page escapes them).
expect Example.parts(lines(["<script>alert(1)</script> **b** `c`", "", block("\"<b>\" &amp;")])) == Ok([Text("<script>alert(1)</script> **b** `c`"), Code("\"<b>\" &amp;")])

# X1: text that is not ASCII.
expect Example.parts(lines(["Ünïcode 🚀", "", block("s = \"日本\"")])) == Ok([Text("Ünïcode 🚀"), Code("s = \"日本\"")])

# X3: a tab inside a text line stays. Another control character, DEL, and the bidi controls (U+202A to U+202E, U+2066 to U+2069) make the example absent.
expect Example.parts(lines(["a\tb", "", block("x")])) == Ok([Text("a\tb"), Code("x")])
expect Example.parts(lines(["a\u(0007)b", "", block("x")])) == Err(None)
expect Example.parts(lines(["text", "", block("x\u(007F)")])) == Err(None)
expect Example.parts(lines(["text", "", block("x = \"\u(202E)abc\"")])) == Err(None)
expect Example.parts(lines(["text", "", block("x = \"\u(202A)\"")])) == Err(None)
expect Example.parts(lines(["text", "", block("x = \"\u(2066)\"")])) == Err(None)
expect Example.parts(lines(["text", "", block("x = \"\u(2069)\"")])) == Err(None)
# X3: U+2060 (not a bidi control) is allowed.
expect Example.parts(block("x = \"\u(2060)\"")) == Ok([Code("x = \"\u(2060)\"")])

# X8: no part: absent.
expect Example.parts("") == Err(None)
expect Example.parts("  \n\t\n") == Err(None)

# X8: at most 8 code blocks.
blocks : U64 -> Str
blocks = |n| Str.join_with(List.repeat(block("x"), n), "\n\n")

expect Example.parts(blocks(8)).map_ok(|ps| ps.len()) == Ok(8)
expect Example.parts(blocks(9)) == Err(None)

# X8: at most 24 parts: 16 paragraphs and 8 blocks pass, 17 and 8 do not.
texts : U64 -> Str
texts = |n| Str.join_with(List.repeat("Some text.", n), "\n\n")

expect Example.parts("${texts(16)}\n\n${blocks(8)}").map_ok(|ps| ps.len()) == Ok(24)
expect Example.parts("${texts(17)}\n\n${blocks(8)}") == Err(None)

# X8: the clean text has at most 4096 bytes (`block` adds 11 bytes to the code). The length is the length of the clean text, not of the input.
long : U64 -> Str
long = |n| block(Str.repeat("a", n))

expect Example.parts(long(4085)).is_ok()
expect Example.parts(long(4086)) == Err(None)
expect Example.parts("${Str.repeat("   \n", 200)}${long(4085)}${Str.repeat("\n", 200)}").is_ok()

# X9: the clean text: the parts with one blank line between them, each block as a `roc` fence. No CR, no extra blank line, no space at the ends of a text line.
expect {
	messy = lines(["", "  Read a line:  ", "", "", "", "${fence}roc   ", "", "main! = |_| {  ", "\tStdout.line!(\"hi\")", "}", "", fence, "", "Then run it.", "", ""]).replace_each("\n", "\r\n")
	Example.clean(messy) == Ok(read_line)
}

# X9: the parts of the clean text are the parts of the input.
expect {
	inputs = [
		read_line,
		lines(["${fence}sh", "npm i", fence, "", block("x")]),
		lines(["${fence}roc", "a", "${fence}roc", "b", fence]),
		lines(["One", "  two  ", "three", "", "", "Four", "${fence}roc", "", "\tx", "", fence]),
	]
	inputs.all(|t| Example.clean(t).map_ok(|c| Example.parts(c)) == Ok(Example.parts(t)))
}

# X9: an input that is not valid has no clean text.
expect Example.clean(lines(["${fence}roc", "x"])) == Err(None)
expect Example.clean("") == Err(None)

# ---- X8 (Design Q730 (3), Q-322-3 answered): text with no code block is a valid example ----

expect Example.parts("Use it with any platform.") == Ok([Text("Use it with any platform.")])
expect Example.parts(lines(["First", "paragraph.", "", "Second."])) == Ok([Text("First paragraph."), Text("Second.")])

# X5, X8: a fence of another language is text, so a file with only a ```sh block is a text example.
expect Example.parts(lines(["${fence}sh", "tln add x", fence])) == Ok([Text("${fence}sh tln add x ${fence}")])

# X8, X9: the clean text of a text-only example, and the round trip.
expect Example.clean(lines(["  First", "paragraph.  ", "", "", "Second."])) == Ok("First paragraph.\n\nSecond.")
expect Example.clean("Only text.").map_ok(Example.parts) == Ok(Ok([Text("Only text.")]))

# X8: the limits are the same for text: 4096 bytes and 24 parts.
expect Example.parts(Str.join_with(List.repeat("p", 24), "\n\n")).map_ok(List.len) == Ok(24)
expect Example.parts(Str.join_with(List.repeat("p", 25), "\n\n")) == Err(None)
expect Example.parts(Str.repeat("a", 4096)).map_ok(List.len) == Ok(1)
expect Example.parts(Str.repeat("a", 4097)) == Err(None)
