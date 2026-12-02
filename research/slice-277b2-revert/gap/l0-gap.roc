app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# Driver of the gap tests (mutate.sh gap copies it, with SafeAgeGapTest, to tests/unit/ of the copy).
import SafeAgeGapTest

main! = |_args| Ok({})
