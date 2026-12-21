app [main!] { records: "../main.roc" }

# W0 driver: `roc test` runs the `expect`s of the unit modules that it imports. Each unit module of this dir is imported by exactly one driver.

import AboutTest
import AboutHomepageTest
import AppsTest
import DerivedNameTest
import IdTest
import CompilerIdTest
import CodeTest
import CompatTest
import CompatHintTest
import AnswerTest
import ProblemTest
import WireTest
import WorkTest
import AuditTest
import SortedTest
import MoveTest
import OwnerChangedTest
import YankTest
import YankPageTest
import TlogTest
import WindowsTest
import ModuleDocsTest
import AboutFileTest
import VersionPrefixTest
import YankedByTest

main! = |_args| Ok({})
