app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 25: `roc test` runs the `expect`s of the unit modules that it imports. Slice 294 (Design Q692 D8, Q695, Q697; CLI R-DA10 to R-DA16): ProgressTest is red until the module `Progress`
# (`look`, `due`, `line`, `end_line`, `sum`) exists, so it has a driver of its own. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ProgressTest

main! = |_args| Ok({})
