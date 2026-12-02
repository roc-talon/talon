app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 18: `roc test` runs the `expect`s of the unit modules that it imports. Slice 269d1: ReleaserowsTest (release rows, the leaf group of a release). Its functions exist, so it is red by value; it has a driver of its own so that no other unit module is red with it.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ReleaserowsTest

main! = |_args| Ok({})
