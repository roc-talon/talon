# The Talon website

A search page for the packages, platforms and tools in the Talon registry. One Roc Worker renders each page, and the browser takes over the same page.

| Part | Where |
|---|---|
| Pages | `routes/`, with the components (`*.boink`) beside `app.roc` |
| Pure logic | `lib/` (catalogue, search, paths, words), `Make.roc`, `Head.roc`, `Look.roc` |
| Browser | `app.roc`, `Load.roc`, `shell/site.js` |
| Worker | `server.roc`, `Registry.roc`, `Shell.roc` |
| Styles | `styles/site.css` (Tailwind) |
| Tests | `tests/unit/`, `checks.roc`, `tests/e2e/` |

Data: only the public registry API (`REGISTRY_URL`). A cron reads it every 5 minutes and writes the catalogue to KV (`CATALOG`) when it changed. One run reads at most 100 new artifacts, so a new site needs some runs before all its packages show.

## Build

You need these, as environment variables:

| Variable | Value |
|---|---|
| `ROC` | the compiler nightly-2026-12-18-7727458 |
| `BOINK` | the `boink` program 0.0.5 |
| `CFW` | the unpacked bundle of roc-cloudflare-workers 0.0.13 |
| `OPT` | `size` (default) or `dev` (faster build) |
| `CAP` | optional: a command that caps the memory of each step. It must accept absolute paths |

```
npm ci
npm run build
```

Set the variables also for `npm run check`.

The build gives warnings, and `build.sh` accepts them (`roc` exits with 2): boink 0.0.5 pins nightly-2026-12-16-0107675, and the code that it writes for a template has an unused variable and a constant condition. The platform gives no warnings.

## Test

```
npm run check                  # the unit tests
npm run dev                    # in one terminal: http://localhost:8799
TMPDIR=$PWD/.tmp npm test      # in another: needs google-chrome
TMPDIR=$PWD/.tmp npm run shots
```

`npm test` needs data. On an empty local KV, the first page builds a part of the catalogue. Open `http://localhost:8799/__scheduled?cron=*/5+*+*+*+*` until the log says `left: 0`.

## Deploy (staging)

1. One time: `wrangler kv namespace create CATALOG`. Put the id in `wrangler.toml`.
2. `npm run build`, then the tests.
3. `npm run deploy`. The Worker is `talon-site-staging` on workers.dev. It has no route and no custom domain.

For production, set `INDEXABLE` to `"yes"` and give the Worker its domain. Now `roc-talon.org` belongs to the Worker `talon-install`, which serves `install.sh` and `install.ps1`: the home page shows these URLs, so they must continue to work.
