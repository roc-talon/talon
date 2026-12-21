# Slice 325: the README of each package on the website, loaded from GitHub

Status: design, version 2 (2026-12-21), after the user answers (Design Q731). Waits for the human review of this version. No code and no tests yet. Not deployed.

User decisions (Design Q731, 2026-12-21):

| # | Decision |
| --- | --- |
| 1 | The site loads the raw Markdown from GitHub (not the HTML of GitHub) and renders it itself, into a typed tree of Boink elements with no HTML string |
| 2 | The parser: the Markdown parser of Boink's plugin becomes a separate package (`boink-markdown`) that the Boink build plugin and the Talon site both use. It gets plain text in its tree and GFM bare-URL links. Until a Boink release has the package, the site uses a copy in `site/vendor/`. roc-parser is not used |
| 3 | Images from other hosts are shown: the CSP allows `img-src https:` |
| 4 | Accepted: the README of the tag of the shown version (404: stub with a GitHub link); a package with a file prefix shows the root README with the line "From the README of the repository o/r"; a cut at 48 KiB with "continues on GitHub"; headings one level down with `readme-` ids; raw HTML allow-list `br`, `img`, `a`, `strong`, `b`, `em`, `i`, `code`, `h1` to `h6`, other tags dropped and their text kept; nested lists to 3 levels; no heading "Overview"; the description shows on the page only when there is no README; tags go to the facts column; the tab is "README"; cache 24 h, timeout 5 s, a failure is not kept |
| 5 | Changed from version 1: "Modules" and "Dependencies" stay in the main column |
| 6 | Earlier (2026-12-21): forget the key `example` of `package.toml` (section 9) |

Sources: Design Q721, Q728, Q730, Q731; Registry 7.4; slices 320, 322, 323; `site/README.md`; Boink 0.0.6 (`Karakatiza666/roc-boink` at commit 54258d4c4bb46cb84e673e314603b4fef7a07f50). The plan for roc-boink: `research/slice-325/boink-markdown-package.md`.

## 1. Scope

| In scope | Out of scope |
| --- | --- |
| The vendored package `site/vendor/boink-markdown/`: 6 files of Boink 0.0.6 copied unchanged, and the Talon files `main.roc`, `Md.roc`, `Tree.roc`, `Autolink.roc` (the API of the future package) | A change in roc-boink (only a proposal: `research/slice-325/boink-markdown-package.md`) |
| The site Worker gets `README.md` at the tag of the shown version from `raw.githubusercontent.com`, and keeps the result in the Cache API | A change in the registry Worker, D1 or the cron |
| `site/Readme.roc` (pure): the package tree to the flat tree of the page, the URL rules, the HTML allow-list, the budget | Code highlighting |
| The page: README in the main column in place of "Overview"; Modules and Dependencies stay in the main column; tags in the facts column | The README of older versions; a README in a subfolder |
| CSP `img-src 'self' https:` | Icons (R-MD6) |
| The removal of `example` (slice 322) and of `readme`/`examples` from the catalogue | A deploy |

## 2. Facts

| # | Fact | Evidence |
| --- | --- | --- |
| F1 | 53 repositories in the registry; all have `README.md` at the root | `research/slice-325/survey.out` |
| F2 | Size: median 4.5 KB, p90 15.8 KB, max 74.5 KB | same |
| F3 | Raw HTML in 9 of 53: `br` 7 files, `img` 6, `a` 3, `table` 3, `p` 2, `strong` 2, `div` 1, `em` 1, `h1` 1; `align=` in 4; `<details>` in 0 | same |
| F4 | Images: 67 relative, 8 on other hosts (`img.shields.io`, `www.bestpractices.dev`, `api.scorecard.dev`). 290 relative links; 34 files have a relative URL | same |
| F5 | 23 files have a pipe table, 21 have a bare URL, 0 task lists, 0 strikethrough | same |
| F6 | Boink 0.0.6 has no raw HTML hole (`{@html}` "not in version 1"; XS1 (c) makes `innerHTML` an attribute) | Boink `docs/TEMPLATES_DESIGN.md` 190, `CHANGELOG.md` 493 |
| F7 | A Boink template cannot recurse: a component cannot use itself; a snippet cannot render itself | `TEMPLATES_DESIGN.md` 476, 499 |
| F8 | A plain view can be built at run time (`Html.computed`, `Html.el`), but `{@render Mod.view at p}` stands only at the root of an app template, not in a component (`Package.boink` is one) | `packages/html/Html.roc` 471, `TEMPLATES_DESIGN.md` 173 |
| F9 | The Boink 0.0.6 parser files (`Block`, `Inline`, `Entity`, `Tag`, `Hole`, `Out`), copied unchanged, build with the site compiler with 0 warnings and parse the 6 largest READMEs at run time in under 10 ms (native) | `research/slice-325/proto-boink-md/main.roc`, `probe.out` |
| F10 | The parser has CommonMark 0.31.2 (650 of 652 examples) and pipe tables, but no GFM extended autolinks (F5: 21 READMEs need them) and gives offsets, not text | `research/slice-325/boink-markdown-package.md` section 1 |
| F11 | The site Worker has no GitHub token; `global_fetch_strictly_public` is on | `site/wrangler.toml` |
| F12 | The page data goes into the flags element and into `/api/packages/...`. `Shell.limit` (64 KiB) is not called by `server.roc` | `site/server.roc`, `site/Shell.roc` |
| F13 | `Registry.compat!` is the pattern: request time, Cache API, an error is never a failed page | `site/Registry.roc` 328 |
| F14 | Tailwind 4.3.5, no plugins (no `prose`); classes are found in `../*.boink` and `../routes/**/*.boink` | `site/package.json`, `site/styles/site.css` |
| F15 | The registry knows the file prefix of a package, not its folder | `Karakatiza666/roc-reify-squealbee` release 0.0.6 |
| F16 | `raw.githubusercontent.com` is not the REST API (no 60 per hour limit); `cache-control: max-age=300` | `curl -I` |

## 3. Data flow

```
 GET /packages/o/r[/p]  or  GET /api/packages/o/r[/p]
            |
 server.roc pkg!  -- catalogue (KV), shown version (S-84), its tag (asset URL)
            |
 Registry.readme!(site, p)                                    (S-92)
   |  Cache API hit ------------------------------------------+
   |  miss: GET <README_BASE>/<o>/<r>/<tag>/README.md          |
   |        timeout 5 s, body <= 512 KiB                       |
   |                  |                                        |
   |   Readme.outcome(status, body)                 (S-93)     |
   |                  |                                        |
   |   md.Md.parse(text, opts)   site/vendor/boink-markdown    |
   |   (recursive tree, plain text, GFM tables + autolinks)    |
   |                  |                                        |
   |   Readme.of_doc(blocks, ctx)  (S-94 .. S-100)  pure       |
   |   flat fixed-depth Api.Readme, URLs rewritten,            |
   |   HTML allow-list, 48 KiB budget                          |
   |                  |                                        |
   |   Cache API put (Shown, Absent: 24 h; Failed: no)         |
   +------------------+----------------------------------------+
                      |
 Make.pkg(..., readme) -> Api.Pkg.readme
                      |
 server render + flags JSON  /  /api JSON (client navigation)
                      |
 Readme*.boink components: nested {#each} / {#match}, Tailwind classes
                      |
 browser: images from any https host (CSP img-src 'self' https:)
```

Only the Worker imports `md`. The client gets the flat tree as data and never parses Markdown.

## 4. Rules (site, proposals)

| Id | Rule |
| --- | --- |
| S-91 | The catalogue keeps no README and no examples: `Catalog.Meta` loses `readme` and `examples` (S-14 and S-61 change). An old catalogue text with these members is read; the members are ignored. `Make.light` does not touch them any more |
| S-92 | `Registry.readme!(site, p)`: the source is `<README_BASE>/<owner>/<repo>/<tag>/README.md`; `README_BASE` is a var, default `https://raw.githubusercontent.com`. `tag` is the tag of the shown version (S-84), from its asset URL. One GET, timeout 5 s, no token, the site `user-agent`. Cache API key `<site>/_readme/<owner>/<repo>/<tag>/<Readme.rules_version>`. `Shown`, `Absent` and `TooBig` are kept 24 h; `Failed` is not kept. An error never fails the page |
| S-93 | `Readme.outcome(status, body)`: 200 with at most 512 KiB gives the parse; more gives `TooBig`; 404 gives `Absent`; any other status, no answer, a timeout or a body that is not UTF-8 gives `Failed` |
| S-94 | `Readme.of_doc(blocks, ctx)` with `ctx = { owner, repo, tag, prefixed }` takes the blocks of `Md.parse(text, { tables: Bool.True, autolinks: Bool.True, ids: Bool.True, max_depth: 8 })` and gives `Api.Readme` (4.1). A `Soft` is a space |
| S-95 | Links (`Readme.link(ctx, dest)`): `https:`, `http:` and `mailto:` stay (scheme compared with no ASCII case). `#frag` becomes `#readme-<frag>`. A relative path (no scheme, not `//`) becomes `https://github.com/<owner>/<repo>/blob/<tag>/<path>`; `./` and `..` are resolved from the repository root and never go above it; the query and the fragment stay. Any other form (`javascript:`, `data:`, `vbscript:`, `//host`, a control character or a space, more than 2,000 bytes): no link, the text stays |
| S-96 | Images (`Readme.image(ctx, src, alt)`): a relative path becomes `https://raw.githubusercontent.com/<owner>/<repo>/<tag>/<path>` (path rules of S-95). `https://github.com/<o>/<r>/raw/<ref>/<path>` and `.../blob/<ref>/<path>?raw=true` become the raw form. Any other `https:` URL stays and loads (Q731 (3)). `http:` and every other form: the alt text as text, with a link when S-95 accepts the URL. An image in a link keeps the link |
| S-97 | Headings: Markdown level 1 is `h2`, 2 is `h3`, 3 is `h4`, 4 is `h5`, 5 and 6 are `h6`. `id` is `readme-` + the `id` of the package (GitHub slug, `-1`, `-2` for repeats). An empty id gives no `id` attribute |
| S-98 | Raw HTML, never copied as HTML (`Readme.html_inline`, `Readme.html_block`). Inline: `<br>` is a line break; `<img>` with `src`, `alt`, `width`, `height` (1 to 4 digits) is an image (S-96); the pairs `<a href>` `</a>`, `<strong>`/`<b>`, `<em>`/`<i>`, `<code>` set the style of the text up to the closing tag or the end of the paragraph (S-95 for `href`); every other tag is dropped and the text around it stays. An HTML block: the same scan over its text; `<h1>` to `<h6>` give a heading (S-97); the rest gives one paragraph of its text and images; the content of `<script>`, `<style>`, `<iframe>`, `<template>`, `<textarea>` and comments `<!-- -->` is dropped. Attribute values are read with HTML quote rules and character references; every other attribute (`on*`, `style`, `class`, `align`) is dropped |
| S-99 | Shape and budget: lists nest at most 3 levels (a deeper list joins the level-3 list, in order). A quote inside a quote joins the outer quote. A heading inside a list or a quote becomes a paragraph in bold. A table keeps at most 100 rows and 12 columns. The blocks stay whole until their text (code included) passes 48 KiB; then the tree stops and `cut` is true |
| S-100 | Code blocks: `<pre><code>` with the text as it is, no highlighting, the first word of `info` as a small label, the CopyButton when JS runs (as the header line) |
| S-101 | Layout (main column, in this order): "In the app header" (Q-325-11), then the README block (`id="readme"`, no title), then "Modules", then "Dependencies" with "Used by". `Shown`: the blocks; `prefixed` adds above them "From the README of the repository <o>/<r>"; `cut` adds below "The README continues on GitHub" (link `https://github.com/<o>/<r>/blob/<tag>/README.md`). `Absent`, `TooBig`, `Failed`: the description (when there is one), then the stub with the link to the README on GitHub (`Failed`: "The README could not be loaded"). The tabs: "README", "Modules" (when there are modules), "Dependencies", "Versions". The facts column gets "Tags" (the links of today) after "Repository". The stub "No examples yet" goes |
| S-102 | `Shell.csp`: `img-src 'self' https:`. Nothing else in the CSP changes. README links get `rel="nofollow ugc noopener"`; README images get `loading="lazy"` and `referrerpolicy="no-referrer"` |
| S-103 | README text and URLs reach the page only through template holes (escaped by `Html.render` and the runtime). No README value is put in a raw place (`style`, `on*`, `srcdoc`, a `<script>` or `<style>` body) |
| S-104 | The vendored package (6.2): the 6 Boink files are byte-for-byte the files of the tag in `SOURCE.md`. The site imports only the module `Md` of it (`import md.Md`), never `Block`, `Inline` or `Out`, so the swap to the released package is one header line |

### 4.1 The flat tree (`Api.Readme`)

Boink templates cannot recurse (F7), so the page tree has a fixed depth. Each level is a type of its own, and a component of its own shows it (components can use other components, F7 forbids only a cycle):

```roc
Readme : [Shown(Doc), Absent, TooBig, Failed]
Doc    : { blocks : List(Block), cut : Bool, prefixed : Bool, source : Str }   # source: the GitHub blob URL of the README
Block  : [Heading({ tag : Str, id : Str, runs : List(Run) }),  # tag "h2" .. "h6"
          Leaf(Leaf), Quote(List(Part1)), List1(List1)]
Leaf   : [Para(List(Run)), Code({ lang : Str, text : Str }), Rule, Table(Table)]
Table  : { aligns : List(Str), head : List(List(Run)), rows : List(List(List(Run))) }   # align "", "left", "center", "right"
List1  : { ordered : Bool, start : U64, items : List(List(Part1)) }
Part1  : [Leaf(Leaf), Sub(List2)]
List2  : { ordered : Bool, start : U64, items : List(List(Part2)) }
Part2  : [Leaf(Leaf), Sub(List3)]
List3  : { ordered : Bool, start : U64, items : List(List(Leaf)) }
Run    : { text : Str, href : Str, src : Str, width : Str, height : Str, strong : Bool, em : Bool, code : Bool, br : Bool }
```

A run with `src != ""` is an image (`text` is its alt). A run with `href != ""` is in a link. A quote holds leaves and lists (`Part1`). Components: `ReadmeRuns.boink`, `ReadmeLeaf.boink`, `ReadmeList3.boink`, `ReadmeList2.boink`, `ReadmeList1.boink`, `Readme.boink`. Each element has literal Tailwind classes (theme tokens `bg-sheet`, `text-muted`, `link`, `border-rule`), so light and dark mode work as on the rest of the page; no `prose`. Lists are real `<ul>`/`<ol start>`/`<li>`. A tight list item puts the runs of its paragraph in the `<li>` with no `<p>` margin.

### 4.2 Hydration and size

The tree is data in `Api.Pkg`. The server renders it, the flags carry it, and the client renders the same components: the normal Boink path (F6). The text is in the page twice (HTML and flags); S-99 caps it at 48 KiB, so the flags stay under about 70 KB. `Shell.limit` and `check_size`: remove them, or log above 128 KiB and never fail (Q-325-6, accepted as recommended).

## 5. The package API that the site uses

The site uses the API of `research/slice-325/boink-markdown-package.md` section 2.2: `Md.parse : Str, Md.Opts -> List(Md.Block)`, `Md.Block`, `Md.Inline`, `Md.plain`, `Md.slug`. The text rules BM1 to BM7 and the autolink rules AL1 to AL8 are in that file (section 2.3, 2.4). Talon writes `Md.roc`, `Tree.roc` and `Autolink.roc` in the vendored directory to that API, so Boink can take them as they are.

Where the flat tree is made: in the site (`Readme.of_doc`, S-94 to S-99), not in the package. The package stays general (a recursive tree); the fixed depth is a need of Boink 0.0.6 templates (F7, F8), and the URL rules are Talon policy.

## 6. The vendored copy

### 6.1 Place and files

`site/vendor/boink-markdown/`:

| File | Source | Edited by Talon |
| --- | --- | --- |
| `Block.roc`, `Inline.roc`, `Entity.roc`, `Tag.roc`, `Hole.roc`, `Out.roc` | Boink tag `0.0.6`, `plugins/markdown/`, unchanged | Never (S-104). A new copy only by the script |
| `LICENSE` | Boink `LICENSE` (UPL-1.0) | Never |
| `SOURCE.md` | Written by the script: repository, tag, commit, sha256 of each copied file, the WHATWG CC BY 4.0 notice of `Entity.roc` | Never by hand |
| `main.roc` | Talon: `package [Md] {}` (the other modules are internal) | Yes |
| `Md.roc`, `Tree.roc`, `Autolink.roc` | Talon, to the API of the package plan (section 5); UPL-1.0 like Talon and Boink | Yes |
| `tests/` | Talon: `TreeTest.roc`, `AutolinkTest.roc`, `MdTest.roc` (section 8) | Yes (test agent) |

Note: `Out.roc` is the Boink writer; only its type `Piece` is used (it is copied so that `Inline.roc` stays unchanged). `Hole.roc` is not called (holes off).

### 6.2 The script

`research/slice-325/vendor-boink-markdown.sh <out dir> [tag]` (the code slice moves it to `scripts/vendor-boink-markdown.sh`). It reads the files at the commit of the tag with `gh api` (public reads), copies them, and writes `SOURCE.md`. `CHECK=1` compares the copied files with the tag and exits 1 on a difference; `npm run check` runs it when `gh` is present (else it compares the sha256 in `SOURCE.md` with the files, with no network). Tried on 2026-12-21 into `.tmp/s325/vendor/boink-markdown`: copy and `CHECK=1` pass; commit 54258d4c4bb46cb84e673e314603b4fef7a07f50.

### 6.3 Licence

Boink and Talon are both UPL-1.0. `LICENSE` of Boink is kept beside the copied files. `SOURCE.md` has the WHATWG notice (CC BY 4.0) for the table in `Entity.roc`. `site/README.md` gets one line: "`vendor/boink-markdown`: the Markdown parser of Boink (UPL-1.0), see its `SOURCE.md`". Talon rule R-GP (generic packages only by release URL) does not cover this package; Q731 (2) allows the path entry until the release.

### 6.4 The swap to the released package

1. Boink releases `roc-boink-markdown-<hash>.tar.zst` (checklist: package plan section 5).
2. In `site/server.roc` and `site/tests/unit/w0.roc`, the header line `md: "vendor/boink-markdown/main.roc"` becomes the release URL.
3. Delete `site/vendor/boink-markdown/` (the Talon tests of `Tree` and `Autolink` move to Boink, or stay as site tests of `Md` through the alias).
4. `npm run check` and the e2e tests pass with no other change (S-104).

## 7. Who fetches

| Who | For | Against |
| --- | --- | --- |
| Site Worker at request time, Cache API (chosen) | Simple; same as `compat!` (F13); fresh per tag; no token (F16); a GitHub fault gives a stub | First view of a tag in a data centre waits for one GET (at most 5 s) |
| Site cron into KV | No GitHub call at request time | Subrequest budget, a KV key per tag, late for new releases |
| Registry | App token | The registry is an index (G6) and stores facts per release; a large text in D1; no token is needed |

## 8. Test plan (the test agent writes red tests from it)

### 8.1 Pure functions

| Function (module) | Rules | Cases |
| --- | --- | --- |
| `Md.parse` (vendor `Md.roc`, `Tree.roc`) | BM1 to BM7 | joined text over a `_` delimiter that is not emphasis; entities; a reference link with the definition removed; a tight and a loose list; code info and text; table with a short and a long row; `\|` in a cell; heading ids with a repeat; `max_depth` 2 with a quote of depth 4 (blocks lifted, order kept); emphasis nested deeper than `max_depth` |
| `Autolink` through `Md.parse` (vendor `Autolink.roc`) | AL1 to AL7 | `www.commonmark.org`, `https://x.y/a?b.` (dot cut), `(https://x.y/a)` (paren cut), `https://x.y/a_(b)` (kept), `https://x.y/&amp;` style `&hl;` cut, `www.a_b.c_d` (no link), `a.b-c_d@a.b` and a trailing `-` (no link), a URL in a code span and in a link label (no link), a URL after `*` (link) and after a letter (no link), `HTTPS://X.Y` |
| `Md.plain`, `Md.slug` | BM5 | slug: case, `-` and `_` kept, punctuation dropped, non-ASCII kept, spaces |
| `Readme.source_url(base, owner, repo, tag)` | S-92 | a tag with `+`, `/`, a space, `%`; base with and without a final `/` |
| `Readme.cache_key`, `Readme.keep_for(outcome)` | S-92 | 24 h for `Shown`, `Absent`, `TooBig`; none for `Failed`; the rules version in the key |
| `Readme.outcome(status, body)` | S-93 | 200; 404; 500; 403; 512 KiB and 512 KiB + 1; bytes that are not UTF-8 |
| `Readme.link(ctx, dest)` | S-95 | `JavaScript:alert(1)`; a leading space or tab before `javascript:`; `java\tscript:`; `data:`; `vbscript:`; `//evil.example`; `../../x` (clamped); `./docs/a.md#b`; `docs/a b.md`; `#Install` to `#readme-Install`; `mailto:`; `HTTP://`; 2,001 bytes |
| `Readme.image(ctx, src, alt)` | S-96 | relative; `raw.githubusercontent.com`; `github.com/.../raw/...`; `.../blob/...?raw=true`; `https://img.shields.io/...` (loads); `http://` (alt text with a link); `data:image/png` (text); an image inside a link |
| `Readme.html_inline`, `Readme.html_block` | S-98 | `<img src=x onerror=alert(1)>` gives an image with no handler; `<a href="javascript:x">t</a>` gives text; `<a href='docs/a.md'>t</a>`; `<b>t</b>`; an `<em>` with no closing tag; `<script>x</script>` (dropped with its text); `<p align="center"><img src="logo.png" width="200"></p>`; `<!-- c -->`; `<h1>T</h1>`; `<table><tr><td><img ...></td></tr></table>` (images kept, in order); an attribute with `&quot;`; `width="99999"` (dropped) |
| `Readme.of_doc(blocks, ctx)` | S-94, S-97, S-99, S-100, S-101 (`prefixed`, `source`) | each block kind; heading levels 1 to 6 to `h2` to `h6`; a heading in a list (bold paragraph); list depth 4 joins level 3; quote in quote; a list in a quote; 101 rows and 13 columns; budget: cut at a whole block, `cut` true, the 48 KiB edge (exactly 48 KiB is kept); `Soft` as a space |
| `Shell.csp` | S-102 | contains `img-src 'self' https:`; still no `unsafe-inline` |
| Catalogue JSON | S-91 | an old text with `readme` and `examples` is read; the new text has neither |
| Template safety | S-103 | `Html.render` of `Readme.boink` with hostile runs (`<script>`, `" onmouseover=`, `javascript:` that S-95 refused) contains no `<script`, no `on...=` attribute and no `javascript:` |
| Vendor check | S-104 | the sha256 of each copied file equals `SOURCE.md` (no network) |

Files (proposal): `site/vendor/boink-markdown/tests/MdTest.roc`, `TreeTest.roc`, `AutolinkTest.roc`; `site/tests/unit/ReadmeTest.roc`, `ReadmeLinkTest.roc`, `ReadmeHtmlTest.roc`; `site/ReadmeChecks.roc` (template render checks, as `FileChecks.roc`). The test cases are written by the test agent; no third-party README text is copied into the repository.

### 8.2 E2E (code agent), with a fake raw host

`site/tests/e2e/fake-readme.mjs <port>` serves `/<owner>/<repo>/<tag>/README.md` from fixtures written for the test, and a status or a delay per path. Run: `wrangler dev` with `--var README_BASE:http://localhost:<port>` (as `fake-stable.mjs`).

| # | Check |
| --- | --- |
| E1 | A package page shows the README in the main column: headings with `readme-` ids, a table, a list of 3 levels as `<ul>`/`<ol>`/`<li>`, a code block with its Copy button, a relative image whose `src` is `https://raw.githubusercontent.com/<o>/<r>/<tag>/<path>` (the check reads the attribute; it does not load the image, so the test needs no network), a relative link to `github.com/.../blob/<tag>/...` |
| E2 | No heading "Overview". The tabs: README, Modules, Dependencies, Versions. Modules and Dependencies are in the main column after the README. Tags are in the facts column |
| E3 | A hostile README (`<script>`, `<img onerror>`, `javascript:` links, `<iframe>`, `<style>`) runs nothing: no dialog, no `javascript:` `href` in the DOM, no element `script`/`iframe`/`style` from the README |
| E4 | Hydration: no repair line in the check build; the README part of the DOM after hydration equals the server HTML |
| E5 | Client navigation from a search result to the package page shows the README (`/api` path) |
| E6 | Fake 404: the description and the stub with the GitHub link. Fake 500 and a 6 s delay: "The README could not be loaded", status 200, the rest of the page is there |
| E7 | A README over the budget: "The README continues on GitHub" |
| E8 | A prefixed package: the line "From the README of the repository o/r" |
| E9 | The page CSP has `img-src 'self' https:`; an image with an `https:` URL of another host is an `<img>` with that `src` and `referrerpolicy="no-referrer"`; an `http:` image is a link. No load of a real outside host in the test |
| E10 | A second view of the same page sends no request to the fake host (Cache API); after a fake 500, the next view sends a request again (not kept) |
| E11 | axe: no new violation, light and dark. Screenshots for the review (`npm run shots`) |

Mutants (5 to 10, filtered run): the `javascript:` check; the `..` clamp; the budget compare; the `#` rewrite; the AL5 trailing-punctuation loop; the `Failed` cache rule; the S-98 attribute drop.

## 9. Removal of the key `example` (slice 322, branch `slice-322`, not deployed)

`module_docs`, `docs`, the GitHub `homepage` (H1 to H3) and the website join (S-82 to S-84, S-87 to S-89, S-64) stay.

| Part | What goes | What stays |
| --- | --- | --- |
| Spec `docs/slices/322-example-and-module-docs.md` | Section 2 (X1 to X10); K1; K3 and K5 for `example`; P1 "(the example alone is enough)" (P1 counts 5 keys); F1 member order without `example` (description, docs, license, module_docs, tags); F2 for `example`; S-85 `example`; S-86 the section "Example" and its tab; S-89 "A text-only example is shown"; Q-322-3; the `ExampleTest.roc` row of section 9; the X8 notes of the ingest rows | M1 to M5, K2, K4, the other K/F/P rules, H1 to H3, S-82 to S-84, S-87, S-88, S-89 (module links; no Docs from the homepage), Q-322-1, Q-322-2, Q-322-4 |
| Design Q730 | (3) and (5), and "X1 to X10" in (3) | (1), (2), (4), (6) |
| `packages/records/Example.roc`; its line in `packages/records/main.roc` | All | — |
| `packages/records/tests/ExampleTest.roc`; its import in `packages/records/tests/w0.roc` | All | — |
| `packages/records/About.roc` | `example` in `File`, `FileWire`, `encode_file`, `decode_file` | `module_docs`, `docs`, `homepage` |
| `packages/records/tests/AboutFileTest.roc` | The `example` cases | The rest, with the new member order |
| `worker/lib/PackageMeta.roc` | `example` in `File`, `read`, `file_has_any`; the `Example` import | `module_docs`, `root_of` |
| `worker/lib/Reads.roc`, `ArchiveRead.roc`, `IngestRoutes.roc`, `ReadRoutes.roc` | The `example` column in `AboutRow` (6 fields to 5) and the insert (7 parameters to 6), and in the body | `module_docs` |
| `sql/0011_artifact_about_example.sql` | `ALTER TABLE artifact_about ADD COLUMN example TEXT;` and its comment | `module_docs`, `repo_about.homepage`, the `repo_etag` reset; the file name |
| `sql/tests/cases/schema/s14-artifact-about-example/`, `s1-tables/expect.tsv` | The `example` column | The rest |
| `worker/tests/unit/PackageMetaExampleTest.roc` | The `example` cases (K1, X8 limits); the file can become `PackageMetaModuleDocsTest.roc` | `module_docs`, P1, F1, F2 |
| `worker/tests/cases/ingest/a322-ingest-example`, `a322-ingest-example-limits` | Both cases; a `module_docs`-only ingest case if no other case covers K2 | — |
| `worker/tests/tools/mk-example.mjs` | The example cases | The homepage cases (`a322-homepage-write`, `about/a322-homepage`) |
| `site/Api.roc` | `example : List(Example.Part)` in `Pkg`; the `Example` import | `docs`, `modules : List(Api.Module)` |
| `site/Make.roc`, `site/Head.roc` | `example: []` | — |
| `site/FileChecks.roc`, `site/tests/unit/FileTest.roc`, `CatalogTest.roc`, `DocsTest.roc`, `DocsCatalogTest.roc` | `example` in the `About.File` literals and the example checks of S-85 and S-89 | The rest |
| On master | `Catalog.Meta.examples`, `Api.Pkg.examples`, the stub "No examples yet" (S-91, S-101) | — |

Order: slice 322 makes these changes before its green step, so that migration 0011 never adds `example` in production. Test changes are test-agent work (TW18), with a human review.

## 10. Questions left

| Id | Question | Recommendation |
| --- | --- | --- |
| Q-325-11 | "In the app header" (the header line with Copy) was inside "Overview". Where does it go now? | At the top of the main column, above the README, as today (title "In the app header", one line of help, the line with Copy). Other choice: the hero, under the install command |
| Q-325-12 | Who writes `Md.roc`, `Tree.roc`, `Autolink.roc`: the Talon code agent in `site/vendor/boink-markdown/` now (then offered to Boink), or the Boink owner in roc-boink first (Talon waits for the release)? Q731 (2) says "until a Boink release has the package, the site uses a copy", which reads as the first | Talon writes them now in the vendored directory, to the API of the package plan, and offers them to Boink. The site does not wait for a Boink release |
| Q-325-13 | `max_depth` for the site parse | 8 (the page shows 3 list levels and 1 quote level; 8 leaves room and caps recursion) |

## 11. Risks

| Risk | Answer |
| --- | --- |
| `raw.githubusercontent.com` gives 429 to Cloudflare egress IPs | 24 h cache per tag; `Failed` shows the stub; a log line. If frequent: a registry proxy with the app token (a later slice) |
| The vendored parser and the Boink release drift | S-104 and `CHECK=1`; the swap is one header line |
| Pathological Markdown (deep brackets, many `*`) | 512 KiB input cap; `max_depth`; the package plan adds bounded pathological tests (no stress sizes) |
| Images from any https host: the visitor's IP goes to that host | Accepted by the user (Q731 (3)); `referrerpolicy="no-referrer"` (S-102) |
| A Markdown edge case gives a bad tree | The tree is typed and escaped: wrong layout at worst, never script |

## 12. Research files

| File | What |
| --- | --- |
| `research/slice-325/boink-markdown-package.md` | The plan for roc-boink: split, API, text and autolink rules, tests, steps, release checklist |
| `research/slice-325/vendor-boink-markdown.sh` | Copies the 6 parser files and `LICENSE` at a tag, writes `SOURCE.md`; `CHECK=1` compares |
| `research/slice-325/proto-boink-md/main.roc`, `probe.out` | Probe: the copied Boink 0.0.6 parser at run time with the site compiler, and a small text layer |
| `research/slice-325/fetch-readmes.sh`, `survey.py`, `survey.out` | The survey of the 53 READMEs |
| `research/slice-325/proto-roc-parser/main.roc`, `probe.out` | Probe of roc-parser 8.0.0 (version 1 of this design; not used, Q731 (2)) |
