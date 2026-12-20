app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 34: `roc test` runs the `expect`s of the unit modules that it imports. Slice 315 (docs/slices/315-tool-no-pin.md): ToolnopinTest is red until the functions of `ToolNoPin` exist, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ToolnopinTest

main! = |_args| Ok({})
