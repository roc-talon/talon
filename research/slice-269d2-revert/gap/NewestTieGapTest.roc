import lib.Toolchain

NewestTieGapTest :: [].{}

# Gap of mutant M1 (`Toolchain.newest_auto`: a tie keeps the EARLIER id, no `rev`). Slice 269d2, B7, RQ1 (a), 8.8 table ("on a tie the later id wins").
# The 2 tag forms of one nightly (same day, same sha) are one compiler: `Pin.same_id`, so `Pin.newest` finds them equal. The old rule (the last id of `auto`) takes the LATER id of the list.
# No row of `ToolchainTest` or `NoRankTest` gives 2 equal ids to `newest_auto`.
long_form = "nightly-2026-July-23-abc1234"

num_form = "nightly-2026-07-23-abc1234"

pick = |ids| Toolchain.newest_auto({ ids, times: [] })

expect pick([long_form, num_form]) == Ok(num_form)
expect pick([num_form, long_form]) == Ok(long_form)
