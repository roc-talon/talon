# Slice 322: the key `example`, the module doc links, and the website part of slice 320

Status: red tests approved by the user (2026-12-21). Red tests for Q730 (1) and (3) added (2026-12-21), waiting for the human review. Not deployed. Design Q730. Sources: Design Q728, Registry 7.4 (R-MD1 to R-MD8), R-AP2, R-AP84, slices 320 and 321.

User request (2026-12-21): "Add the `example` field — a combination of text and ```` ```roc ... ``` ```` blocks — that is also rendered by the website (on the package's page, between Overview and Modules, if present). If there is a clean way to derive this and the package has docs in the form `https://<docs origin>/basic-cli/0.29.0/Random/`, the modules on the package's page become links to the respective docs page."

## 1. Scope and split

| Part | What | Where |
| --- | --- | --- |
| 322a (registry) | The keys `example` and `module_docs` of `package.toml`: read, clean, store (migration 0011), serve in `about` of R-AP2. The GitHub homepage of a repository: clean, store in `repo_about` (the same migration 0011), serve in R-AP84 (H1 to H3) | `packages/records/Example.roc`, `ModuleDocs.roc`, `About.roc`; `worker/lib/PackageMeta.roc`, `ArchiveRead.roc`, `Reads.roc`, `IngestRoutes.roc`, `ReadRoutes.roc`, `lib/About.roc`, `ReconcileCron.roc`, `AboutRoutes.roc`; `sql/0011_artifact_about_example.sql` |
| 322b (website) | The website part of slice 320 (the join of R-MD1, the search of R-MD8) and the page: Example section, module links, Docs link. The module links derived from the homepage (S-87 to S-89) | `site/lib/Catalog.roc`, `site/lib/Docs.roc`, `Make.roc`, `Api.roc`, the page template, the cron (`Registry.roc`) |

Out of scope: code highlighting, the homepage as a "Docs" link (Q730 (2): never), README, a backfill of old releases, a deploy.

## 2. Rules of the example text (records `Example`, proposals)

| Id | Rule |
| --- | --- |
| X1 | The value is a TOML text (any of the 4 string forms). Another type: absent |
| X2 | CRLF and a lone CR become LF |
| X3 | A byte below 0x20 other than LF and TAB, DEL (0x7F), or a bidi control (U+202A to U+202E, U+2066 to U+2069): absent ("Trojan source") |
| X4 | A fence is a line that, after trailing spaces and tabs are cut, is exactly ```` ```roc ```` (opener) or ```` ``` ```` (closer). A line with a leading space is not a fence |
| X5 | In text, only ```` ```roc ```` opens a block. Other fences (```` ```sh ````, a bare ```` ``` ````) are text |
| X6 | In code, only ```` ``` ```` closes. Other lines are code, trailing spaces cut. A block that is not closed: absent |
| X7 | Text paragraphs are separated by blank lines. Each line is trimmed, the lines of a paragraph are joined with one space |
| X8 | Blank lines at the start and end of a block are dropped; an empty block is dropped. Limits: clean text at most 4096 bytes, at most 8 blocks, at most 24 parts. No part: absent. No line-length limit. Text with no code block is a valid example (Design Q730 (3)): the page shows the text. A text line that is exactly ```` ```roc ```` after trimming (it had a space or a tab before it, so X4 makes it text) makes the example absent, in any paragraph (Design Q730 (5)) |
| X9 | The clean text is the parts joined with `\n\n`, each block written as ```` ```roc\n…\n``` ````. `parts(clean(t)) == parts(t)`. Q730 (5): without the X8 rule, a lone ```` ```roc ```` text paragraph would become an opener in the clean text. A lone bare ```` ``` ```` text line has no such problem: in the clean text it always comes in text mode (after a closed block or between text parts), and X5 keeps it text, so it stays valid |
| X10 | Never HTML. The page escapes all text |

## 3. Rules of the module docs template (records `ModuleDocs`, proposals)

| Id | Rule |
| --- | --- |
| M1 | Starts with `https://` (lower case), has a host, at most 500 bytes, no space or control character. Also no C1 control character U+0080 to U+009F (UTF-8 `C2 80` to `C2 9F`, Design Q730 (6)) |
| M2 | `{module}` exactly once, `{version}` at most once, no other brace |
| M3 | A `/` after the host comes before the first placeholder (the host is fixed) |
| M4 | The link is the template with the placeholders replaced |
| M5 | A module name: only `A-Z a-z 0-9 _ .`, at least 1 byte. A version: only `0-9 A-Z a-z . + -`, at least 1 byte (only when `{version}` is used). Else no link |

Example: `module_docs = "https://roc-lang.github.io/basic-cli/{version}/{module}/"`.

## 4. Registry rules (322a)

| Id | Rule | Design |
| --- | --- | --- |
| K1 | `example` is read from the root table of `package.toml` and stored as its clean text (X9) | R-MD5 |
| K2 | `module_docs` is stored as it is when M1 to M3 hold | R-MD5 |
| K3 | A bad value of one key makes only that key absent | R-MD5 |
| K4 | A template that fails M1 to M3, or a value of another type: absent | R-MD5 |
| K5 | A fault of the whole file (slice 320 P4) makes all keys absent. Only the root table counts | R-MD5 |
| P1 (changed) | A row when at least one of the 6 keys has a value (the example alone is enough) | R-MD3 |
| F1 | `about` members in alphabetical order: description, docs, example, license, module_docs, tags | R-AP2 |
| F2 | `example` and `module_docs` are left out when absent. A slice 320 body is the same byte for byte, its ETag does not change | R-AP2 |
| F3 | `About.decode_file(body)`: `Err(None)` when no `about`; `BadJson` for a wrong form | — |
| F4 | A slice 320 body is decoded with both new keys absent | — |

| H1 | The GitHub homepage: the member `homepage` of the repository answer (R-PU31), cleaned by `ModuleDocs.homepage`: spaces and tabs at the ends cut; `https://` (lower case), a host; no byte below 0x21, no DEL, no C1 control character U+0080 to U+009F (as M1, Q730 (6), for consistency), none of `? # { } \\ " < > '`; a `/` added at the end when missing; at most 400 bytes. Missing, `null`, `""`, another type, or a refused text: absent (NULL). `About.homepage_of` (Worker) | R-MD7, R-RE28 |
| H2 | The reconcile writes it in `repo_about.homepage` in the upsert of R-RE28 (a 200 answer). A change of the homepage alone is a change (`time` changes). A 304 writes nothing. Migration 0011 adds the column and sets each `repo_checks.repo_etag` to NULL one time, so the next pass reads each repository in full (as 0008 did) | R-RE28, R-MD7 |
| H3 | R-AP84: the member `homepage` of an item, after `ratings`, only when present (an item with no homepage has the bytes of slice 321). The reader (`About.decode_page`) takes a missing member as absent; `null` or another type is `BadJson` | R-AP84 |

Storage: `sql/0011_artifact_about_example.sql` adds `example TEXT` and `module_docs TEXT` (NULL allowed) to `artifact_about`. `Reads.AboutRow` grows to 6 fields (limit 10). The insert has 7 parameters, `WHERE NOT EXISTS` as before. `PackageMeta.File = { fields, example, module_docs }`; `PackageMeta.of_bytes` stays as it is. The same migration adds `homepage TEXT` (NULL allowed) to `repo_about` and sets `repo_checks.repo_etag = NULL` (H2). `AboutRoutes.Row` grows to 6 fields. The upsert of `ReconcileCron.about_stmts` has 6 parameters and compares `homepage` too. `About.Fields` (Worker) does not change: `homepage_of` is a separate read. The file name of 0011 stays (the tests use it).

## 5. Website rules (322b)

| Id | Rule |
| --- | --- |
| S-82 | `Catalog.Facts.about : About.File` keeps the file of each fetched hash. It goes through the catalogue JSON. An old catalogue text has `no_file` |
| S-83 | `Catalog.apply_files(data, files)` stores the about of each hash, then joins into `meta`, field by field: the file of the shown version first, then the GitHub value. `tags = []` is no value (Q728 (2)). readme and ratings do not change. Cron order: build, `apply_about`, `apply_files` |
| S-84 | `Catalog.file_of(p)` is the file of the version that the page shows (R-MD4: not a yanked newer one) |
| S-85 | `Make.pkg` gives `example : List(Example.Part)` (replaces `examples`), `docs` (https with a host only) and `modules : List({ name, url })` (replaces `module_names`), from the file of the shown version |
| S-86 | The page has a section "Example" between Overview and Modules, only when `example` is not empty, with a tab. Code in `<pre><code>` with the CopyButton, no highlighting. The stub "No examples yet" is removed. A module with a url is a link. A fact "Docs" links to `docs` |
| S-64 (changed) | The search uses the tags and the description of each package after the join |
| S-87 | `site/lib/Docs.roc` (pure). `probes(homepage, {version, name})`: one probe for each template of `ModuleDocs.derived(homepage)`: layout A `<homepage>{version}/{module}/`, then layout B `<homepage>{module}/`. `page` = the link of the module, `control` = the link of the module `TalonNoSuchModule0`. A template that gives no link (M5) has no probe. `verdict(page, control)`: `Yes` when page = 200 and control = 404 or 410; `Retry` when one failed (no answer, 429, 5xx); else `No` (a redirect is `No`). `after(previous, homepage, checked, now)`: the template of the first `Yes` (`Found` at `now`); else, when a verdict is `Retry`, `previous` when it is `Found` (the old link stays until a check gives `Yes` or `No`) and `Unchecked` otherwise; else `Absent` at `now` (a found link goes away). `due(derived, homepage, now)`: true for `Unchecked`, for `Found`/`Absent` of another homepage, for `Found` 7 days old or older (`recheck_found_ms`), and for `Absent` 24 h old or older (`retry_after_ms`). `template_of(file, derived)`: the file's `module_docs` when `ModuleDocs.check` takes it (the key wins), else the template of `Found`, else none |
| S-88 | Catalogue: `Facts.derived : Docs.Derived` keeps the result for each hash (JSON form; an old text has `Unchecked`). `homes_of(items)`: owner/repo in lower case -> homepage (H1 checked again). `docs_due(data, homes, now)`: for each package in catalogue order, the shown version, with facts, no valid `module_docs`, a homepage for its repository (also for a prefixed package), `due`, and probes of its first exposed module; at most `Docs.run_limit` (10) hashes. `apply_docs(data, results)` stores each result in the facts of its hash |
| S-89 | `Make.pkg`: the module links use `Docs.template_of(file of the shown version, derived of the shown version)`. The homepage is never the "Docs" link (Q730 (2)). A text-only example is shown (X8) |

The cron (thin effect part, `Registry.refresh!`): build, `apply_about`, `apply_files`, then `docs_due(data, homes_of(items), now)`; for each item it sends the 2 HEAD requests of each probe in order (no redirect follow; at most 6 at a time) and stops at the first `Yes`; `Docs.after` gives the result; `apply_docs` stores the results. When `GET /v1/repos` failed there is no homepage, so no check in that run. A HEAD that the platform cannot send is a question for the code agent: a GET with the same rules is acceptable.

## 6. Data flow

```
package.toml --ingest--> artifact_about (+example, +module_docs) --R-AP2--> site cron (Registry.artifacts!, once per hash, S-12)
                                                                                |
GET /v1/repos --apply_about--> meta (GitHub) --apply_files--> meta (joined) --> card, search, light catalogue
                                                              Facts.about ----> page: Example, module links, Docs
GET /v1/repos homepage --homes_of--> docs_due --HEAD x2 per probe--> Docs.after --apply_docs--> Facts.derived --> module links (when no module_docs)
```

## 7. Deploy order

1. Site 322b (it reads `about` when present; with an old Worker nothing changes).
2. Migration 0011 (it also resets `repo_checks.repo_etag`: the next reconcile passes read each repository in full, as the 321 re-scan did), then the Worker with 322a. Migrations 0009 and 0010, the Worker of 320 and 321a, and the 321 re-scan are live since 2026-12-20 and 2026-12-21 (`docs/registry/deploy.md`).

Known edge: the site fetches a hash only once (S-12). A hash fetched before step 2 never gets its `example` and `module_docs`. Today `artifact_about` has 0 rows (only new releases are read), so no value is lost. Recommendation: accept it (new releases get it). Known transient: when GitHub fails, an old joined value stays until GitHub answers.

## 8. Questions

| Id | Question | Recommendation |
| --- | --- | --- |
| Q-322-1 | Module links: (a) template key only, (b) derived from the GitHub homepage, checked by the site cron, (c) both? | Answered (Design Q730 (1)): (c). Rules H1 to H3, S-87 to S-89. Survey (`research/slice-322/docs_layout.out`): 11 packages layout A, 5 layout B, 0 catch-all hosts |
| Q-322-2 | Is the GitHub homepage shown as "Docs"? | Answered (Q730 (2)): no. Tested in `FileChecks.roc` |
| Q-322-3 | An example with text and no code block: allowed? | Answered (Q730 (3)): yes, the page shows the text. X8 changed |
| Q-322-4 | How often is a found link checked again? | Decided by the user (2026-12-21): once a week. A `Found` result is checked again after 7 days (and at once when the homepage changes). A check that gives `No` removes the link; a check that gives `Retry` keeps the old link until a check gives `Yes` or `No`. `Absent` is checked again after 24 h, as before. Tests in `DocsTest.roc` and `DocsCatalogTest.roc` |

## 9. Tests (red)

| File | Level | Rules | Count |
| --- | --- | --- | --- |
| `packages/records/tests/ExampleTest.roc` | W0 (records) | X1 to X9, X8 text-only, Q730 (5) | 52 |
| `packages/records/tests/ModuleDocsTest.roc` | W0 (records) | M1 to M5, H1, S-87 (`derived`), Q730 (6) | 64 |
| `packages/records/tests/AboutHomepageTest.roc` | W0 (records) | H3 | 7 |
| `worker/tests/unit/AboutHomepageTest.roc` | W0 | H1 | 12 |
| `packages/records/tests/AboutFileTest.roc` | W0 (records) | F1 to F4 | 17 |
| `worker/tests/unit/PackageMetaExampleTest.roc` | W0 | K1 to K5, P1, F1, F2 | 28 |
| `sql/tests/cases/schema/s14-artifact-about-example/` | W1 | migration 0011, STRICT, H2 (S3) | 1 case x2 |
| `worker/tests/cases/reconcile/a322-homepage-write`, `about/a322-homepage` (made by `mk-example.mjs`) | W2 | H1, H2, H3 | 2 |
| `worker/tests/cases/ingest/a322-ingest-example`, `a322-ingest-example-limits` (made by `worker/tests/tools/mk-example.mjs`) | W2 | K1 to K4, P1, F1, F2, X8 | 2 |
| `site/tests/unit/FileTest.roc` | site unit | S-82, S-83, S-84, S-64 | 25 |
| `site/tests/unit/DocsTest.roc` | site unit | S-87, Q-322-4 | 40 |
| `site/tests/unit/DocsCatalogTest.roc` | site unit | S-88, Q-322-4 | 15 |
| `site/FileChecks.roc` | site checks | S-83, S-85, S-89 | 19 |

Stubs (`crash "todo"`): `Example.parts/clean`, `ModuleDocs.check/link`, `About.decode_file`, `PackageMeta.read/file_has_any`, `ArchiveRead.file_of`, `Reads.artifact_body_file`, `Catalog.apply_files/file_of`, `ModuleDocs.homepage/derived`, `About.homepage_of` (Worker), `Docs.*`, `Catalog.homes_of/docs_due/apply_docs`. Type-only changes: `Catalog.Facts.about`, `Catalog.Facts.derived`, `About.Item.homepage` (with `homepage ?: Str` in the wire form, and `homepage: Err(None)` in `AboutRoutes.item_of` until the code is done), `Api.Pkg` (`example`, `docs`, `modules`), `Api.Module`, and the literals in `Head.roc`, `Make.roc`, `Catalog.roc`.

Old tests whose expectation changes: Q730 (5) changes one: `ExampleTest.roc` line `[" ```roc", "x", "```", block("y")]` gave `[Text("```roc x ```"), Code("y")]`, now `Err(None)` (the old intent, "a fence after a space is text", is kept with a ```` ```sh ```` line). Before: `sql/tests/cases/schema/s1-tables/expect.tsv` (artifact_about gets 2 columns, repo_about gets `homepage`). Type-only: the `About.Item` literals get `homepage: Err(None)` in `packages/records/tests/AboutTest.roc` (3), `site/tests/unit/CatalogTest.roc` (`about_item`) and `site/tests/unit/FileTest.roc` (1); the `Facts` literals of `FileTest.roc` and `FileChecks.roc` get `derived: Unchecked`. No byte expectation of an old test changes.

S-86 (the page template) has no unit test: e2e of the code agent.
