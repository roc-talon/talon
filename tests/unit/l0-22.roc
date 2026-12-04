app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 22: `roc test` runs the `expect`s of the unit modules that it imports. Slice 285: FlagtableTest compares the table R-FL12 of DESIGN-CLI.md with `Args.allowed`. It is red until the spec rows of Design Q677 are in DESIGN-CLI.md, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import FlagtableTest

main! = |_args| Ok({})
