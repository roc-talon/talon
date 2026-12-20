app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 37: `roc test` runs the `expect`s of the unit modules that it imports. Slice 314c2b (docs/slices/314c2b-publish-yank-audit.md, Design Q724): AppPubTest is red until `Publish.writes`, `Publish.named` and `YankCheck.target` exist, `yank` takes `--tool`, and `AuditCheck.state_of` reads `apps` of a tool, so it has a driver of its own.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import AppPubTest

main! = |_args| Ok({})
