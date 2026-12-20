import lib.PackageMeta

PackageMetaDecidedTest :: [].{}

# W0 tests of the decisions of slice 320 (Design Q728, docs/slices/320-package-toml.md section 8): Q-320-3 (description), Q-320-4 (tags), Q-320-5 (license and docs).
# The expected values come from the decisions, not from a run. The first file (PackageMetaTest.roc) has the other cases.
# A TOML escape (`\n`, `\t`, `\u007F`, `\u0085`) is written in the TOML text, so that the file is valid TOML and the value has the control character.

none : PackageMeta.Fields
none = { description: Err(None), tags: [], license: Err(None), docs: Err(None) }

of_text : Str -> PackageMeta.Fields
of_text = |text| PackageMeta.of_bytes(text.to_utf8())

# The Roc string `\\n` is the 2 characters backslash and n: the TOML escape of a line end.
desc = |value| of_text("description = \"${value}\"\n")

shown = |text| { ..none, description: Ok(text) }

# ---- Q-320-3: the description is cleaned as the GitHub one (G3 of slice 312), then the length is checked ----

# A line end, a tab, DEL and a C1 control character (U+0085) become one space.
expect desc("a\\nb") == shown("a b")
expect desc("a\\tb") == shown("a b")
expect desc("a\\u007Fb") == shown("a b")
expect desc("a\\u0085b") == shown("a b")
expect desc("a\\r\\nb") == shown("a b")
expect desc("a\\u0000b") == shown("a b")

# A run of spaces (also of controls) is one space. The ends are trimmed.
expect desc("a    b") == shown("a b")
expect desc("a \\n \\t b") == shown("a b")
expect desc("  a  ") == shown("a")
expect desc("\\n\\ta\\n") == shown("a")

# Nothing is left: the field is absent.
expect desc("\\n") == none
expect desc("   ") == none
expect desc("\\t \\n \\u0085") == none

# The other fields stay when the description is absent.
expect of_text("description = \"\\n\"\nlicense = \"MIT\"\n") == { ..none, license: Ok("MIT") }

# A text of a multi-line TOML string has line ends: they become spaces.
expect of_text("description = \"\"\"\nfirst line\nsecond line\"\"\"\n") == shown("first line second line")

# The length is checked AFTER the cleaning, in code points: 200 pass, 201 are absent (no cut).
expect desc("${Str.repeat("a", 200)}") == shown(Str.repeat("a", 200))
expect desc("\\n${Str.repeat("a", 200)}  \\t") == shown(Str.repeat("a", 200))
expect desc("${Str.repeat("a", 201)}") == none
expect desc("${Str.repeat("a", 200)}\\nb") == none

# A raw text over 200 code points whose cleaned text is shorter passes: 50 times `a` and 4 spaces is 250 code points raw and 99 after.
expect desc(Str.repeat("a    ", 50)) == shown(Str.join_with(List.repeat("a", 50), " "))

# Emoji and other letters stay, and count as one code point each.
expect desc("${Str.repeat("🚀", 200)}") == shown(Str.repeat("🚀", 200))
expect desc("\\n${Str.repeat("🚀", 201)}") == none

# ---- Q-320-4: tags are lower-cased (ASCII), then the form and the 30 bytes are checked, duplicates are dropped, then the first 8 stay ----

tagged = |items| of_text("tags = ${items}\n")

tags_of = |list| { ..none, tags: list }

# An upper-case tag is lower-cased.
expect tagged("[\"SQL\", \"Query-Builder\", \"DuckDB2\"]") == tags_of(["sql", "query-builder", "duckdb2"])

# A duplicate that differs only in letter case is a duplicate: the first one stays, in lower case.
expect tagged("[\"SQL\", \"sql\", \"Sql\"]") == tags_of(["sql"])
expect tagged("[\"sql\", \"b\", \"SQL\"]") == tags_of(["sql", "b"])

# A dropped word in upper case is dropped.
expect tagged("[\"ROC\", \"Package\", \"LIBRARY\", \"Platform\", \"Roc-Lang\", \"x\"]") == tags_of(["x"])

# The form is checked after the lower-casing: a bad character stays bad (an underscore, a space, a letter that is not ASCII).
expect tagged("[\"A_B\", \"-X\", \"X-\", \"A B\", \"É\", \"ok\"]") == tags_of(["ok"])

# The 30 bytes are checked on the lower-case text (the same length).
expect tagged("[\"${Str.repeat("A", 30)}\", \"${Str.repeat("A", 31)}\"]") == tags_of([Str.repeat("a", 30)])

# 9 valid tags: the first 8 stay (the field stays, it is not absent).
expect tagged("[\"a\", \"b\", \"c\", \"d\", \"e\", \"f\", \"g\", \"h\", \"i\"]") == tags_of(["a", "b", "c", "d", "e", "f", "g", "h"])
expect tagged("[\"a\", \"b\", \"c\", \"d\", \"e\", \"f\", \"g\", \"h\"]") == tags_of(["a", "b", "c", "d", "e", "f", "g", "h"])

# Duplicates and bad tags come before the limit: 8 different valid tags stay, also when 12 are in the list.
expect tagged("[\"a\", \"a\", \"b\", \"B\", \"c\", \"d\", \"e\", \"f\", \"g\", \"h\", \"i\", \"j\"]") == tags_of(["a", "b", "c", "d", "e", "f", "g", "h"])
expect tagged("[\"-x\", \"a\", \"roc\", \"b\", \"c\", \"d\", \"e\", \"f\", \"g\", \"h\", \"A\", \"i\"]") == tags_of(["a", "b", "c", "d", "e", "f", "g", "h"])

# A tag that is the 9th different one is dropped, also when its twin in other letter case is the 3rd.
expect tagged("[\"a\", \"b\", \"c\", \"d\", \"e\", \"f\", \"g\", \"h\", \"C\", \"I\"]") == tags_of(["a", "b", "c", "d", "e", "f", "g", "h"])

# An item that is not a text is still a dropped tag, and the limit counts the tags that are left.
expect tagged("[1, \"a\", true, \"b\", \"c\", \"d\", \"e\", \"f\", \"g\", \"h\", \"i\", \"j\"]") == tags_of(["a", "b", "c", "d", "e", "f", "g", "h"])

# ---- Q-320-5: license and docs ----

lic = |value| of_text("license = ${value}\n")

docs = |value| of_text("docs = ${value}\n")

# A control character in the license: the field is absent. A line end, a tab, DEL and a C1 character.
expect lic("\"MIT\\nOR Apache-2.0\"") == none
expect lic("\"MIT\\tOR Apache-2.0\"") == none
expect lic("\"MIT\\u007F\"") == none
expect lic("\"MIT\\u0085\"") == none
expect lic("\"\\u0000MIT\"") == none
expect lic("\"MIT\\r\"") == none
expect of_text("license = \"MIT\\n\"\ndocs = \"https://a.org\"\n") == { ..none, docs: Ok("https://a.org") }

# No trim: a space at an end is part of the text and stays. A text of spaces only has 1 byte or more, so it is a value too.
expect lic("\" MIT\"") == { ..none, license: Ok(" MIT") }
expect lic("\"MIT \"") == { ..none, license: Ok("MIT ") }
expect lic("\"MIT  OR  Apache-2.0\"") == { ..none, license: Ok("MIT  OR  Apache-2.0") }

# A control character in the docs: the field is absent.
expect docs("\"https://a.org/x\\ny\"") == none
expect docs("\"https://a.org/\\t\"") == none
expect docs("\"https://a.org/\\u007F\"") == none
expect docs("\"https://a.org/\\u0085\"") == none
expect docs("\"https://a.org\\r\\n\"") == none
expect docs("\"\\nhttps://a.org\"") == none

# No trim for the docs: a space before `https://` means that the text does not start with it. A space at the end stays.
expect docs("\" https://a.org\"") == none
expect docs("\"https://a.org \"") == { ..none, docs: Ok("https://a.org ") }

# `https://` needs a host: the text after it has 1 byte or more, and the host is not empty.
expect docs("\"https://\"") == none
expect docs("\"https:///path\"") == none
expect docs("\"https://?q=1\"") == none
expect docs("\"https://#top\"") == none
expect docs("\"https://a\"") == { ..none, docs: Ok("https://a") }
expect docs("\"https://a.org/x?q=1#top\"") == { ..none, docs: Ok("https://a.org/x?q=1#top") }
expect docs("\"https://localhost:8080/\"") == { ..none, docs: Ok("https://localhost:8080/") }

# The scheme is exact lower case: `HTTPS://` and `Https://` are not `https://`.
expect docs("\"HTTPS://a.org\"") == none
expect docs("\"Https://a.org\"") == none
expect docs("\"hTTps://a.org\"") == none
expect docs("\"https://A.ORG/Path\"") == { ..none, docs: Ok("https://A.ORG/Path") }
