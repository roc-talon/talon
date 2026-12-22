app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 43: `roc test` runs the `expect`s of the unit modules that it imports. Slice 338 (docs/slices/338-default-note-hidden-newer.md, Design Q742): HiddennewerTest checks the note of the
# compilers that min-release-age hides from the R-SO14 pick, and the default of a tool command after the unpack download. Its own driver: until the code has the 2 new names, only this driver does not compile.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import HiddennewerTest

main! = |_args| Ok({})
