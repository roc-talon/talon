app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 42: `roc test` runs the `expect`s of the unit modules that it imports. Slice 329b (docs/slices/329-version-in-prefix.md, Design Q735): V10MatchTest checks V10 in each header-row match (the decisions of 2026-12-21).
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import V10MatchTest

main! = |_args| Ok({})
