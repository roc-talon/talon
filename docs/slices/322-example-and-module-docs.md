# Slice 322: the key `example`, the module doc links, and the website part of slice 320

Status: red tests approved by the user (2026-12-21); tests for Q730 (1) and (3) to add. Not deployed. Design Q730. Sources: Design Q728, Registry 7.4 (R-MD1 to R-MD8), R-AP2, R-AP84, slices 320 and 321.

User request (2026-12-21): "Add the `example` field — a combination of text and ```` ```roc ... ``` ```` blocks — that is also rendered by the website (on the package's page, between Overview and Modules, if present). If there is a clean way to derive this and the package has docs in the form `https://<docs origin>/basic-cli/0.29.0/Random/`, the modules on the package's page become links to the respective docs page."

## 1. Scope and split

| Part | What | Where |
| --- | --- | --- |
| 322a (registry) | The keys `example` and `module_docs` of `package.toml`: read, clean, store (migration 0011), serve in `about` of R-AP2 | `packages/records/Example.roc`, `ModuleDocs.roc`, `About.roc`; `worker/lib/PackageMeta.roc`, `ArchiveRead.roc`, `Reads.roc`, `IngestRoutes.roc`, `ReadRoutes.roc`; `sql/0011_artifact_about_example.sql` |
| 322b (website) | The website part of slice 320 (the join of R-MD1, the search of R-MD8) and the page: Example section, module links, Docs link | `site/lib/Catalog.roc`, `Make.roc`, `Api.roc`, the page template, the cron |

Out of scope: code highlighting, links derived from the GitHub homepage (Q-322-1, not tested), README, a backfill of old releases, a deploy.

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
| X8 | Blank lines at the start and end of a block are dropped; an empty block is dropped. Limits: clean text at most 4096 bytes, at most 8 blocks, at most 24 parts. No part: absent. No line-length limit |
| X9 | The clean text is the parts joined with `\n\n`, each block written as ```` ```roc\n…\n``` ````. `parts(clean(t)) == parts(t)` |
| X10 | Never HTML. The page escapes all text |

## 3. Rules of the module docs template (records `ModuleDocs`, proposals)

| Id | Rule |
| --- | --- |
| M1 | Starts with `https://` (lower case), has a host, at most 500 bytes, no space or control character |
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

Storage: `sql/0011_artifact_about_example.sql` adds `example TEXT` and `module_docs TEXT` (NULL allowed) to `artifact_about`. `Reads.AboutRow` grows to 6 fields (limit 10). The insert has 7 parameters, `WHERE NOT EXISTS` as before. `PackageMeta.File = { fields, example, module_docs }`; `PackageMeta.of_bytes` stays as it is.

## 5. Website rules (322b)

| Id | Rule |
| --- | --- |
| S-82 | `Catalog.Facts.about : About.File` keeps the file of each fetched hash. It goes through the catalogue JSON. An old catalogue text has `no_file` |
| S-83 | `Catalog.apply_files(data, files)` stores the about of each hash, then joins into `meta`, field by field: the file of the shown version first, then the GitHub value. `tags = []` is no value (Q728 (2)). readme and ratings do not change. Cron order: build, `apply_about`, `apply_files` |
| S-84 | `Catalog.file_of(p)` is the file of the version that the page shows (R-MD4: not a yanked newer one) |
| S-85 | `Make.pkg` gives `example : List(Example.Part)` (replaces `examples`), `docs` (https with a host only) and `modules : List({ name, url })` (replaces `module_names`), from the file of the shown version |
| S-86 | The page has a section "Example" between Overview and Modules, only when `example` is not empty, with a tab. Code in `<pre><code>` with the CopyButton, no highlighting. The stub "No examples yet" is removed. A module with a url is a link. A fact "Docs" links to `docs` |
| S-64 (changed) | The search uses the tags and the description of each package after the join |

## 6. Data flow

```
package.toml --ingest--> artifact_about (+example, +module_docs) --R-AP2--> site cron (Registry.artifacts!, once per hash, S-12)
                                                                                |
GET /v1/repos --apply_about--> meta (GitHub) --apply_files--> meta (joined) --> card, search, light catalogue
                                                              Facts.about ----> page: Example, module links, Docs
```

## 7. Deploy order

1. Site 322b (it reads `about` when present; with an old Worker nothing changes).
2. Migration 0011, then the Worker with 322a. Migrations 0009 and 0010, the Worker of 320 and 321a, and the 321 re-scan are live since 2026-12-20 and 2026-12-21 (`docs/registry/deploy.md`).

Known edge: the site fetches a hash only once (S-12). A hash fetched before step 2 never gets its `example` and `module_docs`. Today `artifact_about` has 0 rows (only new releases are read), so no value is lost. Recommendation: accept it (new releases get it). Known transient: when GitHub fails, an old joined value stays until GitHub answers.

## 8. Questions

| Id | Question | Recommendation |
| --- | --- | --- |
| Q-322-1 | Module links: (a) template key only, (b) derived from the GitHub homepage, checked by the site cron, (c) both? | (c). The key wins. Else the cron tries `<homepage><version>/<Module>/` then `<homepage><Module>/`: HEAD of the first module page must be 200, a control page must not be 200; cache per hash, retry a negative after 24 h. Needs `repo_about.homepage` (migration) and an R-AP84 member. Survey (`research/slice-322/docs_layout.out`): 11 packages layout A, 5 layout B, 0 catch-all hosts. Only (b) gives basic-cli links before its next release. Tests wait for the answer |
| Q-322-2 | Is the GitHub homepage shown as "Docs"? | No, only used for (b) |
| Q-322-3 | An example with text and no code block: allowed? | Absent. Not tested |

## 9. Tests (red)

| File | Level | Rules | Count |
| --- | --- | --- | --- |
| `packages/records/tests/ExampleTest.roc` | W0 (records) | X1 to X9 | 34 |
| `packages/records/tests/ModuleDocsTest.roc` | W0 (records) | M1 to M5 | 33 |
| `packages/records/tests/AboutFileTest.roc` | W0 (records) | F1 to F4 | 17 |
| `worker/tests/unit/PackageMetaExampleTest.roc` | W0 | K1 to K5, P1, F1, F2 | 28 |
| `sql/tests/cases/schema/s14-artifact-about-example/` | W1 | migration 0011, STRICT | 1 case x2 |
| `worker/tests/cases/ingest/a322-ingest-example`, `a322-ingest-example-limits` (made by `worker/tests/tools/mk-example.mjs`) | W2 | K1 to K4, P1, F1, F2, X8 | 2 |
| `site/tests/unit/FileTest.roc` | site unit | S-82, S-83, S-84, S-64 | 25 |
| `site/FileChecks.roc` | site checks | S-83, S-85 | 14 |

Stubs (`crash "todo"`): `Example.parts/clean`, `ModuleDocs.check/link`, `About.decode_file`, `PackageMeta.read/file_has_any`, `ArchiveRead.file_of`, `Reads.artifact_body_file`, `Catalog.apply_files/file_of`. Type-only changes: `Catalog.Facts.about`, `Api.Pkg` (`example`, `docs`, `modules`), `Api.Module`, and the literals in `Head.roc`, `Make.roc`, `Catalog.roc`.

Old test whose expectation changes: `sql/tests/cases/schema/s1-tables/expect.tsv` (artifact_about gets 2 columns). No other.

S-86 (the page template) has no unit test: e2e of the code agent.
