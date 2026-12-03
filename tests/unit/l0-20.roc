app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 20: `roc test` runs the `expect`s of the unit modules that it imports. Slice 269c3: NewestLineTest calls the optional fields `Fetch.unbundler` `times`, `Toolchain.range_pick` `held` and `Outdated.range_of` `held`, which do not exist yet (red on purpose), so it has a driver of its own
# (docs/slices/269c-release-selection.md, "269c3 tests"). Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import NewestLineTest

main! = |_args| Ok({})
