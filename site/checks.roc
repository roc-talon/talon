app [main!] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	lib: "lib/main.roc",
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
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
import FileChecks
import tests/unit/ReadmeTest
import tests/unit/ReadmeLinkTest
import tests/unit/ReadmeHtmlTest
import tests/unit/ReadmeViewTest
import tests/unit/LoadTest

main! = |_args| Ok({})
