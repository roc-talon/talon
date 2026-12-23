# Slice 325: the README of each package on the website, loaded from GitHub

Status: design, version 3 (2026-12-22), on Boink 0.0.7. Approved by the user, 2026-12-22 (Design Q731 (8)). Done (code green, 2026-12-22): checks.roc 454, w0.roc 628, e2e 207 + 79 + 12 (marker) + 23 + 14, all mutants caught. Not tested: a put of the marker that fails. Live on roc-talon.org since 2026-12-22. Prototype: `research/slice-325/proto-render-0.0.7/`.

Version 2 had a vendored parser and a flat tree of fixed depth with 6 components. Boink 0.0.7 (tag `0.0.7`, commit d65d5d0d) has the package `roc-boink-markdown` and `{@render e}`, so both go away.

User decisions (Design Q731, 2026-12-21) and their state in version 3:

| # | Decision | Version 3 |
| --- | --- | --- |
| 1 | The site loads the raw Markdown from GitHub and renders it itself, into a typed tree of Boink elements with no HTML string | Stays |
| 2 | The parser is a separate Boink package. Until a release has it: a copy in `site/vendor/`. roc-parser is not used | The release has it. The copy is not needed (Q731 (7) allows this) |
| 3 | Images from other hosts are shown: CSP `img-src https:` | Stays |
| 4 | README of the tag of the shown version; a 404 gives a stub; subfolder line; cut at 48 KiB; headings one level down with `readme-` ids; the HTML allow-list; nested lists to 3 levels; no heading "Overview"; description only when there is no README; tags in the facts column; tab "README"; cache 24 h, timeout 5 s, a failure is not kept | Stays, but for one item: **"nested lists to 3 levels" becomes 8 levels** (Q-325-14) |
| 5 | "Modules" and "Dependencies" stay in the main column | Stays |
| 6 | "In the app header" goes to the hero, under the install command | Stays. Version 2 still had the old place in S-101: corrected |
| 7 | Boink first, then the site code | Done: 0.0.7 is released. `max_depth` 8 stays |

Rules approved with version 2 that change: S-93, S-94, S-98 (details), S-99, S-104. Section 9 lists each change with its reason.

Sources: Design Q721, Q728, Q730, Q731; slices 320, 322, 323; `site/README.md`; Boink 0.0.7 `CHANGELOG.md`, `docs/GUIDE.md`, `docs/TEMPLATES_DESIGN.md` 4.6a, `docs/RECIPES.md` "XSS", and the source in the package.

## 1. Scope

| In scope | Out of scope |
| --- | --- |
| The upgrade of the site header: `md` = `roc-boink-markdown` 0.0.7 by URL, in `server.roc` and the test apps that parse. (The upgrade of `core`, `html` and `pf` to 0.0.7 is separate work, a condition of this slice) | A change in Boink (section 8 has a report for its owner) |
| The Worker gets `README.md` at the tag of the shown version and keeps the result in the Cache API | The registry Worker, D1, the cron |
| `site/Readme.roc`, `site/ReadmeHtml.roc` (pure, Worker only), `site/ReadmeDoc.roc` (the data), `site/ReadmeView.roc` (one recursive view) | Code highlighting |
| The page: README in place of "Overview"; tags to the facts; the header line to the hero | The README of older versions; a README in a subfolder; icons |
| CSP `img-src 'self' https:` | A deploy |
| The removal of `readme` and `examples` from the catalogue (S-91) | |

## 2. Facts

"Run" = shown by the prototype. "Read" = read in the source or the docs at the tag 0.0.7.

| # | Fact | How |
| --- | --- | --- |
| F1 | 53 READMEs in the survey: median 4.5 KB, p90 15.8 KB, max 74.5 KB | Run, `survey.out` |
| F2 | In the 53: lists nest at most 2 levels; a table has at most 60 rows and 9 columns; at most 3,031 nodes; at most 286 block marker lines; at most 542 inline marks in one paragraph and 3,493 in one file | Run, `survey.out`, `density.out` |
| F3 | Raw HTML in 9 of 53 files; 34 files have a relative URL; 8 images are on other hosts | Run (version 2), `research/slice-325/survey.out` |
| F4 | `Md` is the stable module: `Md.parse`, `Md.Block`, `Md.Inline`, `Md.plain`, `Md.slug`. "Not stable" is about the exposed modules `Block`, `Inline`, `Src`, `Slug`, `Pos`, `Hole`, not about the types `Md.Block` and `Md.Inline` | Read, `main.roc`, `Md.roc` |
| F5 | The types are recursive nominal types with `==` and JSON methods. A bullet list has `start` 1. A table row has one cell for each column. `max_depth` limits containers and, separately, emphasis and links; deeper content joins the container at the limit | Read, `Tree.roc` |
| F6 | A recursive nominal type goes through the JSON encode and decode of the flags and is equal after it, on nightly-2026-12-16: 53 of 53 READMEs | Run |
| F7 | `{@render ReadmeView.view(doc)}` works in a `{#match}` case of a component. The server render is adopted with every node kept and no repair line: 53 of 53 READMEs in the check build | Run |
| F8 | A write to another model field does not build the README again (the nodes are the same) | Run |
| F9 | `{@render e}` leaves out handlers and `script` elements | Read. The design uses neither |
| F10 | **The Copy button needs no Boink handler.** `CopyButton.boink` has only `data-copy`; one listener on the document in `site/shell/site.js` does the copy. The same markup in `{@render e}` works | Run |
| F11 | Boink refuses a `javascript:` URL in `href` and `src` in the server render and in the browser, also with a tab or a space in it. It does not refuse `data:`, `vbscript:` or another host | Run (first part), read |
| F12 | A link in a link breaks the hydration (nodes made again, a repair line). A carriage return in a text (from `&#13;`) gives a "broken promise" line in the check build | Run, `raw-nested-link.json` |
| F13 | **`Md.parse` 0.0.7 is not linear.** Time grows with the square of the number of blocks and of the marks in one paragraph: 60 KB of `- a` lines 4.6 s, 30 KB of `[a](b)` 1.7 s (native). The docs say "linear". Repeated equal headings with `ids` on are worse: 30 KB 3.7 s | Run, `growth-md.out` |
| F14 | A native program overflows its stack on one paragraph of 90,000 `[`. The Worker (wasm) did not at 128,000 | Run |
| F15 | A README of normal form costs at most about 35 ms for parse, rules, JSON and render (native, with the process start) | Run, `density.out` |
| F16 | `Cache.put_after!` runs only for the response that `fetch!` gives. A result that is dropped (`_ = ...put_after!`) is never kept: with it, each view asked GitHub again; with `Cache.put!`, one request | Run, and read (`Cache.roc` of roc-cloudflare-workers 0.0.13) |
| F17 | Tailwind finds classes only in `*.boink`, `routes/**`, `lib/Facet.roc` and the shell. The classes of a `.roc` view need their own `@source` | Read, `site/styles/site.css` |
| F18 | `raw.githubusercontent.com` is not the REST API (no 60 per hour limit). The site Worker has no GitHub token | Version 2 |
| F19 | The registry knows the file prefix of a package, not its folder | Version 2 |

Notes of the Boink release session about autolinks, and what they mean here:

| Note | Effect on the page |
| --- | --- |
| `ftp://` is linked | S-95 refuses the scheme: the text stays, no link |
| The trailing `;` follows the entity rule; a domain over 255 bytes is not linked | None |
| `www.` only in lower case | `WWW.` stays text |

## 3. Data flow

```
 GET /packages/o/r[/p]  or  GET /api/packages/o/r[/p]
            |
 server.roc pkg!  -- catalogue (KV), shown version (S-84), its tag (asset URL)
            |
 Registry.readme!(site, p, urls)                              (S-92)
   |  Cache API hit ------------------------------------------+
   |  miss: GET <README_BASE>/<o>/<r>/<tag>/README.md          |
   |        timeout 5 s, body <= 128 KiB                       |
   |                  |                                        |
   |   Readme.outcome(status, body)   size, UTF-8, guard (S-93)|
   |                  |                                        |
   |   md.Md.parse(text, opts)        released package         |
   |                  |  List(Md.Block)                        |
   |   Readme.of_blocks(blocks, ctx)  (S-94 .. S-99)  pure     |
   |     URL rules, HTML allow-list, budget                    |
   |                  |  ReadmeDoc.Doc (recursive)             |
   |   Cache.put! (Shown, Absent, TooBig: 24 h; Failed: no)    |
   +------------------+----------------------------------------+
                      |
 Make.pkg(..., readme) -> Api.Pkg.readme
                      |
 Html.render + flags JSON   /   /api JSON (client navigation)
                      |
 Package.boink: {#match p.readme}{:case Shown(doc)}{@render ReadmeView.view(doc)}
                      |
 browser: the same recursive view, adopts the server nodes
```

Only `server.roc` and its modules import `md`. No module that `app.roc` reaches (`Api`, `ReadmeDoc`, `ReadmeView`, `Package.boink`) may import `Readme` or `md`: the browser never parses Markdown.

## 4. Rules (site)

The ids S-91 to S-104 belong to this slice. S-105 to S-112 are in use on main (slices 326 and 333), and nothing on main uses S-91 to S-104. Version 3 needs no new id.

| Id | Rule |
| --- | --- |
| S-91 | The catalogue keeps no README and no examples: `Catalog.Meta` loses `readme` and `examples` (S-14 and S-61 change). An old catalogue text with these members is read; the members are ignored. `Make.light` does not touch them |
| S-92 | `Registry.readme!(site, p, urls)`: the source is `<README_BASE>/<owner>/<repo>/<tag>/README.md`; `README_BASE` is a var, default `https://raw.githubusercontent.com`. `tag` is the tag of the shown version (S-84), from its asset URL; no URL: `Absent`. One GET, timeout 5 s, no token, the site `user-agent`. Cache API key `<site>/_readme/<owner>/<repo>/<tag>/<Readme.rules_version>`. `Shown`, `Absent` and `TooBig` are kept 24 h with `Cache.put!` (not `put_after!`, F16); `Failed` and `Loading` are not kept. A cached text that does not decode is a miss. An error never fails the page. The marker of a parse that is not complete: 4.6 |
| S-93 | `Readme.outcome(status, body)`: 200 with a body that passes the guard gives the parse; 404 gives `Absent`; any other status, no answer, a timeout or a body that is not UTF-8 gives `Failed`. The guard `Readme.fits(text)`, before the parse (4.3): at most 128 KiB, and of `Readme.measure(text)` a depth of at most 100, at most 100,000 cells and at most 50,000,000 units of work. Else `TooBig`. A body over the limit of the GET is also `TooBig` |
| S-94 | `Readme.of_blocks(blocks, ctx)` with `ctx = { owner, repo, tag }` takes the blocks of `Md.parse(text, { tables: Bool.True, autolinks: Bool.True, ids: Bool.True, max_depth: 8 })` and gives `ReadmeDoc.Doc` (4.1). A `Soft` is a space. Adjacent texts are one `Text`; an empty `Text` is left out. A carriage return in a text is a space (F12). A style inside the same style adds no element, and **a link inside a link gives only its content** (F12), also for HTML pairs and autolinks |
| S-95 | Links (`Readme.link(ctx, dest)`). `https://`, `http://` and `mailto:` stay (the scheme compared with no ASCII case; `https:x` with no `//` is refused). `#frag` becomes `#readme-<frag>`; `#` alone is no link. A relative path (no `:` in its first segment, not `//`) becomes `https://github.com/<owner>/<repo>/blob/<tag>/<path>`; `.` and `..` (also written `%2e`) are resolved from the repository root and never go above it; the query and the fragment stay. No link, the text stays: every other form, an empty value, a space, a control character, a backslash, more than 2,000 bytes |
| S-96 | Images (`Readme.image(ctx, src, alt)`): a relative path becomes `https://raw.githubusercontent.com/<owner>/<repo>/<tag>/<path>` (path rules of S-95). `https://github.com/<o>/<r>/raw/<ref>/<path>` and `.../blob/<ref>/<path>?raw=true` become the raw form. Any other `https://` URL stays and loads (Q731 (3)). `http:` and every other form: the alt text, with a link when S-95 accepts the URL. An image in a link keeps the link |
| S-97 | Headings: Markdown level 1 is `h2`, 2 is `h3`, 3 is `h4`, 4 is `h5`, 5 and 6 are `h6`. `id` is `readme-` + the `id` of the package. An empty id gives no `id` attribute. A heading of raw HTML has no `id` |
| S-98 | Raw HTML, never copied as HTML (`ReadmeHtml.tokens`). Inline: `<br>` is a line break; `<img>` with `src`, `alt`, `width`, `height` (1 to 4 digits) is an image (S-96); the pairs `<a href>`, `<strong>`/`<b>`, `<em>`/`<i>`, `<code>` set the style up to the closing tag or the end of the paragraph (S-95 for `href`); every other tag is dropped and the text around it stays. An HTML block: the same scan over its text; `<h1>` to `<h6>` give a heading (S-97); the rest gives one paragraph for each part between headings; the content of `script`, `style`, `iframe`, `template`, `textarea`, `title`, `noscript`, `svg`, `math`, `object` and of comments is dropped. In a Markdown paragraph the text between two such inline tags is text and stays, as text. Attribute values and block text: HTML quote rules; the references `amp`, `lt`, `gt`, `quot`, `apos`, `nbsp`, `copy` and the numeric ones are decoded **before** S-95 and S-96, another one stays as written. Every other attribute (`on*`, `style`, `class`, `align`) is dropped |
| S-99 | Shape and budget. Containers nest as the parser gives them (at most 8, `max_depth`). A list in a quote, a quote in a list or a quote, and a heading in a list or a quote stay what they are. Budget: 48 KiB of text (texts, code, alt texts, URLs) and 6,000 nodes (each block, item, row, cell and inline is one). A paragraph, a heading and a code block are whole; a list stops between items, a table between rows, a quote between blocks. At the end of the budget the tree stops and `cut` is true |
| S-100 | Code blocks: `<pre><code>` with the text as it is, no highlighting, the first word of `info` as a small label, and the Copy button: a `<button type="button" data-copy={text}>` with the inner `data-copy-label` span of `CopyButton.boink`, in a wrapper `hidden live:block`. No Boink handler (4.4) |
| S-101 | Layout. Hero: the install command, then "In the app header" (the header line with Copy, Q731 (6)). Main column: the README block (`id="readme"`, no title), "Modules", "Dependencies" with "Used by". `Shown`: the view, with no line above it (Q-325-27); `cut` adds below it "The README continues on GitHub" (link `source`). `Absent`, `TooBig`, `Failed`: the description (when there is one), then the stub with the link to the README on GitHub (`Failed`: "The README could not be loaded"; `TooBig`: "The README is too large to show here"; `Loading`: "The README will load in about a minute. Refresh the page to see it."). Tabs: "README", "Modules" (when there are modules), "Dependencies", "Versions". The facts column gets "Tags" after "Repository" |
| S-102 | `Shell.csp`: `img-src 'self' https:`. Nothing else in the CSP changes. README links get `rel="nofollow ugc noopener"`. README images get `loading="lazy"` and `referrerpolicy="no-referrer"`, both before `src` |
| S-103 | README text and URLs reach the page only through `Html.text` and the values of `Html.attr` in `ReadmeView`. Each tag, attribute name and class there is a literal. No README value is put in `style`, `on*`, `srcdoc`, or in a `script` or `style` element. The heading level comes from a `match` on 2 to 6, not from a tag name in the data |
| S-104 | **Dropped** (it was the vendored copy). The id is not used again |

### 4.1 The data (`ReadmeDoc`)

The recursive tree crosses to the browser, after the Talon rules. It is Talon's own type, not `Md.Block`:

| Reason | |
| --- | --- |
| No raw HTML node | The browser and the view cannot meet unchecked HTML |
| Each URL in it passed S-95 or S-96 | The view has no policy |
| An image has `width` and `height` | `Md.Image` has not (S-98 needs them) |
| The text in the Cache API does not change with a Boink release | Only `Readme.rules_version` changes it |

```roc
ReadmeDoc :: [].{
	Block := [
		Para(List(Inline)), Heading({ level : U8, id : Str, content : List(Inline) }),   # level 2 to 6
		Rule, Code({ lang : Str, text : Str }), Quote(List(Block)),
		Items({ ordered : Bool, start : U64, tight : Bool, items : List(List(Block)) }),
		Table({ aligns : List([Plain, Left, Center, Right]), head : List(List(Inline)), rows : List(List(List(Inline))) }),
	].{ is_eq : _, encoder_for : _, parser_for : _ }
	Inline := [
		Text(Str), Code(Str), Break, Emph(List(Inline)), Strong(List(Inline)),
		Link({ href : Str, content : List(Inline) }), Image({ src : Str, alt : Str, width : Str, height : Str }),
	].{ is_eq : _, encoder_for : _, parser_for : _ }
	Doc : { blocks : List(Block), cut : Bool, source : Str }   # source: the GitHub blob URL
}
Api.Readme : [Shown(ReadmeDoc.Doc), Absent, TooBig, Failed, Loading]
```

(In the file the names are qualified, `ReadmeDoc.Block`, as in the prototype.)

### 4.2 The view (`ReadmeView`)

`ReadmeView.view : ReadmeDoc.Doc -> View({})`: `block` and `inline` call themselves. It takes the place of the 6 components. `Package.boink` shows it with `{@render ReadmeView.view(doc)}`, with no `key=`: the key is then the value `doc`, by `==`.

| Point | Rule |
| --- | --- |
| Tables | Explicit `thead` and `tbody` (the HTML parser adds a missing `tbody`, and then the hydration repairs) |
| Tight list | The inlines of a paragraph stand in the `li`, with no `p` |
| A `p` | Holds inlines only, never a `div` |
| Classes | Literal Tailwind classes with the theme tokens. `styles/site.css` gets `@source "../ReadmeView.roc";` (F17). No `prose` |
| Depth | 8 containers with 2 elements each, about 4 for a block, 4 for inlines, and the page around it: about 35 elements. Measured: 14 at most (from `#app`). The limits of Boink and of the HTML parser are 512 |

### 4.3 The limits that remain, and why

| Limit | Value | Why |
| --- | --- | --- |
| List levels | 8 (was 3) | 3 was a limit of the flat tree only. Real READMEs use 2 (F2) |
| Quote in quote, heading in list or quote | No limit but `max_depth` | They were limits of the flat tree only |
| `max_depth` | 8 (Q731 (7)) | Bounds the recursion of the view |
| Text | 48 KiB (Q731 (4)) | The text is in the page two times (HTML and flags) |
| Nodes | 6,000 (new) | The text limit alone does not limit empty nodes: `---` lines, empty cells and `#` lines have no text. 15 KB of `#` lines gives 426 KB of HTML at 6,000 nodes, and more with no limit. The largest real README has 3,031 |
| Table rows and columns | No own limit (was 100 and 12, with no notice to the reader) | The two budgets are enough, and the page now says when a table is cut |
| Input | 128 KiB (was 512 KiB), and the guard | F13: a hostile README of 512 KiB can use all the CPU time of the request, and a request that dies is not kept, so each view does it again. The largest real README is 74.5 KB |

**The guard (Q-325-23).** The parser has many costs that are products (lines x bytes, tokens x tokens), and they add up over the paragraphs. Plain limits do not close them (`research/slice-325/guard/proposed.out`: a 2 KB text takes 2.0 s, 4,000 `>` crash the parser). `Readme.measure : Str -> { work : U64, depth : U64, cells : U64 }` counts in one pass over the bytes. Each count is at least what the parser counts. One unit of work is about 10 ns of the native probe.

A **run** is the lines between two blank lines (a blank line has only spaces and tabs, and then maybe one CR). `/` is a whole-number division.

| Count | Rule |
| --- | --- |
| Depth of a line | In the start of the line (white space, digits, `>`, `-`, `+`, `*`, `.`, `)`): 1 for each `>`; 1 for each list marker with white space or the line end after it; 0.5 for each column of white space (a tab is 4 columns). The start ends at two marker bytes with no space between them. The depth of the file is the largest one |
| Cells | The sum over the runs of: lines x (the most `\|` in one line + 1) |
| Work of a run | 5 x T x T, where T is the count of `[ ] * _ ! < & \`, backticks and line ends; plus bytes x (3 x the count of `<`, + the count of `]`, + the count of backticks after a backslash, + the smaller of the count of backticks and 80); plus 20 x the sum, for each `]`, of the distance back to the first `[` of the run; plus, when a line of the run starts with `[` (after container markers), 12 x lines x (bytes + 300 x the count of `&`) |
| Work of the file | The sum of the runs; plus 6 x lines x lines; plus 22 x S x S, where S is the count of lines whose first byte after spaces and tabs is `- + * # > \| _ =` or a digit; plus A x A / 2, where A is the count of `<`; plus 1,600 x the count of `&`; plus 500 x the count of `\|`; plus 50 x cells; plus 130 x bytes |

`research/slice-325/guard/Guard.roc` is the form that was measured, and the code does what it does. Where the table is not exact:

| Case | Rule |
| --- | --- |
| A line end at the end of the text | One more line begins there, also in the last run (`"a\n"`: 2 lines, 2 cells, work 389) |
| An empty text | One run of one line (1 cell, work 56) |
| White space on a blank line | It counts in the bytes of the run before it, and in the depth |
| Half a depth | Rounded down after the largest one is found |
| A list marker at the end of the text | It does not count in the depth |

| Check (`worst.out`, `worker-final.out`, `real.out`) | |
| --- | --- |
| Real READMEs that pass | 53 of 53. The largest: work 23.6 M, depth 22, cells 1,463, 74,458 bytes |
| 76 hostile patterns at the largest size that passes, native | At most 370 ms |
| The same texts, a page in the local Worker | At most 272 ms, no 503 |

The weights are fitted to Boink 0.0.7 and nightly 12-16. **After an upgrade of one of them, run `cal.mjs` and `worst.mjs` again.** Not measured: the CPU time on Cloudflare.

### 4.4 The Copy button

`{@render e}` leaves out handlers, but the site has no handler on a Copy button (F10).

| Option | For | Against |
| --- | --- | --- |
| A. The markup of `CopyButton.boink` in `ReadmeView`, `data-copy` = the code (**chosen**) | No new JS; works before the hydration; proved in the browser | The code is in the HTML one more time (median 0.9 KB, max 5.9 KB in the 53) |
| B. A button with no text, and `site.js` reads the `code` element | No second copy of the code | A second way to copy in `site.js` |
| C. Top-level code blocks as components between `{@render}` parts | Can have a handler | Not needed; a code block in a list has no button |
| D. No button | Least | Drops S-100, which the user approved |

### 4.5 Cost (a copy of the site at HEAD with Boink 0.0.7, `OPT=size`; `sizes.out`)

| Build | Client wasm | gzip | Brotli | Worker wasm | gzip |
| --- | --- | --- | --- | --- | --- |
| No README | 715,425 | 208,572 | 161,053 | 2,131,968 | 628,793 |
| README, recursive tree (**proposal A**) | 895,479 (+180 KB) | 255,138 (+46.6 KB) | 192,314 (+31.3 KB) | 2,579,570 (+448 KB) | 772,634 (+144 KB) |
| Only the data, no view | 844,293 (+129 KB) | 237,362 | 180,387 | | |
| README, flat node list on the wire (variant B) | 797,848 (+82 KB) | 233,729 (+25.2 KB) | 177,634 (+16.6 KB) | 2,424,942 | 733,131 |

The 21 KB of the Boink docs is only the first `{@render e}`. The larger part is the JSON reader of the two recursive types. Variant B (`ReadmeWire.roc`) sends a list of records in document order with child counts and builds the same tree in the browser: 21 KB less gzip, one time for each visitor and release, for about 150 lines of codec by hand and 45 % more JSON before compression. See Q-325-16.

| Page data of the 53 READMEs | Median | p90 | Max |
| --- | --- | --- | --- |
| JSON of the README | 6.8 KB | 21.2 KB | 81.3 KB |
| The same in the flags element (escaped again) | 7.5 KB | 23.2 KB | 91.6 KB |
| HTML of the README | 9.6 KB | 38.6 KB | 147.3 KB |
| Both, Brotli | 2.9 KB | 8.8 KB | 27.6 KB |

Version 2 said "the flags stay under about 70 KB": this is not true for the largest README. Hydration in the prototype: about 30 ms for a small README, 144 ms for the slowest of the 53 (check build, wasm start included).

`Shell.limit` and `Shell.check_size` (64 KiB) have no caller. Remove them with their two `expect`s (accepted in version 2, Q-325-6).

### 4.6 A parse that does not end (Q-325-24)

The guard is an estimate. A README that passes it and still kills its request (CPU time, memory, stack) must not do that at each view.

`Readme.Kept : [Done(Api.Readme), Started(U64)]` is the value in the Cache API. `Started` has the time in ms.

```
 GET of the README, guard passes
   -> put Started(now), max-age 600 s, and wait for the put
   -> parse and map (the request waits until the end)
   -> put Done(Shown(..)), max-age 24 h      (it replaces the marker)
```

`Readme.seen : Readme.Kept, U64 -> [Show(Api.Readme), Wait]` (the second value is the time now, in ms):

| Kept value | Result | Reason |
| --- | --- | --- |
| `Done(r)` | `Show(r)` | |
| `Started(at)`, less than 60 s old, or `at` is later than now | `Wait` | Another request parses now |
| `Started(at)`, 60 s old or more | `Show(TooBig)` | A request has at most 30 s of CPU time (the default of Workers), so the parse died |
| No value (also after 600 s) | A new GET and a new parse | One new try each 10 minutes for each data centre |

| Point | Rule |
| --- | --- |
| The view that parses | It waits for the end of the parse. Roc code cannot be stopped after a time, and the guard keeps the parse at about 0.5 s |
| A view with `Wait` | It reads the Cache API again each 100 ms, for at least 500 ms. A `Done` in that time is shown. After that: `Loading` |
| The marker | Only when `outcome` gives `Parse`. 404, `TooBig` of the guard and `Failed` write no marker |
| A page or an `/api` answer with `Loading` | `cache-control: no-store`, so that a refresh asks the server |
| "The README is too large to show here" | Only for a README that the guard refuses, and for a parse that died |

## 5. Security

| Attack | Stopped by | Proof |
| --- | --- | --- |
| `<script>`, `<iframe>`, `<style>`, `<svg>` in the README | S-98: no HTML is copied. Boink also leaves out a `script` element in `{@render e}` | Run: `hostile.md`, no such element, no dialog |
| `onerror=`, `onclick=` in a tag | S-98: only 5 attributes are read. S-103: names are literals | Run: 0 `on*` attributes |
| `javascript:` in a link, with case, tab, space or a reference in it | S-95 is an allow-list of schemes. Second line: Boink refuses it in the server render and in the browser | Run: both lines (`raw-data.json` has data that passed no Talon rule) |
| `data:`, `vbscript:`, `//host`, `\\host` | S-95 only. **Boink does not refuse these**, so the tests of S-95 are the protection | Run |
| `" onmouseover="` in a URL, an alt text, a heading, a code label | `Html.attr` and `Html.text` escape | Run |
| `</script>` in the flags | `Shell.script_json` (as today) | Run in the site copy |
| An element id of the page taken by a README heading | The prefix `readme-` | Run |
| Much CPU time or a very large page | S-93, S-99 | Run (4.3) |
| A visitor's IP goes to an image host | Accepted by the user (Q731 (3)); `referrerpolicy` (S-102) | — |

## 6. Files

| File | Change |
| --- | --- |
| `site/server.roc` | `md` URL (`https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst`); `pkg!` calls `Registry.readme!` |
| `site/checks.roc` | The same `md` URL, and `core` and `html` when it renders `ReadmeView` |
| `site/ReadmeDoc.roc`, `Readme.roc`, `ReadmeHtml.roc`, `ReadmeView.roc` | New |
| `site/Registry.roc` | `readme!` |
| `site/Api.roc`, `Make.roc`, `Head.roc` | `Pkg.readme : Api.Readme`; `Make.pkg` gets it as it gets `compat` |
| `site/Package.boink` | S-101 |
| `site/Shell.roc` | S-102; `limit` and `check_size` go |
| `site/styles/site.css` | `@source "../ReadmeView.roc";` |
| `site/lib/Catalog.roc` | S-91 |
| `site/README.md` | `README_BASE`, the new files |

Not made (they were in version 2): `site/vendor/boink-markdown/`, its `SOURCE.md` and licence line, `scripts/vendor-boink-markdown.sh`, the 6 `Readme*.boink` components, the vendor tests. No file of these is on main but `research/slice-325/vendor-boink-markdown.sh`, which stays as research. Licence: the package is UPL-1.0 and brings its own `LICENSE` and `THIRD_PARTY_NOTICES.md`; the site uses it by URL, as it uses `core` and `html`.

`site.patch` in the prototype is a small form of these edits on a copy of the site. It is a proof, not the code to merge.

Who fetches stays as in version 2: the site Worker at request time with the Cache API. The cron would need a KV key for each tag; the registry stores facts for each release, not texts.

## 7. Test plan (the test agent writes red tests from it)

Talon does not test the parser: Boink has its own tests for CommonMark, the text layer and the autolinks. One small test pins what Talon relies on, so that a new Boink release that changes it fails here.

### 7.1 Pure functions

| Function | Rules | Cases |
| --- | --- | --- |
| `Md.parse` with the options of S-94 (one contract test) | S-94 | One text with: a soft line end (`Soft`), a raw tag (`Html`), a bare URL (a `Link`), a short table row (padded), a repeated heading (`-1`), a quote 9 deep (8 stay, the text stays) |
| `Readme.source_url(base, owner, repo, tag)` | S-92 | A tag with `+`, `/`, a space, `%`, `#`; a base with and without a final `/` |
| `Readme.tag_of(asset_url)` | S-92 | A normal URL; a tag with `/`; not a release URL |
| `Readme.cache_key`, `Readme.keep_for(outcome)` | S-92 | 24 h for `Shown`, `Absent`, `TooBig`; none for `Failed`; the rules version in the key |
| `Readme.outcome(status, body)` | S-93 | 200; 404; 403; 500; not UTF-8; each limit of the guard at its value and one over |
| `Readme.measure(text)`, `Readme.fits(text)` | S-93, 4.3 | Each count on small texts, computed by hand from the table; each weight; a line of only spaces ends a run; CRLF; no line end at the end of the text; each limit at its value and one over; the hostile texts of `guard/proposed.out` and `guard/worker-holes.out` do not fit |
| `Readme.seen(kept, now)` | 4.6 | `Done`; 59,999 ms and 60,000 ms; a time later than now |
| `Readme.link(ctx, dest)` | S-95 | `JavaScript:alert(1)`; a leading space or tab; `java\tscript:`; `data:`; `vbscript:`; `ftp://`; `//evil.example`; `\\evil.example`; `https:evil`; `x:y`; `../../x` (clamped); `a/%2E%2e/%2e%2E/b`; `./docs/a.md#b`; `docs/a b.md` (no link); `#Install`; `#`; `mailto:`; `HTTP://`; 2,000 and 2,001 bytes |
| `Readme.image(ctx, src, alt)` | S-96 | Relative; `raw.githubusercontent.com`; `github.com/.../raw/...`; `.../blob/...?raw=true`; another https host; `http://` (alt text with a link); `data:image/png` (text); an image inside a link |
| `ReadmeHtml.tokens`, and `Readme.of_blocks` on HTML | S-98 | `<img src=x onerror=alert(1)>`; `<a href="javascript:x">t</a>`; `<a href="&#106;avascript:x">`; `<a href="?a=1&amp;b=2">`; `<b>t</b>`; an `<em>` with no closing tag; a closing tag with no opening tag; `<b><i>x</b></i>`; `<script>x</script>` as a block (dropped) and inline (text `x`); `<p align="center"><img src="logo.png" width="200"></p>`; a comment, open and closed; `<h1>T</h1>` with text before and after; an attribute with `&quot;`; `width="99999"`; `<a` at the end of the text |
| `Readme.of_blocks(blocks, ctx)` | S-94, S-97, S-99, S-101 | Each block kind; heading levels 1 to 6; a heading in a list; a quote in a quote; a list 8 deep; bold in bold; a Markdown link and a bare URL inside `<a href>` (no link in a link); `&#13;` (a space); `Soft`; `source`; budget: text of exactly 48 KiB and one byte more; exactly 6,000 nodes and one more; a list cut between items; a table cut between rows; a first code block over the budget (no block, `cut`) |
| `ReadmeDoc.Doc` through JSON | 4.1 | Each kind nested 3 deep: `parse(to_str(d)) == Ok(d)` |
| `Html.render(ReadmeView.view(doc), {})` | S-100, S-102, S-103 | `thead` and `tbody`; tight and loose list; `ol start`; an empty id gives no `id`; `rel`, `loading`, `referrerpolicy`; the button has `data-copy` with the exact code (escaped) and no `on*`; level 1 and 9 give `h6`; hostile texts in each field give no `<script`, no new attribute |
| `Shell.csp` | S-102 | Contains `img-src 'self' https:`; still no `unsafe-inline` |
| Catalogue JSON | S-91 | An old text with `readme` and `examples` is read; the new text has neither |

Files (proposal): `site/tests/unit/ReadmeTest.roc`, `ReadmeLinkTest.roc`, `ReadmeHtmlTest.roc`, `ReadmeViewTest.roc`, run from `site/checks.roc` (the modules are beside `app.roc`, not in `lib/`). Existing tests that change (test agent): `CatalogTest.roc`, `FileTest.roc`, `DocsCatalogTest.roc`, `Fx.roc`, `AboutChecks.roc`, `FileChecks.roc` (the members `readme` and `examples`). No third-party README text goes into the repository.

### 7.2 E2E (code agent), with a fake raw host

`site/tests/e2e/fake-readme.mjs <port>` gives texts written for the test, or a status or a delay for a path (`fake-readme.mjs` in the prototype is a start). Run: `wrangler dev` with `--var README_BASE:http://127.0.0.1:<port>`.

| # | Check |
| --- | --- |
| E1 | Headings with `readme-` ids, a table, a list of 4 levels, a relative image (the check reads `src`; it does not load it), a relative link to `github.com/.../blob/<tag>/...` |
| E2 | No heading "Overview". Tabs README, Modules, Dependencies, Versions. Modules and Dependencies after the README. Tags in the facts. The header line in the hero |
| E3 | A hostile README: no dialog; in `#readme` no `script`, `iframe`, `style`, `svg`, no `on*` attribute, no `javascript:` or `data:` URL |
| E4 | Hydration: `app.hydration.hydrated`, no repair, and the README node before the boot is the same node after it |
| E5 | Client navigation from a search result shows the README, in the same document |
| E6 | 404: the description and the stub. 500 and a 6 s delay: "The README could not be loaded", status 200, the rest of the page is there |
| E7 | Over the budget: "The README continues on GitHub". Over the guard: the stub |
| E8 | A package with a file prefix shows the README of the repository, with no line above it |
| E9 | The CSP has `img-src 'self' https:`; an https image of another host is an `<img>` with `referrerpolicy="no-referrer"`; an `http:` image is a link |
| E10 | The second view sends no request to the fake host; after a 500 the next view does |
| E11 | The Copy button of a code block copies the exact code and says "Copied" |
| E13 | A marker that is new: after at least 500 ms the page has "will load in about a minute", status 200, `no-store`. A marker of 60 s: "too large". A marker that is replaced in the wait: the README. A parse that dies (a test build with no guard, or a kept marker): the next view is 200 |
| E12 | axe: no new violation, light and dark. Screenshots for the review |

### 7.3 Mutants (filtered run)

| # | Mutant | Test that must fail |
| --- | --- | --- |
| 1 | S-95 as a deny-list (refuse only `javascript:`) | `data:`, `vbscript:`, `x:y` |
| 2 | The `..` clamp, or `%2e` not read as `.` | `Readme.link` |
| 3 | The `#` rewrite without `readme-` | `Readme.link` |
| 4 | References decoded after S-95 | `&#106;avascript:` |
| 5 | The link-in-link rule removed | `Readme.of_blocks` |
| 6 | `>` for `>=` in the text or the node budget | The two edges |
| 7 | The run of the guard not ended at a blank line | `Readme.measure` of two paragraphs |
| 8 | `Failed` kept 24 h | `Readme.keep_for` |
| 9 | `put!` changed to a dropped `put_after!` | E10 |
| 10 | The marker shown as `TooBig` at once | `Readme.seen` |
| 11 | No marker before the parse | E13 |

(`tbody` removed is not a mutant now: Boink 0.0.7 adds a missing `tbody` itself.)

## 8. For other owners (not part of this slice)

| To | Finding |
| --- | --- |
| Boink | `Md.parse` 0.0.7 takes quadratic time (F13), and the docs say "linear". Patterns and times: `growth-md.mjs`, `growth-md.out`. A place to look: `Block.roc` line 247 (`st.stack.update(k, \|o\| { ..o, kids: o.kids.append(n) })`, may copy `kids` for each block; not proved); the delimiter pass of `Inline.roc`; `Slug.free` counts from 1 for each repeat |
| Boink | A native stack overflow on one paragraph of 90,000 `[` (F14) |
| Talon site | `Registry.compat!` drops the result of `Cache.default.put_after!` (`site/Registry.roc`, in `compat!`), so the test results are probably never kept, and each package view asks the registry again (F16; proved for the same pattern in `readme!`, not measured for `compat!`). The fix is `put!` |

## 9. Changes from version 2

| Item | Version 2 | Version 3 | Why |
| --- | --- | --- | --- |
| Q731 (2) | Copy in `site/vendor/` | Released package by URL | The release exists |
| Q731 (4), one item | Lists to 3 levels | 8 levels | The flat tree is gone (Q-325-14) |
| S-93 | 512 KiB | 128 KiB and the guard | F13 (Q-325-15) |
| S-94, 4.1 | Flat tree, 6 components | Recursive `ReadmeDoc`, one view | `{@render e}` |
| S-95 | | Also refuses a backslash and `https:x`; reads `%2e` as `.` | A browser reads them so |
| S-98 | | Names the references; no link in a link; more dropped elements; no id for an HTML heading | F12; the package gives ids to Markdown headings only |
| S-99 | Quote in quote joined; heading in a list was a bold paragraph; tables to 100 rows and 12 columns | They stay as written; a node budget; a cut inside a list or a table | Limits of the flat tree; the hole in the text budget (4.3) |
| S-92 | The pattern of `compat!` | `Cache.put!` | F16 |
| S-101 | Header line in the main column | In the hero | Q731 (6) |
| S-104 | Vendor check | Dropped | No copy |

What remains of `example` (slice 322): the key is already removed on main (commit 032644d44). Only S-91 remains: `Catalog.Meta.readme` and `Catalog.Meta.examples`, their two wire members and their literals in `Make.light` and in the tests.

## 10. Questions

Closed:

| Id | Answer |
| --- | --- |
| Q-325-11 | Q731 (6): the hero, under the install command |
| Q-325-12 | Q731 (7): Boink wrote and released the package |
| Q-325-13 | 8, approved with Q731 |

Accepted as recommended by the user, 2026-12-22:

| Id | Question | Accepted answer |
| --- | --- | --- |
| Q-325-14 | Q731 (4) says "nested lists to 3 levels". That was a limit of the flat tree. May lists nest to 8 levels (`max_depth`), and may a quote in a quote, a heading in a list and a table of any size stay as written, inside the budget? | Yes. No real README of the 53 nests deeper than 2, so the page is the same today, and the code has no special case |
| Q-325-15 | The released parser is slow on hostile text (F13). May Talon refuse such a README before the parse (S-93: 128 KiB, 2,000 block lines, 2,000 marks in one paragraph, 20,000 in all) and show the stub with the GitHub link? Or does the slice wait for a faster Boink release? | Add the guard now and do not wait. Send the finding to Boink. (The limits of this row are replaced: Q-325-23) |
| Q-325-16 | The README adds 46.6 KB gzip (22 %) to the client wasm. Variant B adds 25.2 KB, but needs a codec by hand of about 150 lines and more tests (4.5) | Variant A, the typed recursive tree. The wasm is cached for a year, and B can come later with only a new `rules_version` |

Gaps that the test agent found; the answers are accepted by the user, 2026-12-22:

| Id | Rule | Answer |
| --- | --- | --- |
| Q-325-17 | S-92, S-95, S-96 | `tag_of` percent-decodes the tag of the asset URL one time. Each URL that Talon makes with a tag (README source, link, image, `source`) percent-encodes it again. `/` stays as it is |
| Q-325-18 | S-98 | In the text of an HTML block, each run of white space (line ends too) is one space, and there is none at the start or the end of a paragraph or a heading. A part of only white space gives no paragraph |
| Q-325-19 | S-96 | An image that is not shown and has an empty alt text gives nothing (no empty link) |
| Q-325-20 | S-99 | The ids of headings (as S-97 defines them, with `readme-`) and the labels of code blocks count as text. The table, its head row and each list item are one node each |
| Q-325-21 | S-98 | A tag that is still open at the end of the text is dropped. The text before it stays |
| Q-325-22 | S-93, S-101 | A timeout, no answer, and the texts of the page (subfolder line, "continues on GitHub", "could not be loaded") have no pure function. The e2e checks E6 to E8 cover them |

From the code step; decided by the user, 2026-12-22:

| Id | Question | Answer |
| --- | --- | --- |
| Q-325-23 | The marker limits of S-93 let slow texts through. A new guard? | Yes: the work estimate, depth 100, 100,000 cells, 128 KiB (4.3) |
| Q-325-24 | What do other views show when a parse is not complete, or died? | Changed by the user: while it is not complete, "will load in about a minute, refresh"; "too large" only when the parse died. The server waits at least 500 ms before it shows the first text (4.6) |
| Q-325-25 | Must `Make.pkg` always get `readme`? | Yes, a required field |
| Q-325-26 | The text of `TooBig`; keyboard scroll of code and tables (`tabindex="0"`); `talon-site` as the user agent; `prefixed` set for each package after the cache read | Accepted (`prefixed` is removed: Q-325-27) |
| Q-325-27 | The line "From the README of the repository o/r" above the README of a package with a file prefix | Removed by the user, 2026-12-22, after the staging deploy. It changes Q731 (4) |

## 11. Risks

| Risk | Answer |
| --- | --- |
| `raw.githubusercontent.com` gives 429 to Cloudflare egress IPs | 24 h cache for each tag; `Failed` shows the stub; a log line. If frequent: a registry proxy with the app token (a later slice) |
| A new Boink release changes the tree | The contract test (7.1); the type is Talon's own; `rules_version` in the cache key |
| A legal README fails the guard | 53 of 53 pass; the largest use is 47 % of the work and 57 % of the size. The stub links to GitHub |
| A Markdown edge case gives a bad tree | The tree is typed and escaped: wrong layout at worst, never script |

## 12. Research files

`research/slice-325/proto-render-0.0.7/`:

| File | What |
| --- | --- |
| `Readme.roc`, `Html0.roc`, `ReadmeDoc.roc`, `ReadmeView.roc` | The prototype of S-93 to S-103. Not in it: numeric references, the GitHub `raw`/`blob` image forms, `prefixed`, the texts of S-101 |
| `ssr.roc`, `Page.boink`, `ReadmeCard.boink`, `app.roc`, `www/` | The server half (native) and the browser half |
| `checks.roc` | 8 `expect`s: the URL rules and the view with hostile data |
| `hydrate.mjs`, `hydrate.out` | Hydration, node identity, the Copy button, hostile input, in headless Chrome |
| `site.patch`, `fake-readme.mjs`, `e2e-site.mjs` | The README in a copy of the real site under `wrangler dev` |
| `survey.mjs`, `survey.out`, `density.mjs`, `density.out` | Sizes and shapes of the 53 READMEs (numbers only) |
| `growth*.mjs`, `growth*.out`, `mdonly.roc`, `limits.mjs`, `limits.out` | Time on repeated patterns, and at the limits of the guard |
| `ReadmeWire.roc`, `wire.roc`, `sizes.out` | Variant B, and the wasm sizes |
| `fixtures/` | Texts written for this prototype |

Older, for version 1 and 2: `boink-markdown-package.md`, `vendor-boink-markdown.sh`, `proto-boink-md/`, `proto-recursive-json/`, `proto-roc-parser/`, `fetch-readmes.sh`, `survey.py`, `survey.out`.
