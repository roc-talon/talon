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
	parts = |_text| crash "todo"

	## X9: the clean text of an example: the parts written back in one form. `parts(clean(t)) == parts(t)`.
	clean : Str -> Try(Str, [None])
	clean = |_text| crash "todo"
}
