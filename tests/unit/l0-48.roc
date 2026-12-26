app [main!] { lib: "../../cli/lib/main.roc" }

# l0 driver 48: `roc test` runs the `expect`s of the unit modules that it imports. Slice 352 (docs/slices/352-short-keys.md, Design Q753): ShortkeysTest checks
# `Vars.short_keys`, `Vars.request_shorts`, `Vars.with_matches`, `Vars.full_name_writes` and `IntentEdit.set_values`, the short keys of `talon.toml` with a registry. Its own driver: until the code
# has these functions, only this driver does not compile.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ShortkeysTest

main! = |_args| Ok({})
