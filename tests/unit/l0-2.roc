app [main!] { lib: "../../cli/lib/main.roc", resolve: "../../packages/resolve/main.roc" }

# l0 driver 2 of 8: `roc test` runs the `expect`s of the unit modules that it imports. Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import AgecompilerTest
import ExplainTest
import GithubTest
import LockedTest
import MembersTest
import OracleTest
import PathrocTest
import PickerTest
import PrivacyTest
import ProbefetchTest
import ProbesmokeTest
import RegcacheTest
import RemovalTest
import SelectorTest
import ShortnamesTest
import SolverifaceTest
import UnitsTest
import VarsTest

main! = |_args| Ok({})
