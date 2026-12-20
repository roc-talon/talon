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
	robots = |o| if (o.index) "User-agent: *\nDisallow: /api/\nSitemap: ${o.site}/sitemap.xml\n" else "User-agent: *\nDisallow: /\n"

	sitemap : Str, Catalog.Data, (U64 -> Str) -> Str
	sitemap = |site, data, date| {
		pages = data.entries.keep_if(Catalog.listed).map(|p| "<url><loc>${Head.escape("${site}${Make.path_of(p)}")}</loc><lastmod>${date(p.published_at)}</lastmod></url>")
		"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n<url><loc>${Head.escape(site)}/</loc></url>\n<url><loc>${Head.escape(site)}/about</loc></url>\n${Str.join_with(pages, "\n")}\n</urlset>\n"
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
	pkg = { card, gone: Bool.False, moved: Err(Missing), install: Err(Missing), header_line: Err(Missing), readme: Err(Missing), example: [], license: Err(Missing), docs: Err(Missing), tags: [], downloads: Err(Missing), repo_url: "", hash: "", size: "", runs_on: [], modules: [], deps: [], users: [], siblings: [], versions: [], compat: NoAnswer }
	Head.pkg_text(pkg) == "a/b 1.0.0. Package, 2 modules for the Roc language."
}
