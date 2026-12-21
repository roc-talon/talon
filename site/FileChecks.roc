import records.About
import lib.Catalog
import Api
import Make
import lib.Docs

## Checks of slice 322b (docs/slices/322-example-and-module-docs.md, rule S-85): the example, the docs link and the module links of the package page (`Make.pkg`), and the card.
## They run with `roc test checks.roc`. The catalogue part (S-82 to S-84) is in `tests/unit/FileTest.roc`. Not tested: the derived links (Q-322-1) and the template (e2e).
## Red now: `Make.pkg` gives `example: []`, `docs: Err(Missing)` and no module link.
FileChecks :: [].{}

facts : Catalog.Facts
facts = { kind: Package, exposed: ["Random", "Bad Name"], target_names: [], size: 0, deps: [], about: Catalog.no_file, derived: Unchecked }

base : Catalog.Package
base = { key: "roc-lang/basic-cli", name: "roc-lang/basic-cli", owner: "roc-lang", repo: "basic-cli", shown: Err(None), prefix: "", kind: Package, newest: Ok("0.29.0"), moved: Err(None), published_at: 10, modules: ["Random", "Bad Name"], target_names: [], size: 0, siblings: [], versions: [{ version: "0.30.0", hash: "h3", published_at: 12, state: Yanked("bad"), facts: Ok(facts) }, { version: "0.29.0", hash: "h2", published_at: 10, state: Ok, facts: Ok(facts) }], meta: { description: Ok("Repo text"), tags: [], readme: Err(Missing), examples: Err(Missing), license: Err(Missing), ratings: [] } }

# The package with this file on its shown version (0.29.0) and another file on the yanked 0.30.0.
with_file : About.File -> Catalog.Package
with_file = |file| {
	data = Catalog.apply_files({ entries: [base] }, [{ hash: "h2", about: file }, { hash: "h3", about: { ..Catalog.no_file, example: Ok("```roc\nyanked = 1\n```"), module_docs: Ok("https://yanked.org/{module}/") } }])
	Catalog.find(data, "roc-lang/basic-cli") ?? base
}

page : About.File -> Api.Pkg
page = |file| {
	p = with_file(file)
	Make.pkg({ entries: [p] }, p, { now: 20, urls: Dict.empty(), compat: NothingTested })
}

no_file = Catalog.no_file

# S-85: the parts of the example of the shown version (not of the yanked one).
expect page({ ..no_file, example: Ok("Read a line:\n\n```roc\nline = Stdin.line!()?\n```") }).example == [Text("Read a line:"), Code("line = Stdin.line!()?")]

# S-85: no example, or a stored text that is not a valid example: no part (the page has no Example section).
expect page(no_file).example == []
expect page({ ..no_file, example: Ok("```roc\nnot closed") }).example == []

# S-85: the text is kept as it is; the template escapes it.
expect page({ ..no_file, example: Ok("<b>x</b>\n\n```roc\n\"<script>\"\n```") }).example == [Text("<b>x</b>"), Code("\"<script>\"")]

# S-85: the module links. The template of basic-cli and the shown version 0.29.0 (the yanked 0.30.0 is not used). A module name that M5 refuses has no link.
expect {
	mods = page({ ..no_file, module_docs: Ok("https://roc-lang.github.io/basic-cli/{version}/{module}/") }).modules
	mods == [{ name: "Random", url: Ok("https://roc-lang.github.io/basic-cli/0.29.0/Random/") }, { name: "Bad Name", url: Err(Missing) }]
}

# S-85: no template, or a stored template that is not valid: the modules have no link.
expect page(no_file).modules == [{ name: "Random", url: Err(Missing) }, { name: "Bad Name", url: Err(Missing) }]
expect page({ ..no_file, module_docs: Ok("http://a.org/{module}/") }).modules.map(|m| m.url) == [Err(Missing), Err(Missing)]

# S-85: the docs link of the file: only an https URL with a host (the site checks it again, as `Make.safe_url`).
expect page({ ..no_file, docs: Ok("https://a.org/docs/") }).docs == Ok("https://a.org/docs/")
expect page({ ..no_file, docs: Ok("javascript:alert(1)") }).docs == Err(Missing)
expect page({ ..no_file, docs: Ok("https:///x") }).docs == Err(Missing)
expect page(no_file).docs == Err(Missing)

# S-83, R-MD1: the card and the page show the description of the file, the tags and the licence of the file.
expect {
	p = page({ ..no_file, description: Ok("Pkg text"), tags: ["cli"], license: Ok("UPL-1.0") })
	(p.card.description, p.tags, p.license) == (Ok("Pkg text"), ["cli"], Ok("UPL-1.0"))
}
expect Make.card(with_file({ ..no_file, description: Ok("Pkg text") }), 20).description == Ok("Pkg text")

# S-85: the page with an example and links goes through the seed of the first page (JSON) with no change.
expect {
	pkg = page({ ..no_file, example: Ok("Text\n\n```roc\nx = \"a\"\n```"), module_docs: Ok("https://a.org/{module}/") })
	seed : Api.Seed
	seed = { key: "k", at: 5, part: PkgPart(pkg) }
	Api.seed_of(Api.seed_text(seed)) == Ok(seed)
}

# ---- S-89 (Design Q730 (1), (3)) ----

# S-89: the version that the page shows has a derived template (`Found`) and no key: the modules link to it.
derived_page : About.File, Docs.Derived -> Api.Pkg
derived_page = |file, derived| {
	data = Catalog.apply_docs(Catalog.apply_files({ entries: [base] }, [{ hash: "h2", about: file }]), [{ hash: "h2", derived }])
	p = Catalog.find(data, "roc-lang/basic-cli") ?? base
	Make.pkg({ entries: [p] }, p, { now: 20, urls: Dict.empty(), compat: NothingTested })
}

cli_found = Found({ homepage: "https://roc-lang.github.io/basic-cli/", template: "https://roc-lang.github.io/basic-cli/{version}/{module}/", at: 1 })

expect derived_page(no_file, cli_found).modules == [{ name: "Random", url: Ok("https://roc-lang.github.io/basic-cli/0.29.0/Random/") }, { name: "Bad Name", url: Err(Missing) }]

# S-89: the key `module_docs` wins over the derived template.
expect derived_page({ ..no_file, module_docs: Ok("https://a.org/{module}/") }, cli_found).modules.map(|m| m.url) == [Ok("https://a.org/Random/"), Err(Missing)]

# S-89: an absent or unchecked result: no link.
expect derived_page(no_file, Absent({ homepage: "https://roc-lang.github.io/basic-cli/", at: 1 })).modules.map(|m| m.url) == [Err(Missing), Err(Missing)]

# S-89, Q730 (2): the homepage is never the docs link of the page.
expect derived_page(no_file, cli_found).docs == Err(Missing)

# S-89, X8 (Q730 (3)): an example with text and no code block is shown.
expect page({ ..no_file, example: Ok("Use it with any platform.") }).example == [Text("Use it with any platform.")]
