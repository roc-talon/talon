app [main!] { lib: "../../cli/lib/main.roc" }

# l0 driver 44: `roc test` runs the `expect`s of the unit modules that it imports. Slice 346 (docs/slices/346-rerun-facts.md, Design Q747 (2)): HiddenmovableTest checks the compilers that min-release-age
# alone hides from the movable nightly of `tln upgrade X`. Its own driver: until the code has the new name `NightlyPlan.hidden_movable`, only this driver does not compile.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import HiddenmovableTest

main! = |_args| Ok({})
