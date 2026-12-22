# The Talon website

A search page for the packages, platforms and tools in the Talon registry. One Roc Worker renders each page, and the browser takes over the same page.

| Part | Where |
|---|---|
| Pages | `routes/`, with the components (`*.boink`) beside `app.roc` |
| Pure logic | `lib/` (catalogue, search, paths, words), `Make.roc`, `Head.roc`, `Look.roc` |
| Browser | `app.roc`, `Load.roc`, `shell/site.js` |
| Worker | `server.roc`, `Registry.roc`, `Shell.roc` |
| README of a package | `Readme.roc`, `ReadmeHtml.roc` (Worker only, pure), `ReadmeDoc.roc` (the data), `ReadmeView.roc` (the view) |
| Styles | `styles/site.css` (Tailwind) |
| Tests | `tests/unit/`, `checks.roc`, `tests/e2e/` |

Data: only the public registry API (`REGISTRY_URL`). A cron reads it every 5 minutes and writes the catalogue to KV (`CATALOG`) when it changed. One run reads at most 100 new artifacts, so a new site needs some runs before all its packages show.

## README (package page)

The Worker gets `README.md` at the tag of the shown version from `<README_BASE>/<owner>/<repo>/<tag>/README.md` and keeps the result for 24 h in the Cache API (a failure is not kept). Before the parse it puts a marker in the cache: other views wait for at least 500 ms, then show "will load in about a minute", and a marker of 60 s shows "too large" (section 4.6 of the slice). `README_BASE` is a var, default `https://raw.githubusercontent.com`. Rules: S-91 to S-103 in `docs/slices/325-readme.md`.

| Step | Where |
|---|---|
| The GET and the cache | `Registry.readme!` |
| Status, size and the guard before the parse; the URL rules, the HTML allow-list, the budget | `Readme.roc`, `ReadmeHtml.roc` |
| The parser | the package `roc-boink-markdown` (`md`). Only the Worker and the tests import it: no module that `app.roc` reaches may import `md` or `Readme` |
| The page | `{@render ReadmeView.view(doc)}` in `Package.boink` |

The guard is an estimate with measured weights. After an upgrade of Boink or of the compiler, run `cal.mjs` and `worst.mjs` in `research/slice-325/guard/` again.

A change of these rules or of `ReadmeDoc` needs a new `Readme.rules_version` (a part of the cache key).

## Search orders

| Choice | URL value | Order |
|---|---|---|
| Popular (default) | `popular` | Three groups by the quality of the text match (S-81). In each group: the rating (the sum of the likes of all providers, now GitHub stars) high to low, then the match rank, then the main package, then the name order. |
| Relevance | `relevance` (`name` is an old link) | The match rank, then the main package, then the name order. No rating. |
| Newest | `newest` | `published_at` high to low. No rating. |

The name order has no owner and no leading `roc-`. Rules: `lib/Search.roc` (S-20 to S-27, S-80, S-81). The card and the package page show the rating as `128 GitHub stars` (S-79).

## Versions and compatibility (package page)

One block in the right column, under Downloads (`VersionList.boink`). One row for each package version: the version, the date, the Download link, the nightly bars, and at most two stable Roc compilers (S-90, `lib/CompatView.roc`). G is the highest stable compiler with a pass (semver order).

| Results on stable compilers | Shown (old on the left) |
|---|---|
| None | nothing |
| No pass | the highest tested compiler, red |
| A failure above G | G green, then the highest failing compiler, red |
| A failure only below G | the highest failing compiler below G, red, then G green |
| Only passes | G green |

A pass and a failure on the same compiler count as a pass. The full Passed/Failed text is the `title` (tooltip) of the row. Preview with fake stable compilers: `node tests/e2e/fake-stable.mjs 8802`, then `wrangler dev` with `--var REGISTRY_URL:http://localhost:8802`.

## Build

You need these, as environment variables:

| Variable | Value |
|---|---|
| `ROC` | the compiler nightly-2026-12-16-0107675 |
| `BOINK` | the `boink` program 0.0.7 |
| `CFW` | the unpacked bundle of roc-cloudflare-workers 0.0.13 |
| `OPT` | `size` (default) or `dev` (faster build) |
| `CAP` | optional: a command that caps the memory of each step. It must accept absolute paths |

```
npm ci
npm run build
```

Set the variables also for `npm run check`.

`app.roc` and `server.roc` pin the compiler in their headers (`roc:`). Use the same nightly as `ROC`. Else `roc` gives a warning, and the Worker build stops. The boink 0.0.7 platform pins the same nightly, so the client build gives no version warning. Check the exit code of `roc` for other warnings (see `build.sh`).

## Test

```
npm run check                  # the unit tests
node tests/e2e/fake-readme.mjs 8805                          # in one terminal: the README host of the tests
npm run dev -- --var README_BASE:http://127.0.0.1:8805       # in another: http://localhost:8799
TMPDIR=$PWD/.tmp npm test      # in a third: needs google-chrome
TMPDIR=$PWD/.tmp npm run shots
```

`npm test` needs data. On an empty local KV, the first page builds a part of the catalogue. Open `http://localhost:8799/__scheduled?cron=*/5+*+*+*+*` until the log says `left: 0`.

The sections `repo_text`, `app_bare` and `readme` need fake servers: see the top of `tests/e2e/fake-registry.mjs` and `tests/e2e/fake-readme.mjs`. The section `compat_cache` needs the fake registry of `tests/e2e/fake-compat.mjs` and a new `--persist-to` directory: see the top of that file. The section `readme_marker` also needs a test build with no guard: see `tests/e2e/test-build.mjs`.

## Deploy (staging)

1. One time: `wrangler kv namespace create CATALOG`. Put the id in `wrangler.toml`.
2. `npm run build`, then the tests.
3. `npm run deploy`. The Worker is `talon-site-staging` on workers.dev. It has no route and no custom domain.

For production, see `docs/site-production.md`: the block `[env.production]` of `wrangler.toml` (`INDEXABLE = "yes"`, its own KV namespace, the route `roc-talon.org/*`) and `npm run deploy:production`. `roc-talon.org/install.sh*` and `install.ps1*` stay with the Worker `talon-install`.
