app [main!] { lib: "../../cli/lib/main.roc" }

# l0 driver 46: `roc test` runs the `expect`s of the unit modules that it imports. Slice 348 (docs/slices/348-group-merge.md, Design Q749): GroupmergeTest checks the merge of the items of one
# `group` text in a closure query (`ClosureRequest.merge_groups`), and that the first query and the second query of a held move send the merged groups. Its own driver: until the code has the new name, only this driver does not compile.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import GroupmergeTest

main! = |_args| Ok({})
