# Slice 269a: staged test blocks

Blocks of the test agent that need a function or a type that does not exist yet. They are not in `tests/unit/`, so that the l0 drivers keep compiling.
The code agent adds the function, then moves each block into the named test file (the test agent reviews the move). A `.roc.txt` file is Roc text, not compiled here.

| File | Goes to | Needs |
| --- | --- | --- |
| `PinApart.roc.txt` | `tests/unit/PinTest.roc` | `Pin.order` has a 4th result `Apart`. `Pin.line : Str -> [Nightly, Stable, User(Str), Other]` |
| `EpochsDirectOnly.roc.txt` | `tests/unit/EpochsTest.roc` | `Epochs.infer` input has `direct_only : List(Str)` (ids of releases that the registry does not list) |
| `BaseLockedOf.roc.txt` | a test of `Base.locked_of` (new unit module, or `ProxyTest.roc`) | `Base.locked_of` returns the failure of a pin that the parser reads and that is not an id |

## Frozen: -safe builds (the user, 2026-12-02)

Upstream builds `-safe` for a security reason (ReleaseSafe: a compiler bug that crafted "pure" code could exploit panics instead of corrupting memory). The user wants to think about supporting them, so NO active test pins acceptance or refusal of a `-safe` build.
`frozen-safe/` has what was removed: the whole L2 case `rl6-safe`, the `-safe` parts of `rl2-bad-pin` (projects p5, p11, their calls) and `rl3-bad-pin-outranked`, and the L0 rows (`L0-safe-rows.roc.txt`). Do not restore before the user decides.
Active (holds either way): `NightliesTest` "the list reader never takes the tag of a -safe release for the plain nightly, and a -safe asset is never picked for a plain id".

| File | Goes to | Needs |
| --- | --- | --- |
| `PublishSkipped.roc.txt` | `tests/unit/PublishTest.roc` | `Publish.skipped` (name proposed), the text of the TW24 proposal of `publish/rl1-release-fact` |
