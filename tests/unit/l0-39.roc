app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 38: `roc test` runs the `expect`s of the unit modules that it imports. Slice 317 (docs/slices/317-header-spelling.md): HeaderspellingTest is red until `Ident.same_form` exists and the group compares use it, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import HeaderspellingTest

main! = |_args| Ok({})
