app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 32: `roc test` runs the `expect`s of the unit modules that it imports. Slice 313b (docs/slices/313-app-beside-platform.md section 9.3): AppBesideTest is red until `Publish.plan`, `read_of`, `needs_second` and `settle` exist,
# so it has a driver of its own. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import AppBesideTest

main! = |_args| Ok({})
