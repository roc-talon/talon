app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# l0 driver 26: `roc test` runs the `expect`s of the unit modules that it imports. Slice 295 (Design Q692 D8, Q695, Q701; CLI R-DA17 to R-DA20; TESTING.md TW37): StripTest is red until the
# module `Strip` exists, so it has a driver of its own. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).
#
# The frame dump of TW37 (R-DA18): `roc tests/unit/l0-26.roc > docs/wait-anim/frames/frames.json` prints the frames of the Roc code (`Strip.dump`). StripTest checks that the committed file
# is equal to it.

import StripTest
import lib.Strip

main! = |_args| {
	echo!(Strip.dump({}))
	Ok({})
}
