import lib.About

AboutHomepageTest :: [].{}

# W0 tests of slice 322 (docs/slices/322-example-and-module-docs.md, rule H1; Registry R-RE28, R-MD7; Design Q730 (1)): the GitHub homepage of a repository answer.
# Red now: `About.homepage_of` is `crash "todo"`.

# H1: the member `homepage`, with a `/` added at the end. The other members do not matter.
expect About.homepage_of("{\"id\":500,\"homepage\":\"https://roc-lang.github.io/basic-cli\",\"description\":\"x\"}") == Ok("https://roc-lang.github.io/basic-cli/")
expect About.homepage_of("{\"homepage\":\"https://a.org/docs/\"}") == Ok("https://a.org/docs/")

# H1: missing, `null`, an empty text (GitHub sends `""` for a cleared homepage), another type: absent.
expect About.homepage_of("{\"id\":500}") == Err(None)
expect About.homepage_of("{\"homepage\":null}") == Err(None)
expect About.homepage_of("{\"homepage\":\"\"}") == Err(None)
expect About.homepage_of("{\"homepage\":5}") == Err(None)

# H1: a text that `ModuleDocs.homepage` refuses: absent.
expect About.homepage_of("{\"homepage\":\"http://a.org/\"}") == Err(None)
expect About.homepage_of("{\"homepage\":\"a.org\"}") == Err(None)
expect About.homepage_of("{\"homepage\":\"https://a.org/?x=1\"}") == Err(None)

# H1: a body that is not a JSON object: absent (the reconcile writes no row for it, G6).
expect About.homepage_of("not json") == Err(None)
expect About.homepage_of("[1]") == Err(None)

# H1: the 3 fields of `of_repo` do not change with a homepage.
expect About.of_repo("{\"description\":\"d\",\"homepage\":\"https://a.org/\"}") == Ok({ description: Ok("d"), tags: [], license: Err(None) })
