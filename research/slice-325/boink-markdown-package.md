# Plan for roc-boink: the package `boink-markdown`

Status: proposal from Talon slice 325 (Design Q731 (2), 2026-12-21). Nothing in roc-boink is changed by Talon. The owner of roc-boink decides and releases. Talon uses a vendored copy until then (`docs/slices/325-readme.md` section 6).

Goal: the Markdown parser of `plugins/markdown` becomes a package that two users share:

| User | Needs |
| --- | --- |
| The Boink build plugin (`.md` to `.boink`) | Byte offsets of each piece (the source map, PL2 M4), boink holes, block lines, front matter. Its output must not change, byte for byte |
| The Talon site Worker (request time) | A tree with plain text (no offsets), GFM tables and GFM extended autolinks, heading ids, safe limits. No holes. No HTML string |

## 1. Facts (Boink 0.0.6, commit 54258d4c4bb46cb84e673e314603b4fef7a07f50)

| Module | Lines | Imports | Part |
| --- | --- | --- | --- |
| `Block.roc` | 961 | Hole, Inline, Tag | Parser: blocks, a tree of `Node` with `Seg` (offset, length, pad) |
| `Inline.roc` | 874 | Out (type `Piece` only), Entity, Hole, Tag | Parser: inlines of a `Piece`, `Inl` with offsets into the piece |
| `Entity.roc` | 374 | — | Parser: named character references (WHATWG table, CC BY 4.0) |
| `Tag.roc` | 162 | Hole | Parser: the HTML tag scan of CommonMark 6.6 |
| `Hole.roc` | 99 | — | Boink holes (`holes: Bool.False` does not call it) |
| `Out.roc` | 151 | — | Plugin: the `.boink` writer and the map. `Piece` and `gen` live here |
| `Render.roc` | 596 | Block, Front, Hole, Inline, Out | Plugin: `.boink` text. Also `heading_ids`, `slug`, `text_of`, `segs_piece`, `seg_piece`, `collect` (reference definitions), `info_word`, `url` (percent-encoding) |
| `Front.roc`, `Markdown.roc`, `main.roc` | 625 | plugin API | Plugin glue |

Probe (Talon `research/slice-325/proto-boink-md/`): the 6 parser files, copied unchanged, build with the Talon site compiler (nightly-2026-12-18-7727458) with 0 warnings, and a 140-line text layer parses the 6 largest and HTML-heavy registry READMEs at run time (native, under 10 ms, 7.6 MB peak). The parser has no GFM extended autolinks: 21 of 53 registry READMEs have a bare URL.

## 2. The package

Name: `boink-markdown` (release asset `roc-boink-markdown-<hash>.tar.zst`, as `roc-boink-html`). Directory: `packages/markdown/`. Licence: UPL-1.0; `Entity.roc` keeps its CC BY 4.0 notice (THIRD_PARTY_NOTICES row changes from `plugins/markdown` to `packages/markdown`).

### 2.1 Modules

| Module | From | Exposed | Content |
| --- | --- | --- | --- |
| `Md.roc` | new | yes (stable API) | The types and `parse`, `plain`, `slug` (2.2) |
| `Tree.roc` | new | no | Offsets to text: walks `Block.Node` and `Inline.Inl` and gives `Md.Block` and `Md.Inline` |
| `Autolink.roc` | new | no | GFM extended autolinks on text (2.4) |
| `Slug.roc` | `Render.roc` (`slug`, `text_of`, the loop of `heading_ids`) | no | Heading ids, used by `Tree` and by the plugin |
| `Src.roc` | `Out.roc` (`Piece`, `gen`), `Render.roc` (`seg_piece`, `segs_piece`, `collect`, `info_word`, `unpipe`) | yes, "for the build plugin, not stable" | The offset layer helpers |
| `Block.roc`, `Inline.roc`, `Entity.roc`, `Tag.roc`, `Hole.roc` | `plugins/markdown` | `Block`, `Inline` yes, "for the build plugin, not stable" | Unchanged, except the import of `Piece` from `Src` |

The plugin keeps `Out.roc` (the writer), `Render.roc`, `Front.roc`, `Markdown.roc`, `main.roc`, and imports `Block`, `Inline`, `Src`, `Slug` from the package. So the plugin keeps all byte offsets (its source map) and gets the shared parser. The plugin can also call `Md.parse` when it needs only text (for example the plain text of a heading for its id).

### 2.2 API (`Md.roc`)

```roc
Md :: [].{
	Opts : { tables : Bool, autolinks : Bool, ids : Bool, max_depth : U64 }

	## tables on, autolinks on, ids on, max_depth 32.
	default : Md.Opts

	Align : [Plain, Left, Center, Right]

	Block := [
		Para(List(Md.Inline)),
		Heading({ level : U8, id : Str, content : List(Md.Inline) }),   # id "" when ids are off or the slug is empty
		Rule,
		Code({ info : Str, text : Str }),                               # info: the whole info string, decoded; text ends with no line end
		Html(Str),                                                      # an HTML block as written (the reader decides)
		Quote(List(Md.Block)),
		List({ ordered : Bool, start : U64, tight : Bool, items : List(List(Md.Block)) }),
		Table({ aligns : List(Md.Align), head : List(List(Md.Inline)), rows : List(List(List(Md.Inline))) }),
	]

	Inline := [
		Text(Str),                                    # adjacent text pieces are joined; entities and escapes decoded
		Code(Str),
		Soft,
		Hard,
		Emph(List(Md.Inline)),
		Strong(List(Md.Inline)),
		Link({ dest : Str, title : Str, content : List(Md.Inline), auto : [No, Angle, Email, Extended] }),
		Image({ src : Str, title : Str, alt : Str }),
		Html(Str),                                    # an inline HTML tag as written
	]

	## The blocks of a text. Never fails. Link reference definitions are resolved and removed.
	## Front matter and boink holes are not read (the plugin reads them).
	parse : Str, Md.Opts -> List(Md.Block)

	## The text of inlines with no markup (alt text, heading ids, search).
	plain : List(Md.Inline) -> Str

	## The GitHub heading slug of `text` (the rule of PL2 M6).
	slug : Str -> Str
}
```

`dest` and `src` are the destinations as written, with escapes and references decoded, not percent-encoded and not checked: the reader decides what is safe (Talon: S-95, S-96).

Why a recursive tree and not the flat tree of the Talon site: the package is general. A reader with a fixed-depth view (a Boink template, which cannot recurse) converts it; Talon does this in `site/Readme.roc`. A later `Md.view : List(Md.Block) -> View(s)` (plain Roc, `Html.el`) is possible when Boink lets a plain view stand in a component (Talon slice 325 F8).

### 2.3 Text rules of `Tree`

| Id | Rule |
| --- | --- |
| BM1 | Text is the bytes of the piece: `Text(s, e)`, `Delim`, `Bracket` and `Lit` pieces next to each other become one `Text`. A `Soft` stays a `Soft` (the reader chooses space or line end) |
| BM2 | A paragraph after its link reference definitions (`Inline.defs`); an empty one is dropped. Definitions are collected from the whole document first (as `Render.collect`), the first of a label wins |
| BM3 | A code block: `info` is the info string with escapes and references decoded; `text` is the lines (with their pad) joined by `\n` |
| BM4 | A table cell: `\|` is `|` (as `Render.unpipe`), then the inlines. A row with fewer cells gets empty cells; extra cells are dropped (GFM) |
| BM5 | Headings: `id` is `Slug` of `plain(content)`, with `-1`, `-2` for a repeat in the document. `{#id}` is a boink page form: `Md.parse` does not read it |
| BM6 | `max_depth`: a container (quote, list, item) deeper than `max_depth` does not nest more: its blocks join the container at `max_depth`. Inline nesting (emphasis, links) deeper than `max_depth`: the inner content is lifted into the outer one. So the reader never recurses deeper than `max_depth` |
| BM7 | UTF-8: the input is a `Str`, so it is valid. Text cut at a byte position always ends on a character boundary (the parser cuts only at ASCII bytes) |

### 2.4 GFM extended autolinks (`Autolink`, GFM spec 0.29-gfm, "Autolinks (extension)"; cmark-gfm `autolink.c`)

| Id | Rule |
| --- | --- |
| AL1 | Only in `Text` (after BM1), never in `Code`, `Html`, the content of a `Link`, or an `Image` alt. With `autolinks: Bool.False`, never |
| AL2 | A start is at the beginning of the text, or after a space, tab, line end, `*`, `_`, `~` or `(` |
| AL3 | `www.` then a valid domain; `http://` or `https://` (ASCII case ignored) then a valid domain. A valid domain: segments of letters, digits, `_` and `-` (a byte 0x80 or more counts as a letter), separated by `.`; at least one `.` (for `www.` the dot after `www` counts); no `_` in the last two segments |
| AL4 | After the domain: the path, up to the first space, tab, line end or `<` |
| AL5 | Trailing punctuation: `?`, `!`, `.`, `,`, `:`, `*`, `_`, `~` at the end are not part of the link (repeat). A trailing `)` is cut while the link has more `)` than `(`. A trailing `;` after `&` and one or more letters or digits: that `&name;` is cut, then the rules repeat |
| AL6 | Email: `[A-Za-z0-9.+_-]+` then `@` then segments of `[A-Za-z0-9_-]` with at least one `.`. A trailing `.` is cut. A last byte of `-` or `_`: no link |
| AL7 | The link: `Link({ dest, title: "", content: [Text(the matched text)], auto: Extended })`. `dest` is `http://` + text for `www.`, the text for `http(s)://`, `mailto:` + text for an email. The text before and after stays `Text` |
| AL8 | `mailto:` and `xmpp:` prefixed forms (cmark-gfm extras): not in this version |

### 2.5 Limits

| Item | Rule |
| --- | --- |
| Depth | BM6 (`max_depth`, default 32) |
| Size | None in the package; the caller caps its input (Talon: 512 KiB). The docs say so |
| Time | Bounded "pathological" tests (CommonMark's list: deep brackets, many `*`, deep quotes) at 1,000 and 2,000 units, each with a 10 s limit, to show linear growth. Not stress sizes |

## 3. Tests the package brings

| Test | From | What |
| --- | --- | --- |
| CommonMark 0.31.2, 650 of 652 examples | `tests/plugin/markdown/Spec.roc`, `spec.sh`, `spec.py` (spec downloaded with sha256 check, not in git) | Run twice: through the plugin (unchanged), and through `Md.parse` plus a test-only printer `SpecHtml.roc` (tree to the spec's HTML). Both must pass the same 650 |
| GFM 0.29-gfm: tables and extended autolinks sections | new, same download method (`spec.json` of GFM, CC BY-SA 4.0, sha256) | `Md.parse` with `SpecHtml` |
| Plugin goldens | `tests/plugin/golden/md_*` (`md_Page.boink`, `md_Page.roc.map`, the reports) | Unchanged byte for byte: proof that the split does not change the plugin |
| Plugin rules | `tests/plugin/markdown/Rules.roc` | Unchanged |
| Text layer | new `tests/markdown/TreeTest.roc` | BM1 to BM7, one case each at least; `Soft`; joined text; references |
| Autolinks | new `tests/markdown/AutolinkTest.roc` | AL1 to AL7: each trailing rule, `www.` with `_` in the last two segments, email with a trailing `-`, inside a link (no link), inside code (no link) |
| Pathological, bounded | new | 2.5 |

## 4. Steps in roc-boink (in order)

| # | Step | Check |
| --- | --- | --- |
| 1 | Make `packages/markdown/`. Move the 5 parser files there. Move `Piece`, `gen` and the Render helpers into `Src.roc`, and `slug` and the id loop into `Slug.roc`. The plugin imports them | Plugin goldens and the 650 examples pass unchanged |
| 2 | Add `Md.roc` and `Tree.roc` (BM1 to BM7), and the test printer `SpecHtml.roc` | 650 examples pass through `Md.parse` too |
| 3 | Add `Autolink.roc` (AL1 to AL8) and the GFM tests | GFM table and autolink examples |
| 4 | Release asset `roc-boink-markdown-<hash>.tar.zst` in `build.zig` / the release script, `urls.txt`, `manifest.json`; THIRD_PARTY_NOTICES row; docs: GUIDE "The markdown package", CHANGELOG | Release checklist (section 5) |
| 5 | Later, a Boink design item: a plain view or a `View` value in a component, then `Md.view` | Its own design |

Talon can give steps 2 and 3 as code: its vendored copy has `Md.roc`, `Tree.roc`, `Autolink.roc` and `Slug`-equivalent code written for this API (both projects are UPL-1.0, same owner). Boink adopts them or writes its own.

Effort (estimate): step 1 half a day, step 2 one to two days, step 3 one to two days, step 4 the release process. Risk to plugin users: low. Step 1 changes only module paths, and the goldens check the output byte for byte. The plugin does not turn autolinks on unless its owner decides (then its output changes for bare URLs, a CHANGELOG line).

## 5. Release checklist (for the Boink release that has the package)

- [ ] `packages/markdown` builds with the release nightly and with the newest nightly that Talon uses (today nightly-2026-12-18-7727458), with 0 warnings (Talon's Worker build stops on a warning).
- [ ] 650 CommonMark examples pass through the plugin and through `Md.parse`.
- [ ] GFM table and extended autolink examples pass.
- [ ] Plugin goldens unchanged (or each change listed in CHANGELOG).
- [ ] `Md.roc` API is the one in 2.2 (Talon's vendored `Md.roc` compiles against the package: `CHECK` of Talon).
- [ ] The asset `roc-boink-markdown-<hash>.tar.zst` is in `urls.txt`, `manifest.json`, `SHA256SUMS`.
- [ ] THIRD_PARTY_NOTICES: the WHATWG row names `packages/markdown/Entity.roc`.
- [ ] GUIDE and CHANGELOG describe the package and say that `Block`, `Inline` and `Src` are for the plugin only (not stable).
- [ ] Tell Talon the URL: the site changes one header line (Talon slice 325 section 6.4).
