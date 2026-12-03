app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 21: `roc test` runs the `expect`s of the unit modules that it imports. Slice 269d2: StartpickTest calls `Toolchain.start_note`, which does not exist yet (docs/slices/269d-release-registry-client.md, "269d2 tests"), so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import StartpickTest

main! = |_args| Ok({})
