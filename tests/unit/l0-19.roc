app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 19: `roc test` runs the `expect`s of the unit modules that it imports. Slice 277c: SafeEvidenceNewTest calls functions and fields that do not exist yet (`Matrix.twin_rows`, `Matrix.twin_local`, `Gc.toolchains` `default`, `Manage.ls_report` `safe`, `SafeRoc.held` `note`, `Publish.facts` `listed`, `Publish.skipped` `unlisted`), so it has a driver of its own (docs/slices/277-safe-twins.md, section 9e).
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import SafeEvidenceNewTest

main! = |_args| Ok({})
