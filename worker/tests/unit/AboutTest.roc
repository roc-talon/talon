import lib.About

AboutTest :: [].{}

# W0 tests of worker/lib/About.roc (slice 312a, docs/slices/312-github-about.md G2 to G5; Registry R-MD1, R-MD5, R-MD7). The body is the answer of GET /repositories/{id}.
# The expected values come from the rules, not from a run.

# A body with the members that GitHub always gives, and the members of the test after them.
repo = |extra| "{\"id\":600,\"node_id\":\"R_x\",\"name\":\"lib\",\"full_name\":\"acme/lib\",\"private\":false,\"owner\":{\"login\":\"acme\",\"id\":60}${extra},\"visibility\":\"public\"}"

with_description = |json| repo(",\"description\":${json}")

with_topics = |json| repo(",\"topics\":${json}")

with_license = |json| repo(",\"license\":${json}")

none : About.Fields
none = { description: Err(None), tags: [], license: Err(None) }

# The text of a description of the body: the JSON text is built here, so a test names the characters.
described = |text| About.of_repo(with_description("\"${text}\""))

shown = |text| Ok({ ..none, description: Ok(text) })

tagged = |tags| About.of_repo(with_topics(tags))

tags_of = |list| Ok({ ..none, tags: list })

# ---- G2: a member that is missing, null or of another type is absent; the other members stay ----

# G2: all 3 fields present.
expect About.of_repo(repo(",\"description\":\"A SQL toolkit\",\"topics\":[\"sql\",\"database\"],\"license\":{\"key\":\"mit\",\"name\":\"MIT License\",\"spdx_id\":\"MIT\",\"url\":\"https://api.github.com/licenses/mit\"}")) == Ok({ description: Ok("A SQL toolkit"), tags: ["sql", "database"], license: Ok("MIT") })

# G2: no member of the 3: all absent. `{}` is a JSON object.
expect About.of_repo("{}") == Ok(none)
expect About.of_repo(repo("")) == Ok(none)

# G2: `null` is absent (GitHub gives `"description":null` for no text and `"license":null` for no licence).
expect About.of_repo(repo(",\"description\":null,\"topics\":null,\"license\":null")) == Ok(none)
expect About.of_repo(with_license("{\"key\":\"other\",\"spdx_id\":null}")) == Ok(none)

# G2: a wrong type makes only that field absent. The field next to it stays.
expect About.of_repo(repo(",\"description\":5,\"topics\":[\"sql\"],\"license\":{\"spdx_id\":\"MIT\"}")) == Ok({ description: Err(None), tags: ["sql"], license: Ok("MIT") })
expect About.of_repo(repo(",\"description\":true,\"topics\":\"sql\",\"license\":{\"spdx_id\":\"MIT\"}")) == Ok({ description: Err(None), tags: [], license: Ok("MIT") })
expect About.of_repo(repo(",\"description\":[\"a\"],\"topics\":5,\"license\":\"MIT\"")) == Ok(none)
expect About.of_repo(repo(",\"description\":{\"a\":1},\"topics\":{\"a\":1},\"license\":5")) == Ok(none)
expect About.of_repo(repo(",\"description\":\"text\",\"topics\":[\"sql\"],\"license\":{\"spdx_id\":5}")) == Ok({ description: Ok("text"), tags: ["sql"], license: Err(None) })
expect About.of_repo(repo(",\"description\":\"text\",\"license\":{\"spdx_id\":[\"MIT\"]}")) == Ok({ ..none, description: Ok("text") })

# G2: only the top-level members count. A member of that name inside another object is not read.
expect About.of_repo(repo(",\"template_repository\":{\"description\":\"other\",\"topics\":[\"x\"]}")) == Ok(none)

# G2: BadRepo only when the body is not a JSON object.
expect About.of_repo("") == Err(BadRepo)
expect About.of_repo("not json") == Err(BadRepo)
expect About.of_repo("{\"description\":") == Err(BadRepo)
expect About.of_repo("[]") == Err(BadRepo)
expect About.of_repo("[{\"description\":\"a\"}]") == Err(BadRepo)
expect About.of_repo("null") == Err(BadRepo)
expect About.of_repo("5") == Err(BadRepo)
expect About.of_repo("\"text\"") == Err(BadRepo)

# ---- G3: the description ----

# G3: a plain text stays.
expect described("A SQL toolkit for Roc") == shown("A SQL toolkit for Roc")

# G3: emoji and other letters stay.
expect described("Fast 🚀 parser") == shown("Fast 🚀 parser")
expect described("Zażółć gęślą jaźń, 数据库") == shown("Zażółć gęślą jaźń, 数据库")

# G3: a control character becomes a space: a new line, a return, a tab, U+0001, U+007F and a C1 character (U+0085), as R-YK6.
expect described("line one\\nline two") == shown("line one line two")
expect described("one\\r\\ntwo") == shown("one two")
expect described("a\\tb") == shown("a b")
expect described("a\\u0001b") == shown("a b")
expect described("a\\u007fb") == shown("a b")
expect described("a\\u0085b") == shown("a b")

# G3: a run of spaces is one space.
expect described("a   b    c") == shown("a b c")
expect described("a \\n \\t b") == shown("a b")

# G3: the ends are trimmed.
expect described("  hi  ") == shown("hi")
expect described("\\n hi \\t") == shown("hi")

# G3: an empty text, only spaces, or only control characters: absent.
expect described("") == Ok(none)
expect described("   ") == Ok(none)
expect described("\\n\\t \\r\\n") == Ok(none)

# G3: 200 code points stay. 201 code points: the first 199 and `…` (200 code points).
expect described(Str.repeat("a", 200)) == shown(Str.repeat("a", 200))
expect described(Str.repeat("a", 201)) == shown("${Str.repeat("a", 199)}…")
expect described(Str.repeat("a", 5000)) == shown("${Str.repeat("a", 199)}…")

# G3: the count is in code points, not bytes. 200 and 201 of a letter with 2 bytes; the cut is beside a 2 byte code point.
expect described(Str.repeat("é", 200)) == shown(Str.repeat("é", 200))
expect described("${Str.repeat("é", 199)}xx") == shown("${Str.repeat("é", 199)}…")
expect described(Str.repeat("é", 201)) == shown("${Str.repeat("é", 199)}…")

# G3: the cut is never inside a code point. An emoji (4 bytes) is the code point 199: it stays. It is the code point 200 of 201: it goes, whole.
expect described("${Str.repeat("a", 198)}🚀bcd") == shown("${Str.repeat("a", 198)}🚀…")
expect described("${Str.repeat("a", 199)}🚀") == shown("${Str.repeat("a", 199)}🚀")
expect described("${Str.repeat("a", 199)}🚀b") == shown("${Str.repeat("a", 199)}…")

# G3: the order is: control characters, runs of spaces, trim, then the length. 260 code points with a long run of spaces are 161 after the run is one space: no cut.
expect described("${Str.repeat("a", 150)}${Str.repeat(" ", 100)}${Str.repeat("b", 10)}") == shown("${Str.repeat("a", 150)} ${Str.repeat("b", 10)}")
expect described("${Str.repeat(" ", 50)}${Str.repeat("a", 200)}${Str.repeat("\\n", 50)}") == shown(Str.repeat("a", 200))

# ---- G4: the tags ----

# G4: the order of GitHub stays (it is not sorted).
expect tagged("[\"zeta\",\"alpha\",\"db\"]") == tags_of(["zeta", "alpha", "db"])

# G4: no `topics`, or an empty list: no tag.
expect tagged("[]") == Ok(none)

# G4: lower case.
expect tagged("[\"SQL\",\"Sqlite\",\"Key-Value\"]") == tags_of(["sql", "sqlite", "key-value"])

# G4: the dropped words (R-MD1), also with capital letters. They are not counted.
expect tagged("[\"roc\",\"sql\",\"Roc-Lang\",\"package\",\"library\",\"platform\",\"db\",\"ROC\"]") == tags_of(["sql", "db"])
expect tagged("[\"roc\",\"roc-lang\",\"package\",\"library\",\"platform\"]") == Ok(none)

# G4: a word that only has a dropped word inside stays.
expect tagged("[\"roc-parser\",\"libraries\",\"my-package\",\"roclang\"]") == tags_of(["roc-parser", "libraries", "my-package", "roclang"])

# G4: no duplicate. The first one stays, also when the second has other capital letters.
expect tagged("[\"sql\",\"SQL\",\"db\",\"sql\"]") == tags_of(["sql", "db"])

# G4: the form of R-MD1: `a` to `z`, `0` to `9` and `-`, not first and not last. A tag with another form is dropped, and the others stay.
expect tagged("[\"c++\",\"-lead\",\"trail-\",\"has space\",\"under_score\",\"\",\"caf\\u00e9\",\"-\",\"ok-tag\",\"a--b\",\"9lives\",\"a\"]") == tags_of(["ok-tag", "a--b", "9lives", "a"])

# G4: at most 30 bytes. 30 stays, 31 goes.
expect tagged("[\"${Str.repeat("a", 30)}\",\"${Str.repeat("a", 31)}\",\"b\"]") == tags_of([Str.repeat("a", 30), "b"])

# G4: the first 8 that are left. The dropped words and the bad forms do not use a place.
expect tagged("[\"t1\",\"t2\",\"t3\",\"t4\",\"t5\",\"t6\",\"t7\",\"t8\",\"t9\",\"t10\"]") == tags_of(["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8"])
expect tagged("[\"roc\",\"library\",\"C++\",\"t1\",\"T1\",\"t2\",\"t3\",\"t4\",\"t5\",\"t6\",\"t7\",\"t8\",\"t9\"]") == tags_of(["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8"])
expect tagged("[\"t1\",\"t2\",\"t3\",\"t4\",\"t5\",\"t6\",\"t7\",\"t8\"]") == tags_of(["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8"])

# ---- G5: the licence ----

# G5: the `spdx_id` is the licence.
expect About.of_repo(with_license("{\"key\":\"apache-2.0\",\"name\":\"Apache License 2.0\",\"spdx_id\":\"Apache-2.0\"}")) == Ok({ ..none, license: Ok("Apache-2.0") })

# G5: `NOASSERTION` (GitHub does not know the licence), an empty text and `null`: absent.
expect About.of_repo(with_license("{\"key\":\"other\",\"name\":\"Other\",\"spdx_id\":\"NOASSERTION\"}")) == Ok(none)
expect About.of_repo(with_license("{\"key\":\"other\",\"spdx_id\":\"\"}")) == Ok(none)
expect About.of_repo(with_license("{\"key\":\"other\"}")) == Ok(none)
expect About.of_repo(with_license("null")) == Ok(none)
