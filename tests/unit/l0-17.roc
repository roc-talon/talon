app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 17: `roc test` runs the `expect`s of the unit modules that it imports. Slice 269d1: YankrowsTest calls functions of the yank of a compiler that do not exist yet (red on purpose: the module does not compile), so it has a driver of its own and no other unit module is red with it.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ReleasecheckTest
import YankrowsTest

main! = |_args| Ok({})
