app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 15: `roc test` runs the `expect`s of the unit modules that it imports. Slice 277c: SafeEvidenceTest has a driver of its own (docs/slices/277-safe-twins.md, section 9e).
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import SafeEvidenceTest

main! = |_args| Ok({})
