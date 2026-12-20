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
}
