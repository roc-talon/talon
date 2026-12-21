## The key `module_docs` of `package.toml` (slice 322, docs/slices/322-example-and-module-docs.md, rules M1 to M5): a URL template of the docs page of one module.
## Example: `https://roc-lang.github.io/basic-cli/{version}/{module}/`. Pure. No dependency. The Worker checks the template, the website makes the links.
## The tests are `packages/records/tests/ModuleDocsTest.roc`.
ModuleDocs :: [].{

	## M1: the most bytes of the template.
	max_bytes : U64
	max_bytes = 500

	## M1 to M3: the template when it is valid, else `Err(None)` (R-MD5: the field is absent).
	check : Str -> Try(Str, [None])
	check = |_template| crash "todo"

	## M4, M5: the link of one module of one version. `Err(None)` when the template is not valid (`check`), or the module or the version has a byte that M5 does not allow.
	link : Str, { version : Str, name : Str } -> Try(Str, [None])
	link = |_template, _of| crash "todo"

	## H1 (slice 322, Design Q730 (1)): the most bytes of a homepage (after the `/` is added), so that a derived template has at most `max_bytes`.
	max_homepage_bytes : U64
	max_homepage_bytes = 400

	## H1: the GitHub `homepage` of a repository as the base of a derived template, else `Err(None)`. The Worker cleans it before it stores it (R-RE28), and the website checks it again.
	## Spaces and tabs at the ends are cut. Then: starts with `https://` (lower case), a host of at least 1 byte, no byte below 0x21, no DEL, none of `? # { } \\ " < > '`.
	## A `/` is added at the end when it is missing. At most `max_homepage_bytes` bytes. The letter case of the rest does not change.
	homepage : Str -> Try(Str, [None])
	homepage = |_text| crash "todo"

	## S-87: the derived templates of a homepage (H1), in the order of the checks: layout A `<homepage>{version}/{module}/`, then layout B `<homepage>{module}/`. `[]` when `homepage` refuses the text.
	derived : Str -> List(Str)
	derived = |_text| crash "todo"
}
