app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 37: `roc test` runs the `expect`s of the unit modules that it imports. Slice 318 (docs/slices/318-unknown-repo-app.md): UnknownrepoTest is red until `Index.send_candidates` exists, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import UnknownrepoTest

main! = |_args| Ok({})
