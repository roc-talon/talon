app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 24: `roc test` runs the `expect`s of the unit modules that it imports. Slice 296 (Design Q696, R-T30 step 2, R-NI8, R-NI17): ToolKnownTest is red until `ToolCompiler.known`, `ToolCompiler.question` and
# `ToolCompiler.question_allowed`, `ToolCompiler.tryable` and `ToolCompiler.declined_after_build` exist, so it has a driver of its own. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ToolKnownTest

main! = |_args| Ok({})
