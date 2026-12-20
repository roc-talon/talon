app [main!] {
	lib: "lib/main.roc",
	records: "../packages/records/main.roc",
}

## Runs the `expect`s of the pure modules of the site: `roc test checks.roc`.
import AboutChecks
import AppBareChecks
import Api
import Head
import Look
import Make
import Shell

main! = |_args| Ok({})
