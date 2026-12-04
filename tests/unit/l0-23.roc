app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 23: `roc test` runs the `expect`s of the unit modules that it imports. Slice 291 (R-ST20, Design Q692 D9): SetupHintTest is red until `Setup.end_hint` exists, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import SetupHintTest

main! = |_args| Ok({})
