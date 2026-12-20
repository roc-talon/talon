app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 35: `roc test` runs the `expect`s of the unit modules that it imports. Slice 314c2a (docs/slices/314c2-tln.md): AppnameTest is red until the functions of `AppName`, `ToolKind.choose_apps`, `ToolKind.candidates_apps` and `Index.tool_candidates` exist, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import AppnameTest

main! = |_args| Ok({})
