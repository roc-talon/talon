app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 41: `roc test` runs the `expect`s of the unit modules that it imports. Slice 329b (docs/slices/329-version-in-prefix.md, V10): StableFormTest is red until `Ident.stable_form` exists, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import StableFormTest

main! = |_args| Ok({})
