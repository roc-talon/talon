# Slice 314c3: the website shows an app in a bare file

Status: done (tests and texts approved by the user, 2026-12-20).md section 7, step 3). Part c3 of slice 314c (`314c-app-name.md`, section 10). The registry part (c1) is done and live since 2026-12-20. Part c2 (`tln`) is separate.

Words: a **bare** app is an app whose release file is `<hash>.tar.zst` (no file prefix). Its **derived** group ends with the derived prefix (`.../{v}/joy-`). The registry gives it in the answer member `apps`, never in `releases` (314c1 N9, N10).

## 1. Scope

| In this slice | Not in this slice |
| --- | --- |
| The Worker reads `apps` and shows a bare app as a tool, wherever it shows a tool with a file prefix | `tln` (c2) |
| The author text of `/about` (section 6) | The deploy of the site |
| | The live `POST` of the app of Joy (314c Q5) |

The registry has no bare app row today (checked 2026-12-20, `GET /v1/releases?after=0`: no `apps` member). So the site shows no change after the code of this slice, until the first such row exists.

## 2. What is already right, and what is not

The catalogue names a package from the `group` of a row (S-1, S-2: `Catalog.name_of`, `Catalog.shown_of_prefix`). A row of `apps` has the group `github.com/niclas-ahden/joy/releases/download/{v}/joy-`. So the site already gives it the name `niclas-ahden/joy/joy`, the kind from its artifact, and the words of a tool. **No new naming code is needed.** Only one place does not read `apps`: the loop that reads the pages of `GET /v1/releases`. It reads `page.releases` and pages by the largest `log_index` of `releases` only.

| Fact | State |
| --- | --- |
| `Index.Page` of `packages/records` has `apps` (314c1) | Read in the code |
| `Registry.releases!` (`site/Registry.roc:45-62`) uses `page.releases` and `page.repos` only | Read in the code. This is the one gap |
| The site needs no `DerivedName.prefix`: the registry gives the derived group | Reused from the data, not copied |
| `Catalog.shown_of_prefix` is a copy of `Ident.shown` (comment in `Catalog.roc`). `DerivedName.shown` of `packages/records` is the same rule, and the site already imports `records` | Question Q2 |

## 3. Rules

| Id | Rule |
| --- | --- |
| S-74 | `Catalog.page_rows(page)`: the rows of a page of `GET /v1/releases?after=` are `releases` and `apps` together, each row once. The order is not part of the rule. A page with no `apps` gives its `releases` as they are |
| S-75 | `Catalog.page_after(page, after)`: the next `after` is the largest `log_index` of `releases` and `apps` together, and never less than `after` (314c1 N11). A page whose last row is in `apps` moves the `after` |
| S-76 | A repository with a platform (or a package) and a bare app has 2 packages, `owner/repo` and `owner/repo/<shown>`, and they are siblings. A repository with only a bare app has one package, `owner/repo/<shown>`. A yanked row of `apps` is a yanked version (S-10) and a package with only such rows is Gone (S-6) |
| S-55 (old) | The install line of a tool is `tln tool install <name>` with the name as shown. For a bare app this is the full name `owner/repo/<shown>`. The site does not show `owner/repo` |
| S-77 | The text of `/about` (section 6) |

S-74 to S-77 are proposals for the review. The ids S-74 and up are free in the tree (S-70 to S-73 are `Facet`).

## 4. Every place that shows a tool, and the registry answer that it reads

| # | Place | Reads | Has `apps`? | Today with a bare app | Change |
| --- | --- | --- | --- | --- | --- |
| P1 | The cron: the list of releases (`Registry.releases!`) | `GET /v1/releases?after=` (R-AP14) | **Yes** | The app is not read. A page that ends in `apps` can stop the loop early | **Yes:** S-74, S-75 |
| P2 | The cron: the facts of a hash (`Registry.artifacts!`) | `GET /v1/artifacts/{hash}` (R-AP2) | Yes, ignored | Reads `d.artifact` only. The facts of a hash come by hash, so they are right | None |
| P3 | The cron: the text of a repository (`Registry.about!`) | `GET /v1/repos` (R-AP84) | No (repositories, not releases) | The app takes the text of its repository by `owner/repo` (S-61) | None |
| P4 | The list of download URLs (`Registry.urls_of`, KV `urls`) | The rows of P1 | Through P1 | The key is the name from the group, the value is the real URL | None (it gets the rows of P1) |
| P5 | The catalogue (`Catalog.build`, `item_of`, `missing_hashes`) | The rows of P1 | Through P1 | S-1, S-2 give the name from the group | None. Tests: guards that pass with the rows of P1 |
| P6 | The package page, the install line (`Make.pkg`, `Words.install_command`) | The catalogue | Through P5 | `tln tool install owner/repo/joy` | None |
| P7 | The package page, the siblings, the header line | The catalogue | Through P5 | A pair lists each other. An app has no header line | None |
| P8 | The package page, the results of the bot (`Registry.compat!`) | `GET /v1/artifacts/{hash}/compat` (R-AP4) | No (by hash) | A 404 gives no rows (as for any tool) | None |
| P9 | The cards of the home page and of the search (`Make.card`, `Make.home`, `Make.found`) | The catalogue | Through P5 | The fact is `Tool`. The filter Tools finds it | None |
| P10 | The counts (`Search.run` `counts.tools`, the home page, the filter chips) | The catalogue | Through P5 | The app is counted as a tool | None |
| P11 | The sitemap, the head texts, the mark (`Facet`) | The catalogue | Through P5 | As for any tool | None |
| P12 | The page of `owner/repo` for a repository with only a bare app | The catalogue | Through P5 | 404 (no such package) | Question Q1 |
| P13 | The author text (`site/routes/about/Page.boink`) | None | No | Says nothing about two files | Section 6 |

## 5. Case table

| # | Case | Rows | Expected |
| --- | --- | --- | --- |
| C1 | Platform and app | `releases`: platform. `apps`: app | 2 packages `o/joy` (Platform) and `o/joy/joy` (App), siblings. Install of the app `tln tool install o/joy/joy`. The count: 1 platform, 1 tool |
| C2 | App only | `releases` empty. `apps`: app | 1 package `o/joy/joy`. `find "o/joy"` is `NotFound`. The count: 1 tool. The hash of the app is in `missing_hashes` |
| C3 | Yanked app | `apps`: one yanked row | A package with `newest` = `Gone`. Not in the search. `find` gives it |
| C3b | Yanked app and a newer app | `apps`: 0.35.0 yanked, 0.36.0 | The newest is 0.36.0. The states are `[Ok, Yanked]` |
| C4 | No `apps` (as today) | `apps` empty | `page_rows` is `releases`. The catalogue equals the catalogue of today (`Fx.built`) |
| C5 | A page that ends in `apps` | `releases` up to 50, `apps` up to 60 | `page_after` is 60 |
| C5b | A page with only `apps` | `releases` empty | `page_after` moves (11 after 5) |
| C5c | No row, or rows below `after` | | The `after` stays |
| C6 | Repository `roc-x` / `Roc-X` | `apps`: group `.../{v}/x-` | The name `Acme/Roc-X/x` (the letter case of the URL is kept) |
| C7 | The text of `shown_of_prefix` | 9 prefixes | Equal to `DerivedName.shown` (guard for Q2) |

## 6. The author text

Where: `site/routes/about/Page.boink`, the section `#publish` ("Publish your package"). The task named "line 24" and "Make your package discoverable". Line 24 is step 2 of `#publish`. The heading "Make your package discoverable" is in `site/routes/Page.boink:41` (the home page).

Check of the old text:

| Point | Result |
| --- | --- |
| A rule about file prefixes | None in the text of either place. Nothing to remove |
| "Bundle the package" | Wrong for an app or a platform |
| "Attach the `.tar.zst` file" (one file) | Does not say that a release can have a package or platform file and an app file |
| The name of the app | Not said |

Old and new, in full (the other steps and the code of the page do not change; the section keeps 3 steps and the link to the action):

Step 1, old:

> Bundle the package with `roc bundle`. Keep the file name that it gives: it is the hash of the content.

Step 1, new:

> Bundle your package, platform or app with `roc bundle`. Keep the file name that it gives: it is the hash of the content.

Step 2, old:

> Attach the `.tar.zst` file to a release in a public GitHub repository. The tag is the version, such as `1.0.0`. The [release-package](https://github.com/roc-lang/release-package) action can make the release for you in GitHub Actions.

Step 2, new:

> Attach the `.tar.zst` file to a release in a public GitHub repository. The tag is the version, such as `1.0.0`. One release can have one package or platform file and one app file. Talon names the app from the repository: the app in `you/joy` is `you/joy/joy`. The [release-package](https://github.com/roc-lang/release-package) action can make the release for you in GitHub Actions.

Step 3 and the home page section "Make your package discoverable": no change (Q4).

## 7. Tests (red)

| Layer | File | Cases | Rules |
| --- | --- | --- | --- |
| Unit (`roc test tests/unit/w0.roc`) | `site/tests/unit/CatalogTest.roc` (new part at the end) | C1 to C7: 31 expects. 30 call `page_rows` or `page_after` and are red; 1 guard (C7) is green | S-74 to S-76 |
| Roc checks (`roc test checks.roc`) | `site/AppBareChecks.roc` (new, imported in `site/checks.roc`) | The install line, the page, the siblings, the home counts, the search with the filters, an answer with no `apps`, no header line. 20 expects, all red | S-55, S-56, S-59, S-74 to S-76 |
| e2e, no registry | `site/tests/e2e/e2e.mjs` case `about_text` | The 5 texts of section 6 and the 3 steps | S-77 |
| e2e, fake registry | `site/tests/e2e/e2e.mjs` case `app_bare`, `site/tests/e2e/fake-registry.mjs` (`APPS=1`) | The pair, the app alone, the yanked app, the search with the filter Tools, the install line in the browser, the home count | S-74 to S-76 |
| Fixtures | `site/tests/unit/RealRows.roc`, `site/tests/tools/gen_fixtures.py` | Field `kind: Err(None)` added to a row (see section 9) | |

Stubs: `Catalog.page_rows` and `Catalog.page_after` in `site/lib/Catalog.roc` give `crash "todo"`. The code agent writes them, and `Registry.releases!` uses them.

## 8. Questions

| # | Question | Recommendation |
| --- | --- | --- |
| Q1 | The page `/packages/owner/repo` of a repository with only a bare app is 404 (the package is `owner/repo/joy`). Should it show the app, or go to it? (Design: not said. `tln tool install owner/repo` works, 314b K9, so a reader can type it.) | No change. 404 is what the site does today for a repository with only prefixed tools. A redirect depends on the siblings, and the design has no rule for it. Test case left out |
| Q2 | Replace `Catalog.shown_of_prefix` (a copy of `Ident.shown`) by `DerivedName.shown` of `packages/records`? The site already imports `records` | Yes, in the code step: one rule for the registry, `tln` and the site (the task says to reuse). The guard test C7 stays green. Not required for the tests |
| Q3 | The install line of a bare app: `tln tool install owner/repo/joy` (like a prefixed tool) or `tln tool install owner/repo`? | The full name. It is the name that the site shows, and it is the same for a prefixed tool (S-55). `tln` of v0.0.5 cannot install the app by this name (314c section 3), so the site must be deployed after the `tln` release that has c2. No code change for this |
| Q4 | The home page section "Make your package discoverable" says "Talon lists it after the first `tln add you/your-package`". Is that wrong for a release that has only an app? | No change. The section is for packages, and the registry indexes a release by itself (the text of the page says so). The about text (section 6) has the app |
| Q5 | The same hash can be in `releases` and in `apps`? | Not possible by 314c1 N6 (one hash gives one row for the kind that the header says). No test. If it can happen, `Catalog.build` would show two packages for one hash |

## 9. Results of the test step

Compiler: `roc` 0.1.0 (the one in `.work/nightlies/0.1.0`), not the nightly that `site/README.md` names (nightly-2026-12-18-7727458, not installed here). Each run was in `systemd-run` with `MemoryMax=16G`.

| Run | Before | After the tests |
| --- | --- | --- |
| `roc test tests/unit/w0.roc` | **72 compiler errors at HEAD**: `RealRows.row` had no field `kind` (a finding: the site tests did not compile since slice 314b added `Release.Row.kind`). With the fixture fix: 407 pass | 439 expects: 408 pass (407 old + 1 guard), 31 fail. All 31 fail with the message `todo` |
| `roc test checks.roc` | 82 pass | 102 expects: 82 pass, 20 fail. All 20 fail with `todo` |
| Same tests, with a trial code (`page_rows` = `releases ++ apps`, `page_after` = the largest index) put in `Catalog.roc` and then removed | | 439 of 439 pass, and 102 of 102 pass: the tests agree with a right code |
| `node --check` of `e2e.mjs` and `fake-registry.mjs`; the fake registry was started on a free port and its answers for `after` 0, 899999, 900001, 900002, 900005 and one artifact were read | | The pages are as in the fake registry text of section 5 |
| e2e cases `about_text` and `app_bare` | | **Not run** (see section 10) |

## 10. Not verified

| Item | Why |
| --- | --- |
| The e2e cases `about_text` and `app_bare` | They need the build of the Worker (`ROC` nightly-2026-12-18-7727458, `BOINK` 0.0.5, `CFW` 0.0.13) and Chrome. These are not in this worktree. `about_text` is red by the text of the template (the 3 new sentences are not in `Page.boink`). `app_bare` is red because the Worker of today does not read `apps` |
| The Json form of `install` and `siblings` in `/api/packages/...` | The e2e case reads them with a loose test (`JSON.stringify(...).includes`). The code agent can tighten it |
| The unit tests and the checks with the nightly compiler of the site | Only 0.1.0 was available |
| The code of `Registry.releases!` | It uses `pf` and cannot run in a unit test. Its logic is in `page_rows` and `page_after`, which the tests cover |
| The live site and the live registry | Only 2 GET requests to the registry (a page of releases and one artifact), to read the answer form |

## 11. Places to change (code step)

| File | Change |
| --- | --- |
| `site/lib/Catalog.roc` | Write `page_rows` and `page_after` (stubs now). Optional (Q2): `shown_of_prefix` calls `DerivedName.shown` |
| `site/Registry.roc` | `releases!`: `$releases = $releases.concat(Catalog.page_rows(page))`, `next = Catalog.page_after(page, $after)`. Keep the end of the loop `next == $after` |
| `site/routes/about/Page.boink` | The two steps of section 6 |
| `site/README.md` | No change |
