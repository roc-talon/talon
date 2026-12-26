app [main!] { lib: "../../cli/lib/main.roc" }

# l0 driver 47: `roc test` runs the `expect`s of the unit modules that it imports. Slice 351 (docs/slices/351-add-key-want.md, Design Q752): WantsaddTest checks `Vars.wants_of_add`,
# the wants of a command with new names (`tln add`, `tln install <names>`). Its own driver: until the code has the new name, only this driver does not compile.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import WantsaddTest

main! = |_args| Ok({})
