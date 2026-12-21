# Site production: roc-talon.org

Status: prepared 2026-12-21 (slice 326). Done on 2026-12-21: production KV `f97ae6478d7b4f42bb46e619fe1c3d78`; `talon-install` narrowed (version `0d638cfa-486b-4b6d-a9a4-c48b4aa5cc4f`); `talon-site` on `roc-talon.org/*` (version `4c09a506-57f0-4658-b5da-ce9d8e9ff468`). All checks of section 3 passed; e2e on production 205 ok, 2 expected failures (`404 /packages/%zz/x` and the staging robots check). Before the switch `/` gave 302 to GitHub. Write text in ASD-STE100.

## 1. Rules

| Rule | Text |
| --- | --- |
| S-105 | `/robots.txt`. `INDEXABLE=yes`: `User-agent: *`, `Disallow: /api/`, `Sitemap: <SITE_URL>/sitemap.xml`. Other: `Disallow: /`, and each answer has `X-Robots-Tag: noindex`. |
| S-106 | `/sitemap.xml`: `application/xml`. The home page, `/about` and each listed package page (not withdrawn, not moved) with an absolute URL from `SITE_URL`. `<lastmod>` is the publish date of the shown version, and is left out when it is unknown. At most 50,000 URLs. All text is escaped. |
| S-107 | `/llms.txt` (llmstxt.org): `# Talon`, a blockquote, and the sections Install, Docs, Registry with links. |
| S-108 | A request with `http:` to the host of `SITE_URL` gets 301 (not 308: Windows PowerShell 5.1 does not follow 308) to the same URL with `https:`. Path and query stay. Other hosts (localhost, workers.dev) are not changed. |
| S-109 | `/favicon.ico` is a file of the site (status 200, an image). |
| S-110 | `wrangler.toml` has `[env.production]`: Worker `talon-site`, `workers_dev = false`, `SITE_URL`, `INDEXABLE = "yes"`, its own KV `CATALOG`, the same crons, the route `roc-talon.org/*`. |

Each page already has `<link rel="canonical">` (from `SITE_URL`), a meta description and the Open Graph tags (`Head.tags`). A page that is not indexed (a search result, 404) has `<meta name="robots" content="noindex">` and no canonical.

## 2. Facts

| Fact | Text |
| --- | --- |
| Routes | The two Workers must not have the same pattern: Wrangler refuses a second `roc-talon.org/*`. Cloudflare uses the most specific route. |
| Environments | `wrangler deploy --env production` uses `[env.production]`. Wrangler does not copy `vars` or bindings from the top level, so the block has its own copy. `.roc-cfw/cli.mjs sync` (run by `build.sh`) does not change `wrangler.toml` and does not drop `[env.*]`. It prints a note that it checks only the top level, so check `[env.production]` by hand. |
| Build | `npm run deploy` is the staging deploy (`talon-site-staging`, top level). `npm run deploy:production` is `wrangler deploy --env production`. It stops while the KV id is `TODO-production-kv-id`. |
| Same build | Staging and production use the same `app.wasm` and `dist/`. Only the vars and the KV differ. |

## 3. Order of the steps

Safe order: narrow `talon-install` first, then add `talon-site`.

| Order | Window | Result for `install.sh` |
| --- | --- | --- |
| A: narrow `talon-install`, then deploy `talon-site` (use this) | After step 3, `roc-talon.org/` and other paths have no Worker for a short time (origin answers, as before 2026-12-03). The two scripts always match a route. | Never breaks |
| B: deploy `talon-site` first | Wrangler refuses `roc-talon.org/*` while `talon-install` has it. If you delete the route of `talon-install` first, the scripts have no route until step 3 | Can break |

| # | Step | Command | Check |
| --- | --- | --- | --- |
| 1 | Build and check the site | `cd site; . <env>; OPT=size ./build.sh all; npm run check` | exit 0 (checks.roc exits 2 with the known AppBareChecks warning) |
| 2 | Create the production KV | `cd site; npx wrangler kv namespace create CATALOG --env production` | prints an id. Put it in `[[env.production.kv_namespaces]]` in place of `TODO-production-kv-id`. |
| 3 | Narrow `talon-install` | `wrangler deploy --config install-site/wrangler.toml`. Then list the routes of the zone (dashboard, Workers Routes, or `GET /zones/<zone id>/workers/routes`). Delete the old route `roc-talon.org/*` of `talon-install` if it remains. | See check 3 below. |
| 4 | Deploy `talon-site` with the route | `cd site; npm run deploy:production` | See check 4 below. |
| 5 | Fill the catalogue | The cron runs each 5 minutes and loads a part each time. Wait until `/sitemap.xml` has the package pages (the answer is 503 before the first load). | `curl -s https://roc-talon.org/sitemap.xml \| grep -c '<url>'` is more than 50 |
| 6 | Staging stays | `cd site; npm run deploy` | `curl -sI https://talon-site-staging.<account>.workers.dev/robots.txt` and `/` have `x-robots-tag: noindex` |

Checks (`curl -sI` shows the status and headers):

| Check | After step | Expected |
| --- | --- | --- |
| `curl -sI https://roc-talon.org/install.sh` | 3 and 4 | 302, `location: https://github.com/roc-talon/talon/releases/latest/download/install.sh` |
| `curl -sI https://roc-talon.org/install.ps1` | 3 and 4 | 302, location ends with `/install.ps1` |
| `curl -sI http://roc-talon.org/install.sh` | 3 and 4 | 301, `location: https://roc-talon.org/install.sh` (from `talon-install`) |
| `curl -sI https://www.roc-talon.org/x` | 3 and 4 | 301, `location: https://roc-talon.org/x` |
| `curl -sI https://roc-talon.org/` | 4 | 200, `content-type: text/html`, no `x-robots-tag` |
| `curl -sI http://roc-talon.org/about?x=1` | 4 | 301, `location: https://roc-talon.org/about?x=1` |
| `curl -s https://roc-talon.org/robots.txt` | 4 | `User-agent: *`, `Disallow: /api/`, `Sitemap: https://roc-talon.org/sitemap.xml` |
| `curl -sI https://roc-talon.org/sitemap.xml` | 4 | 200 (503 until the cron has loaded), `content-type: application/xml` |
| `curl -s https://roc-talon.org/llms.txt` | 4 | first line `# Talon`, `content-type: text/plain` |
| `curl -sI https://roc-talon.org/favicon.ico` | 4 | 200, `image/` |
| `node site/tests/e2e/e2e.mjs https://roc-talon.org` | 5 | The robots check for staging (`Disallow: /`) fails by design on production. Read the other results. |

Between step 3 and step 4 a request to `https://roc-talon.org/` gets the answer of the origin (525), as before 2026-12-03. Wait 1 to 2 minutes after each deploy: new routes can give 525 or 1042 for a short time.

## 4. Rollback

| Problem | Command |
| --- | --- |
| The site is wrong, the scripts are fine | Delete the route `roc-talon.org/*` of `talon-site` (dashboard, zone `roc-talon.org`, Workers Routes, or `DELETE /zones/<zone id>/workers/routes/<route id>`). Then the apex has no Worker for non-script paths. To get the old 404 and 302 for `/` back, restore the old route: in `install-site/wrangler.toml` set the route `roc-talon.org/*` again and `wrangler deploy --config install-site/wrangler.toml`. |
| Remove the Worker | After the route is deleted: `cd site; npx wrangler delete --env production` (the Worker `talon-site`). Delete the production KV: `npx wrangler kv namespace delete --namespace-id <id>`. |
| The old version of the site | `cd site; npx wrangler rollback --env production` (the version before) |
| `install.sh` does not answer | `curl -sI https://roc-talon.org/install.sh`. If it is not 302, check that the routes `roc-talon.org/install.sh*` and `install.ps1*` exist and point to `talon-install`. Add them again with `wrangler deploy --config install-site/wrangler.toml`. |

Do the route deletion before the Worker deletion: a route to a missing Worker gives errors.

## 5. Things that Talon does not decide

- The production KV id (the lead creates it).
- Whether staging keeps the name `talon-site-staging` (yes in this file).
