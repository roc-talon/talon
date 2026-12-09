app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 28: `roc test` runs the `expect`s of the unit modules that it imports. Slice 302 (Design Q708 item 5; Design R-PH8): PathpinTest is red until `Channel.path_pin` and the new `Channel.path_build` exist, so it has a
# driver of its own. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import PathpinTest

main! = |_args| Ok({})
