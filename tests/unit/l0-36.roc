app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 36: `roc test` runs the `expect`s of the unit modules that it imports. Slice 314c2a, section 10 (docs/slices/314c2-tln.md, Design Q727): Appname2Test is red until `AppName.local_choice`, `XCache.same_app`, `Index.tool_candidates` and `ToolKind.choose_apps` exist, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import Appname2Test

main! = |_args| Ok({})
