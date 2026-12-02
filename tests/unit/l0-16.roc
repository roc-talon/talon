app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 16: `roc test` runs the `expect`s of the unit modules that it imports. Slice 269c2: LineWindowTest calls the field `held` of `ClosureRequest.Domain`, LineToolTest calls `ToolCompiler.candidates_for` and LineSwitchTest calls `NightlyPlan.switch_line`
# and `switch_note`. None of them exists yet (red on purpose), so they have a driver of their own and no other unit module is red with them. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import LineWindowTest
import LineToolTest
import LineSwitchTest

main! = |_args| Ok({})
