app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 27: `roc test` runs the `expect`s of the unit modules that it imports. Slice 301 (Design Q708; CLI R-CH6, R-CH14): ChannelheaderTest is red until the new names of `Channel`
# (`header_pinnable`, `fork_name`, `header_channel`, `header_tag`) exist, so it has a driver of its own. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ChannelheaderTest

main! = |_args| Ok({})
