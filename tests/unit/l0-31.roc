app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 31: `roc test` runs the `expect`s of the unit modules that it imports. Slice 305 (Design Q712; CLI R-CH3 to R-CH17): ChanneltagTest and ChannelidTest are red until the new and changed
# names of `Channel` (`parse_id` with `prefix`, `tag_prefix_check` with `ReservedPrefix`, `prefix_given`, `prefix_taken`, `taken_text`, `reserved_prefix_text`, `source_conflict`, `conflict_text`,
# `update_ref`, `bad_selector_text`, `old_dir`) exist, so they have a driver of their own. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import ChanneltagTest
import ChannelidTest

main! = |_args| Ok({})
