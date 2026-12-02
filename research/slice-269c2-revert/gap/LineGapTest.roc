import lib.Pin

LineGapTest :: [].{}

# R-UP1 Q648 Q269c2-4 (a), gap of mutant M1 (`Pin.same_line`: an id of no line is in a line with itself): an id of no line (`git-`, `link-`, `copy-`, any other text) is in no line, also with itself.
# The 2 rows of "Q269c2-4 (a)" in NightlyplanTest give the same result with or without this rule, because the list has no id that equals H. This row asks the rule itself.
expect Pin.same_line("link-mine", "link-mine") == Bool.False
expect Pin.same_line("git-mine", "git-mine") == Bool.False
expect Pin.same_line("copy-mine", "copy-mine") == Bool.False
expect Pin.same_line("something-else", "something-else") == Bool.False
# Guards: a line with itself, and the 2 tag forms of the nightly line.
expect Pin.same_line("nightly-2026-10-09-258ab27", "nightly-2026-10-14-38a3029") == Bool.True
expect Pin.same_line("0.1.0", "0.2.0") == Bool.True
expect Pin.same_line("0.1.0-rc1", "0.1.0") == Bool.True
expect Pin.same_line("nightly-2026-10-09-258ab27", "0.1.0") == Bool.False
