import records.ModuleDocs

ModuleDocsTest :: [].{}

# W0 tests of slice 322 (docs/slices/322-example-and-module-docs.md, rules M1 to M5): the key `module_docs` of `package.toml`, a URL template of the docs page of a module.
# M1 to M5 are proposals of the slice file. The derived link from the GitHub `homepage` (Q-322-1) is not tested.
# Red now: `ModuleDocs.check` and `ModuleDocs.link` are `crash "todo"`.

cli = "https://roc-lang.github.io/basic-cli/{version}/{module}/"

squealbee = "https://karakatiza666.github.io/roc-reify-squealbee/squealbee/{module}/"

# M1 to M3: a valid template is kept as it is. `{version}` is optional.
expect ModuleDocs.check(cli) == Ok(cli)
expect ModuleDocs.check(squealbee) == Ok(squealbee)
expect ModuleDocs.check("https://a.org/{module}.html?v={version}") == Ok("https://a.org/{module}.html?v={version}")

# M2: `{module}` exactly one time, `{version}` at most one time, no other brace.
expect ModuleDocs.check("https://a.org/docs/") == Err(None)
expect ModuleDocs.check("https://a.org/{module}/{module}/") == Err(None)
expect ModuleDocs.check("https://a.org/{version}/{version}/{module}/") == Err(None)
expect ModuleDocs.check("https://a.org/{name}/{module}/") == Err(None)
expect ModuleDocs.check("https://a.org/{module}/}") == Err(None)
expect ModuleDocs.check("https://a.org/{module/") == Err(None)

# M1: `https://` in lower case, and a host of at least 1 byte (as `docs`, Design Q728 (5)).
expect ModuleDocs.check("http://a.org/{module}/") == Err(None)
expect ModuleDocs.check("HTTPS://a.org/{module}/") == Err(None)
expect ModuleDocs.check("javascript:alert(1)//{module}") == Err(None)
expect ModuleDocs.check("https:///{module}/") == Err(None)

# M3: the host is fixed: a `/` after the host comes before the first placeholder.
expect ModuleDocs.check("https://{module}.github.io/x/") == Err(None)
expect ModuleDocs.check("https://a.org{module}/") == Err(None)
expect ModuleDocs.check("https://a.org?{module}") == Err(None)
expect ModuleDocs.check("https://a.{version}.org/{module}/") == Err(None)

# M1: no space, no control character, at most 500 bytes.
expect ModuleDocs.check("https://a.org/x y/{module}/") == Err(None)
expect ModuleDocs.check("https://a.org/x\ty/{module}/") == Err(None)
expect ModuleDocs.check("https://a.org/{module}/\n") == Err(None)
expect ModuleDocs.check("https://a.org/{module}/\u(007F)") == Err(None)
expect {
	# 22 bytes of frame: `https://a.org/` (14) and `{module}` (8).
	at = |n| "https://a.org/${Str.repeat("p", n)}{module}"
	ModuleDocs.check(at(478)) == Ok(at(478)) and ModuleDocs.check(at(479)) == Err(None)
}

# M4: the link: the placeholders replaced. The basic-cli layout (checked 2026-12-21: /0.29.0/Random/ answers 200).
expect ModuleDocs.link(cli, { version: "0.29.0", name: "Random" }) == Ok("https://roc-lang.github.io/basic-cli/0.29.0/Random/")
expect ModuleDocs.link(squealbee, { version: "0.4.0", name: "Ast" }) == Ok("https://karakatiza666.github.io/roc-reify-squealbee/squealbee/Ast/")
expect ModuleDocs.link("https://a.org/{module}.html?v={version}", { version: "1.0.0", name: "Json" }) == Ok("https://a.org/Json.html?v=1.0.0")

# M5: a module name has only `A-Z a-z 0-9 _ .`, a version only `0-9 A-Z a-z . + -`. Else no link (no escape is needed, and no path can go up).
expect ModuleDocs.link(cli, { version: "1.0.0-rc.1+b2", name: "Sql.Ast_2" }) == Ok("https://roc-lang.github.io/basic-cli/1.0.0-rc.1+b2/Sql.Ast_2/")
expect ModuleDocs.link(cli, { version: "0.29.0", name: "../x" }) == Err(None)
expect ModuleDocs.link(cli, { version: "0.29.0", name: "A B" }) == Err(None)
expect ModuleDocs.link(cli, { version: "0.29.0", name: "" }) == Err(None)
expect ModuleDocs.link(cli, { version: "1.0/../x", name: "Random" }) == Err(None)
expect ModuleDocs.link(cli, { version: "", name: "Random" }) == Err(None)
# M5: the version does not matter when the template has no `{version}`.
expect ModuleDocs.link(squealbee, { version: "", name: "Ast" }) == Ok("https://karakatiza666.github.io/roc-reify-squealbee/squealbee/Ast/")

# M4: a template that `check` refuses gives no link.
expect ModuleDocs.link("http://a.org/{module}/", { version: "1.0.0", name: "Json" }) == Err(None)
