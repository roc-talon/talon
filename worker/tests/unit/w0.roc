app [main!] { base58: "https://github.com/Karakatiza666/roc-base58/releases/download/0.2.0/Et5PLHREoFdP2utHnW6UKQUo9F1bfcNZKj6AeP5wTAGP.tar.zst", header: "https://github.com/Karakatiza666/roc-app-header/releases/download/0.2.0/FzQMiNUEVVqPzCqcXZjQvnYUEFJUshLZK63tCPytRyNU.tar.zst", jwt: "https://github.com/Karakatiza666/roc-jwt/releases/download/0.0.2/7ESeFAzCDh6EXL1J5Mv4ThPDuPq6tUb9EgL5ur6Y8J7f.tar.zst", lib: "../../lib/main.roc", records: "../../../packages/records/main.roc", semver: "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst", tar: "https://github.com/Karakatiza666/roc-tar/releases/download/0.0.2/ynGk61syE32Lobjgwd3ZNRURf78xPGxr8Nzi1bSuhUr.tar.zst", toml: "https://github.com/Karakatiza666/roc-toml/releases/download/0.2.0/2jDX3pSSC7cpPb3iuoemnX1BkYJfsxQTHB2p2vBsUzz7.tar.zst" }

# W0 driver: `roc test` runs the `expect`s of the unit modules that it imports. Each unit module of this dir is imported by exactly one driver.

import AboutTest
import AboutHomepageTest
import AlertTest
import AppBesideTest
import AppNameTest
import ClientTest
import ClosureQueryTest
import ClosureSpellingTest
import HintsTest
import IdentityTest
import IngestTest
import IngestLimitsTest
import LoginKeysTest
import LoginTest
import LogPathTest
import LogStepTest
import LogTriggerTest
import MoveTest
import CompatTest
import CompatReadsTest
import DailyTest
import GithubAppTest
import OidcTest
import PackageMetaTest
import PackageMetaDecidedTest
import PackageMetaModuleDocsTest
import PathEntryTest
import PrefixTest
import ArchiveReadTest
import ProblemTest
import Q735Test
import Q738Test
import PublishTest
import RatingTest
import ReadsTest
import ReconcileTest
import ReleaseCronTest
import ReleaseRowsTest
import RouteTest
import SafeTwinsTest
import ShortsTest
import SpellingTest
import ToolchainsTest
import VersionTest
import WebhookTest
import YankTest
import ZeroHashTest

main! = |_args| Ok({})
