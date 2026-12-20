app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 33: `roc test` runs the `expect`s of the unit modules that it imports. Slice 314b (docs/slices/314b-tool-kind.md): ToolkindTest is red until `ToolKind.choose`, `line` and `several_failure` exist, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ToolkindTest

main! = |_args| Ok({})
