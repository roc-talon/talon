app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 14: `roc test` runs the `expect`s of the unit modules that it imports. Slice 277b2: SafeAgeTest is red until `Nightlies.visible` reads the time of the plain row for a twin (Q277-12 (a)), so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import SafeAgeTest

main! = |_args| Ok({})
