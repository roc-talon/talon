import lib.Catalog
import lib.Paths
import Api
import Make

## The head of each page, robots.txt and sitemap.xml. Pure. All request and registry texts are escaped here.
Head :: [].{

	Info : { title : Str, description : Str, path : Str, index : Bool }

	## Text for an attribute value in double quotes, and for XML.
	escape : Str -> Str
	escape = |s| s.replace_each("&", "&amp;").replace_each("<", "&lt;").replace_each(">", "&gt;").replace_each("\"", "&quot;")

	tags : Str, Head.Info -> Str
	tags = |site, i| {
		url = Head.escape("${site}${i.path}")
		title = Head.escape(i.title)
		text = Head.escape(i.description)
		canonical = if (i.index) "<link rel=\"canonical\" href=\"${url}\">\n" else "<meta name=\"robots\" content=\"noindex\">\n"
		"<meta name=\"description\" content=\"${text}\">\n${canonical}<meta property=\"og:type\" content=\"website\">\n<meta property=\"og:site_name\" content=\"Talon\">\n<meta property=\"og:title\" content=\"${title}\">\n<meta property=\"og:description\" content=\"${text}\">\n<meta property=\"og:url\" content=\"${url}\">\n<meta property=\"og:image\" content=\"${Head.escape(site)}/social-preview.png\">\n<meta name=\"twitter:card\" content=\"summary_large_image\">"
	}

	site_text : Str
	site_text = "Find packages, platforms and tools for the Roc language, and install them with the package manager Talon."

	about_text : Str
	about_text = "About Talon, the package manager and compiler manager for Roc: what its registry indexes and how to publish your package."

	pkg_text : Api.Pkg -> Str
	pkg_text = |p| {
		c = p.card
		what = match c.description {
			Ok(d) => d
			Err(_) => "${c.fact} for the Roc language."
		}
		"${c.name} ${c.version}. ${what}"
	}

	robots : { site : Str, index : Bool } -> Str
	robots = |o| if (o.index) "User-agent: *\nAllow: /api/readme/\nDisallow: /api/\nSitemap: ${o.site}/sitemap.xml\n" else "User-agent: *\nDisallow: /\n"

	## S-106: the most URLs of one sitemap file (the sitemap protocol allows 50,000 and 50 MB).
	sitemap_max : U64
	sitemap_max = 50000

	## S-106: the sitemap. The home page and /about first, then each listed package in the order of the catalogue, cut at `sitemap_max` URLs in all.
	## `<lastmod>` is the publish date of the shown version. It is left out when the date is not known (0).
	sitemap : Str, Catalog.Data, (U64 -> Str) -> Str
	sitemap = |site, data, date| {
		pages = data.entries.keep_if(Catalog.listed).take_first(Head.sitemap_max - 2).map(
			|p| {
				mod = if (p.published_at == 0) "" else "<lastmod>${date(p.published_at)}</lastmod>"
				"<url><loc>${Head.escape("${site}${Make.path_of(p)}")}</loc>${mod}</url>"
			},
		)
		"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n<url><loc>${Head.escape(site)}/</loc></url>\n<url><loc>${Head.escape(site)}/about</loc></url>\n${Str.join_with(pages, "\n")}\n</urlset>\n"
	}

	## S-107: llms.txt (llmstxt.org): H1, a blockquote, then sections of links. The facts are those of the README and of /about.
	llms : { site : Str, registry : Str } -> Str
	llms = |o| {
		lines = [
			"# Talon",
			"",
			"> Talon is a community package manager and compiler manager for the Roc language. Its command is `tln`. It finds a compiler, a platform and packages that work together, and pins them in the header of your app. This website is the Talon registry: an index of published Roc packages, platforms and tools. The files stay on GitHub.",
			"",
			"## Install",
			"",
			"- [install.sh](${o.site}/install.sh): Linux and macOS. Use it as `curl -fsSL ${o.site}/install.sh | sh`.",
			"- [install.ps1](${o.site}/install.ps1): Windows PowerShell 5.1 or later. Use it as `irm ${o.site}/install.ps1 | iex`.",
			"",
			"## Docs",
			"",
			"- [README](https://github.com/roc-talon/talon#readme): features, commands and install options.",
			"- [package.toml](https://github.com/roc-talon/talon/blob/main/docs/package-metadata.md): the description, tags, licence and docs link of a package.",
			"- [About](${o.site}/about): what the registry indexes and how to publish a package.",
			"",
			"## Registry",
			"",
			"- [Search](${o.site}/search): find packages, platforms and tools.",
			"- [Registry API](${o.registry}/v1/): the HTTP API of the registry that the `tln` command uses.",
			"- [Sitemap](${o.site}/sitemap.xml): every package page.",
			"",
		]
		Str.join_with(lines, "\n")
	}

	## S-108: the https address for a request that came with `http:` to the host of the site, or `Err(Secure)` for any other request (another host, such as localhost, is left alone).
	## The path and the query stay.
	secure : Str, Str -> Try(Str, [Secure])
	secure = |site, url| {
		host = site.drop_prefix("https://")
		base = "http://${host}"
		if site.starts_with("https://") and url.starts_with(base) {
			rest = url.drop_prefix(base)
			if (rest == "" or rest.starts_with("/") or rest.starts_with("?")) Ok("https://${host}${rest}") else Err(Secure)
		} else {
			Err(Secure)
		}
	}

	## Where a request for a page must go first: no trailing `/`, and the letter case of the package name.
	## `Stay` when the address is right.
	redirect : Str, (Str -> Try(Str, [NotFound])) -> [Stay, To(Str)]
	redirect = |path, canonical| {
		cut = Head.trim_end(path)
		target = match Paths.parse(cut) {
			Ok(_) => canonical(cut) ?? cut
			Err(_) => cut
		}
		if (target == path) Stay else To(target)
	}

	## `/a/b//` is `/a/b`. `/` stays. A path that starts with `//` would be another host in a Location header: it stays too.
	trim_end : Str -> Str
	trim_end = |path| {
		var $p = path
		while $p != "/" and $p.ends_with("/") {
			$p = $p.drop_suffix("/")
		}
		if ($p == "" or $p.starts_with("//")) path else $p
	}

	## Does the header If-None-Match have this tag?
	matches : Try(Str, _), Str -> Bool
	matches = |header, tag| match header {
		Ok(h) => h.split_on(",").any(|t| t.trim() == tag)
		Err(_) => Bool.False
	}
}

expect Head.escape("\"><script>") == "&quot;&gt;&lt;script&gt;"
expect Head.sitemap("https://x", Catalog.empty, |_| "").contains("<loc>https://x/about</loc>")
expect Head.sitemap("https://x", Catalog.empty, |_| "").contains("<loc>https://x/</loc>")
expect Head.about_text.count_utf8_bytes() > 50
expect Head.trim_end("/search/") == "/search"
expect Head.trim_end("/") == "/"
expect Head.trim_end("//evil.example/") == "//evil.example/"
expect Head.redirect("/packages/A/b/", |_| Ok("/packages/a/b")) == To("/packages/a/b")
expect Head.redirect("/packages/a/b", |_| Err(NotFound)) == Stay
expect Head.matches(Ok("W/\"a\", W/\"b\""), "W/\"b\"")
expect !Head.matches(Err(NotFound), "x")
expect Head.robots({ site: "https://x", index: Bool.False }).contains("Disallow: /\n")
expect !Head.tags("https://x", { title: "\"><b>", description: "<i>", path: "/?q=\"", index: Bool.True }).contains("<b>")

# S-58: the description of a page has no module text: `<name> <version>. <fact> for the Roc language.` A card with a `module_text` (a search result) does not change it.
expect {
	card : Api.Card
	card = { name: "a/b", owner: "a", repo: "b", shown: "", path: "/packages/a/b", kind: Package, fact: "Package, 2 modules", version: "1.0.0", date: "2026-12-01", age: "today", description: Err(Missing), module_text: Ok("Exposes A and 1 more."), rating: Err(Missing) }
	pkg : Api.Pkg
	pkg = { card, gone: Bool.False, moved: Err(Missing), install: Err(Missing), header_line: Err(Missing), readme: Absent, license: Err(Missing), docs: Err(Missing), tags: [], downloads: Err(Missing), repo_url: "", hash: "", size: "", runs_on: [], modules: [], deps: [], users: [], siblings: [], versions: [], compat: NoAnswer }
	Head.pkg_text(pkg) == "a/b 1.0.0. Package, 2 modules for the Roc language."
}

# S-105, S-125: robots.txt of production allows all, keeps /api/ out but for the README route and names the sitemap. Staging refuses all.
expect Head.robots({ site: "https://x", index: Bool.True }) == "User-agent: *\nAllow: /api/readme/\nDisallow: /api/\nSitemap: https://x/sitemap.xml\n"
expect Head.robots({ site: "https://x", index: Bool.False }) == "User-agent: *\nDisallow: /\n"

# S-106: sitemap XML. Names are escaped, a date of 0 has no lastmod, the list is cut at the limit.
expect Head.escape("a&b<c>\"d") == "a&amp;b&lt;c&gt;&quot;d"
expect Head.escape("plain") == "plain"
expect Head.sitemap("https://x?a=1&b=2", Catalog.empty, |_| "").contains("<loc>https://x?a=1&amp;b=2/about</loc>")
expect Head.sitemap("https://x", Catalog.empty, |_| "").starts_with("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n<url><loc>https://x/</loc></url>")
expect Head.sitemap("https://x", Catalog.empty, |_| "").ends_with("</urlset>\n")
expect Head.sitemap_max == 50000

# S-107: llms.txt has the H1, then the blockquote, then the sections; links use the site address.
expect {
	t = Head.llms({ site: "https://x", registry: "https://r" })
	t.starts_with("# Talon\n\n> Talon is a community package manager and compiler manager for the Roc language. Its command is `tln`.") and t.contains("\n## Install\n") and t.contains("[install.sh](https://x/install.sh)") and t.contains("[install.ps1](https://x/install.ps1)") and t.contains("[About](https://x/about)") and t.contains("(https://r/v1/)") and t.contains("package-metadata.md") and t.ends_with("\n")
}

# S-108: http to the host of the site goes to https; the path and the query stay; other hosts and https are left alone.
expect Head.secure("https://roc-talon.org", "http://roc-talon.org/install.sh") == Ok("https://roc-talon.org/install.sh")
expect Head.secure("https://roc-talon.org", "http://roc-talon.org/search?q=a&page=2") == Ok("https://roc-talon.org/search?q=a&page=2")
expect Head.secure("https://roc-talon.org", "http://roc-talon.org/") == Ok("https://roc-talon.org/")
expect Head.secure("https://roc-talon.org", "http://roc-talon.org?x=1") == Ok("https://roc-talon.org?x=1")
expect Head.secure("https://roc-talon.org", "https://roc-talon.org/x") == Err(Secure)
expect Head.secure("https://roc-talon.org", "http://localhost:8799/x") == Err(Secure)
expect Head.secure("https://roc-talon.org", "http://roc-talon.org.evil.example/x") == Err(Secure)
expect Head.secure("http://localhost:8799", "http://localhost:8799/x") == Err(Secure)
