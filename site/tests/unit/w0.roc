app [main!] {
	lib: "../../lib/main.roc",
	records: "../../../packages/records/main.roc",
}

import CatalogTest
import SearchTest
import PathsTest
import WordsTest
import FacetTest
import CompatViewTest

main! = |_args| Ok({})
