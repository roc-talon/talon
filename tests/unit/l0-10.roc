app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 10: `roc test` runs the `expect`s of the unit modules that it imports. Slice 269b: ReleasesTest calls functions that do not exist yet (red on purpose), so it has a driver of
# its own and no other unit module is red with it. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ReleasesTest

main! = |_args| Ok({})
