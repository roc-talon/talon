# Install site: `curl -fsSL https://roc-talon.org/install.sh | sh`

Change 2026-12-03 (Q674): the Worker answers 301 (not 308) for http, because Windows PowerShell 5.1 does not follow 308. The Worker serves the whole host with the routes `roc-talon.org/*` and `www.roc-talon.org/*`: see R-IS9 and 1.3. The text below that says 308, or says that the routes are the two exact paths, is the state of 2026-12-02. The code copy of `worker.js` and the `wrangler.toml` copy in this file are updated by the code agent.

Status (2026-12-02): the Worker and the 2 routes are deployed, approved by the user. G1 to G3 are done in `install/install.sh`. The temporary Worker `talon-install-tmp` is deleted. G4 is open and wider than macOS: in stock Ubuntu `bash -lc` and in Alpine `sh -lc` also do not see `tln` (non-interactive login shells, observed in containers). Ids: Q646, G-C276, slice 266. Rules: R-IS9 to R-IS13.

Goal: one short line in the README that installs `tln` on Linux and macOS, with no duplicates. Source of facts: `install/install.sh`, `cli/lib/SetupFlow.roc`, `cli/lib/Setup.roc`, `cli/lib/Roots.roc`, DESIGN-CLI.md 6.5 and 6.7, the Cloudflare route docs (read 2026-12-01).

"Read" means: I read the code. "Ran" means: I ran it with `HOME=<repo>/.tmp/inst/home`, `env -i`, the real release v0.0.1, in a capped scope.

## 1. Hosting

### 1.1 Facts of the zone (measured today with `curl`)

| Request | Answer | Meaning |
| --- | --- | --- |
| `https://roc-talon.org/install.sh` | 525 | A proxied record with an origin that has no TLS. |
| `http://roc-talon.org/` | 200, `X-Service: pixie-default`, a parked-domain page | The origin answers on port 80. It is a parking service, not a Talon website. |
| `http://roc-talon.org/install.sh` | 307 to `http://roc-talon.org/` | The origin sends each path to `/`. **Today** `curl -fsSL roc-talon.org/install.sh \| sh` gives the parked HTML page (status 200) to `sh`. `-f` does not stop it. |
| `http://www.roc-talon.org/` | 301 to `http://roc-talon.org` | `www` has the same origin. |
| Route docs | A pattern with no scheme matches `http://` and `https://`. A pattern cannot have a query string. A pattern without a trailing `*` does not match a URL with a query string. Path match is case-sensitive. A request that matches no route goes to the origin. | See 1.3. |

### 1.2 Decision

| Question | Decision | Reason |
| --- | --- | --- |
| Pages or Worker? | A Worker (JS, about 20 lines, no build, no Roc). Name `talon-install`, directory `install-site/`. | There is nothing to host: no file, no HTML. Pages would need a project and a deploy of files for a redirect. A Worker route needs no DNS edit (the token cannot read DNS) and no custom domain, so the parked page stays. |
| Redirect, proxy or copy? | Redirect: 302 to `https://github.com/roc-talon/talon/releases/latest/download/<file>`. | The script is always the script of the newest release (R-IS1). R-S1, R-IS3 and R-SE13 stay as they are. R-IN6 stays: CI uses `<releases>/download/v<version>/install.sh`. A proxy needs the body to pass the Worker (size, errors, one more place that can change the bytes). A copy is a second release process and can be out of step. |
| Which files? | `/install.sh` and `/install.ps1`. | `install.ps1` costs one table entry and the README has both rows. |
| Other paths (`/`, `/foo`) | Changed by Q674 (2026-12-03): the Worker serves the whole host (see 1.3). `/` gives 302 to `https://github.com/roc-talon/talon`. Any other path gives 404. | The parked origin has no TLS: every https path other than the two scripts gave 525. |
| Methods | `GET` and `HEAD` the same. Others: 405 with `Allow: GET, HEAD`, for every host and path (Q674). | |
| `www` | Changed by Q674: routed. `www.roc-talon.org` (http or https, any path) gives 301 to `https://roc-talon.org<path>`, the query dropped. | The same 525 problem on `www`. |
| Cache | `Cache-Control: no-store` on 302 and errors. | A new release must show at once. The Worker costs nothing at this rate. GitHub sends `no-cache` too. |
| Query string | Dropped: the redirect target has none. | |

### 1.3 Route: exact paths or `roc-talon.org/*` (changed by Q674, see the end of this section)

| | `roc-talon.org/install.sh*` and `roc-talon.org/install.ps1*` (recommended) | `roc-talon.org/*` | `roc-talon.org/install.sh` (no `*`) |
| --- | --- | --- | --- |
| The parked page and the future website | Not touched | The Worker takes all of it | Not touched |
| `install.sh?x=1` | Worker (404 for a path other than the 2 names, 302 for the right one) | Worker | No match: goes to the origin, 307 to `/`, parked HTML with status 200 |
| `install.shx` | Worker answers 404 | Worker | Origin |
| http | Matches (no scheme in the pattern). The Worker answers 301 to https (Q674; it was 308). | Same | Same |
| Rollback | Delete 2 routes | Delete 1 route, site is back | Delete 1 route |
| Verdict | Used 2026-12-02, replaced by Q674 | **Use since Q674**, with `www.roc-talon.org/*` | No: a query string reaches the parked page, which is not a script and has status 200 |

Change 2026-12-03 (Q674): the user chose the column `roc-talon.org/*`, with a second route `www.roc-talon.org/*`. Reason: the parked origin has no TLS, so every https path other than the two scripts gave 525. The future website is not blocked in a way that matters: there is none, and the Worker can serve it later. The pattern `*.roc-talon.org/*` is never used: `registry.roc-talon.org` is a custom domain of `talon-registry`. The rows above about the exact paths are the state before Q674.

Change 2026-12-21 (slice 326): the website is the Worker `talon-site` and it takes `roc-talon.org/*`. `talon-install` keeps `roc-talon.org/install.sh*`, `roc-talon.org/install.ps1*` and `www.roc-talon.org/*`. Cloudflare uses the most specific route, so the two scripts stay with `talon-install` and every other path of the apex goes to `talon-site`. The 301 from http to https (not 308) for the other paths is now in `talon-site` (`Head.secure`, rule S-108). The order of the steps is in `docs/site-production.md`. The text above is the state before this change.

No `*.roc-talon.org` pattern, no custom domain (`registry.roc-talon.org` stays a custom domain of `talon-registry`).

Cases that do not match any pattern (`/`, `/install`, `/Install.sh` because paths are case-sensitive) go to the 525 or parked origin. That is how they are today and no script can come from them.

### 1.4 Failure modes: a non-script body must never reach `sh`

| Case | What `curl -fsSL \| sh` does | Safe? |
| --- | --- | --- |
| Worker 5xx, GitHub 404 (a release with no `install.sh`), 525 | `-f` stops (curl exit 22). `sh` gets an empty input and does nothing. | Yes |
| Worker down and the route still set | 5xx, as above | Yes |
| Route missing (rollback) | Parked page with status 200 for http, 525 for https. The https case is safe. For http, `sh` gets HTML and stops at a syntax error. | Yes, as today, but a scheme-less `curl` can hit it: README names `https://` |
| Truncated download (cut by the network) | `curl` ends with exit 18, but the exit code of `curl \| sh` is the one of `sh`. `sh` runs each complete command that it has read. A cut after a complete line runs the lines before it. Example: a cut after line 158 (`mv`) installs `tln` and skips `tln setup`, exit 0. Read, not run. | **Gap G1** (see 2) |
| Redirect to a bad host | `fetch` in `install.sh` uses `--proto '=https,file'` for its own downloads. The first `curl` of the README line is not under that flag. | Use `curl --proto '=https' --tlsv1.2` only in the hard line (README snippet) |
| Plain http first hop | The user can type `curl roc-talon.org/install.sh`: curl starts with http. The Worker answers 301 to https (Q674). A network attacker can change that first answer. This is true for every installer that starts with http (rustup, bun). | README line has `https://`. A scheme-less line is not advertised. HSTS on the zone is a zone setting: Q646 item 5 |

### 1.5 Trust (text for Q646 next to R-SE13)

With a redirect, the script comes from GitHub as before and R-SE13 is unchanged. Who can deploy the Worker `talon-install`, or can change the zone `roc-talon.org` (Worker routes, redirect rules, transform rules, DNS, the account), can change what `curl | sh` runs on a machine that uses the short URL. The sha256 and the attestation do not help: the script is not attested, and a changed script can skip both checks. The long GitHub URL has none of this risk, and the README keeps it. A served copy would add one more place (the copy) and has the same risk. So: the redirect, a Worker with one file, a token with the least rights, and the long URL in the README.

## 2. Avoiding duplicates

Ran: `sh install/install.sh --yes` twice with an empty `HOME`, `SHELL=/bin/bash`, `CI=true`, v0.0.1. Run 1 made the data bin `tln`, 2 hard links in `~/.local/bin` (`tln`, `roc`), one line in `.bashrc`, a completion file. Run 2 said "nothing to do: the entries, the PATH line and the completions are in place". The v0.0.1 binary is older than this checkout, so rows that name code of `HEAD` are "read".

| Case | Current behavior | Gap? | Smallest fix, where |
| --- | --- | --- | --- |
| Re-run, same version | Ran: `install.sh` downloads the 23 MB binary again (`install.sh:138`), runs `--version`, `mv -f` (`:158`). Setup: `Keep`, no change (ran). After the `mv` the data `tln` is a new inode and the bin entries `tln` and `roc` still point to the old inode (ran: link count 1 for the data file, 2 for the old file). The sha256 is equal, so setup keeps them (`Setup.roc:106`, `judge_bin`). 2 copies stay on disk (46 MB), not 3. | **G2**: 20 MB is downloaded again, and the old inode stays | `install.sh`: get `sha256sums.txt` first (`:139` before `:138`), compute `want`, and when `sha256_of "$BIN/tln"` equals it and `tln --version` works, skip the binary download, the check and the `mv`. Still run `tln setup`. Needs a change of the order in `install/test.sh:150-162` (line 1 of the curl log is now `sha256sums.txt`): tests are the test agent's (TW18). |
| Tln already installed by this script, other version | `mv -f` replaces the data file (`:158`). `tln setup` sees the bin entries as stale by the record of R-ST11 and makes them again with no prompt (read: `Setup.roc:101` `Repair`, `SetupFlow.roc:394` `write_entries!`). | No | |
| Another `tln` before or elsewhere on `PATH` (cargo, brew, a copy) | `warn!` (`SetupFlow.roc:297-318`) calls `fx.path_roc!` and `Setup.shadow` (`Setup.roc:125`) and so checks `roc` only. No check for `tln`. In `~/.local/bin` a `tln` that is not Talon's is `Foreign`: a warning, no change (read, R-ST6). On the first install the profile line puts `~/.local/bin` first, so Talon wins in a new shell (read: `Setup.roc:177`). | **G3**, small: with the bin dir already on `PATH` after a foreign `tln`, the user keeps running that `tln` and gets no hint | `install.sh`: before the download, `command -v tln`; when it is outside `$BIN` and `~/.local/bin`, print `note: another tln is at <path>; it may run before the new one`. The `tln`-shadow warning inside setup is a design change: Q646 item 4. |
| `~/.local/bin` already on `PATH` | `Setup.on_path` is true: `OnPath`, no prompt, no write (read: `SetupFlow.roc:322`). | No | |
| PATH line already in the profile | The marker `# talon: added by tln setup` is in the file: `Keep`, and no second line, also when the line has another dir (read: `Setup.roc:187`; ran: run 2). | No | |
| User has own `export PATH=...local/bin` in the profile, but `PATH` of this process lacks it | The check is the real `PATH`, then the marker only. A second line is added. | Low. `PATH` gets the dir twice in a later shell, which is harmless. | None |
| Shell: bash, zsh, fish | `SHELL` gives `.bashrc`, `.zshrc`, `~/.config/fish/conf.d/talon.fish` (`Setup.roc:149-152`). Another shell: no file, the line is printed (`SetupFlow.roc:332`). | **G4**, macOS only: Terminal starts bash as a login shell, which reads `.bash_profile`, not `.bashrc`. A macOS bash user has no `PATH` in a new tab. zsh (the macOS default) is fine. | `setup`: on macOS the bash profile is `.bash_profile`. R-ST4 text change: Q646 item 3. We have no Mac: verify in CI (3). |
| `XDG_*` | `install.sh:113` and `Roots.roc:58` both use `XDG_DATA_HOME`: the data dir agrees (read). The bin dir is `~/.local/bin` always (R-LY8). Completions and the fish file use `~/.local/share` and `~/.config` always (`Setup.roc:152,201-203`). | No for the goal (the files are made, not doubled). The fish `conf.d` file is not read when `XDG_CONFIG_HOME` is another dir: not needed now | None |
| Concurrent runs | `install.sh` uses `mktemp` in the bin dir (`:133`) and a `rename`: safe (read). Setup writes the entries as temp plus `rename`, and `tools.json` under a lock (read: `SetupFlow.roc` step 10a). The profile is read at step 7 and written at the end without a lock (`:465-478`). Two runs write the same text, so no second line. | No | |
| `roc` from another manager | A foreign `~/.local/bin/roc`: prompt R-NI13, default No. With no prompt (`curl \| sh` on CI), `No`: no launcher, and a note with `tln setup --replace-roc` (read: `SetupFlow.roc:363-392`). A `roc` earlier on `PATH`: the R-ST3 warning (`:297`). | No | |
| Truncated script | `install.sh` runs top to bottom as `sh` reads it (`:11-169`): no `main` wrapper | **G1** | `install.sh`: put all code from `:13` in `main() { ... }` inside a brace group `{ ...; main "$@"; }`, so that the call is in the group (done in `install.sh`). `sh` then runs nothing until it has the last line. `install.ps1` under `iex` already parses the whole text first: no change. |

Not gaps: R-IS1, R-IS5, R-S3 (a binary that does not start never replaces a working one, `:157`).

## 3. Test plan

| Layer | What | Where |
| --- | --- | --- |
| Existing | `install/test.sh`: latest and `--version`, sha mismatch (16), missing release (15), bad args (2), attestation with a fake `gh`, a binary that does not start keeps the old one, repair and downgrade, URL form with a fake curl log, `curl \| sh` with `/dev/tty`, `TALON_YES`, non-interactive variables, unsupported platform, targets of Linux and macOS and Rosetta. Shells: dash, bash, busybox sh (`release.yml:85` runs dash and bash). | `install/test.sh:73-211` |
| Add for G1 | Cut `install.sh` at each line end; run each part with `sh`. After each: no file in the bin dir except the old `tln`, and either the full install or no `tln` change. With the `main` wrapper, a cut part does nothing (a syntax error or no call). | `install/test.sh` |
| Add for G2 | Run twice with the fake curl: the second run has no `tln-x64musl` line in the log, and still runs `tln setup`. Same sha256 with a broken file on disk (a different hash): downloads. | `install/test.sh` |
| Add for G3 | A fake `tln` earlier on `PATH`: the note is printed. | `install/test.sh` |
| Worker | `install-site/test.mjs` (node, no network, no deploy): import the default export, call `fetch` with `Request`. Cases: both files give 302 with the exact `location`; `?x=1` is ignored; `HEAD` the same; `POST` 405 with `Allow`; `/install.sh/` and `/install.shx` and `/Install.sh` 404; `http://` 301 to `https://` with the same path (query dropped); `www` 301 to the apex with the same path; `/` 302 to the repository; `/foo` 404; POST, PUT and DELETE 405 on every path and on `www`; no `set-cookie`; `cache-control: no-store`; `wrangler.toml` has exactly the two routes `roc-talon.org/*` and `www.roc-talon.org/*` and `workers_dev = false`. A Windows CI step runs `irm roc-talon.org/install.ps1` (no scheme) under Windows PowerShell 5.1 (Q674). | `install-site/` |
| Before the route | Deploy with `workers_dev = true` and no route (the temporary deploy used the name `talon-install-tmp`). Then: `curl -sI https://talon-install.<subdomain>.workers.dev/install.sh` (302, location), `curl -fsSL <that URL> \| sh` in an empty `HOME` (as in section 2: `.tmp/inst/home`, `env -i`, capped), and the 404, 405 and `http://` cases. The `Host` is not the zone, so no route is needed. | manual |
| After the route | The same checks with `https://roc-talon.org/...`, plus `http://roc-talon.org/install.sh` with `-L` (must end at the GitHub script, not at the parked page), plus `https://roc-talon.org/` (must be unchanged: 525) and `https://registry.roc-talon.org/` (unchanged). | manual |
| Glibc and musl | `install.sh` installs a static musl binary on both, so test the script in `ubuntu:24.04` and `alpine:3` (busybox `sh`, `wget` or `curl` installed by the image step). Docker is on this machine; running it needs a capped scope and a decision of the lead. | CI job `install-linux` |
| macOS | No Mac here. CI job `install-macos` on `macos-14` (arm64) and an Intel runner: run the `https://roc-talon.org/install.sh` line after the route exists, then `tln --version` in a new `zsh -l` and `bash -l`. This also proves G4. The job exists in `ci.yml` as the macOS test runner (`ci.yml:51` uses `brew`); add the install step to a new nightly or post-release job. | CI |

## 4. Deploy and rollback

Files (all new): `install-site/wrangler.toml`, `install-site/worker.js`, `install-site/test.mjs`. Every `wrangler` command passes `--config install-site/wrangler.toml`. Never touch `worker/wrangler.toml` or the bench Worker.

```toml
# install-site/wrangler.toml
name = "talon-install"
main = "worker.js"
compatibility_date = "2026-10-01"
workers_dev = false
routes = [
  { pattern = "roc-talon.org/*", zone_name = "roc-talon.org" },
  { pattern = "www.roc-talon.org/*", zone_name = "roc-talon.org" },
]
```

```js
// install-site/worker.js
// Redirect Worker for roc-talon.org. It serves no file: every answer is a redirect, a 404 or a 405 (R-IS9, Q674).
// The location never depends on the request headers or query (R-IS10).
const GH = "https://github.com/roc-talon/talon";
const FILES = new Set(["/install.sh", "/install.ps1"]);
const h = (extra) => ({ "cache-control": "no-store", ...extra });
const go = (status, location) => new Response(null, { status, headers: h({ location }) });
export default {
  fetch(req) {
    const u = new URL(req.url);
    if (req.method !== "GET" && req.method !== "HEAD")
      return new Response("method not allowed\n", { status: 405, headers: h({ allow: "GET, HEAD" }) });
    // 301, not 308: Windows PowerShell 5.1 does not follow 308.
    if (u.hostname === "www.roc-talon.org") return go(301, "https://roc-talon.org" + u.pathname);
    if (u.protocol === "http:") return go(301, "https://" + u.host + u.pathname);
    if (FILES.has(u.pathname)) return go(302, GH + "/releases/latest/download" + u.pathname);
    if (u.pathname === "/") return go(302, GH);
    return new Response("not found\n", { status: 404, headers: h({}) });
  },
};
```

Routes for step 4 (no `custom_domain`, so no DNS edit). They are the `routes` of the file above (Q674); `*.roc-talon.org/*` is never used.

| # | Step | Check |
| --- | --- | --- |
| 1 | `node install-site/test.mjs` | all cases pass |
| 2 | `wrangler deploy --config install-site/wrangler.toml` (with `routes = []`) | `wrangler deployments list --config ...` shows 1 version |
| 3 | The "before the route" checks of 3 on the `workers.dev` URL | 302, empty-`HOME` install works |
| 4 | Set `routes`, `wrangler deploy --config install-site/wrangler.toml`. Wrangler creates the routes on deploy. After the deploy, delete the old routes `roc-talon.org/install.sh*` and `roc-talon.org/install.ps1*` if they remain (wrangler may leave them). | `wrangler deploy` output lists both patterns `roc-talon.org/*` and `www.roc-talon.org/*`; `GET .../workers/routes` lists no old route |
| 5 | The "after the route" checks of 3. Set `workers_dev = false`, deploy again. | The `workers.dev` URL gives 404 |
| 6 | README and design edits, a release | below |

Observed after the deploy: for a short time part of the requests gave Cloudflare 1042 or 404 (a new `workers.dev` host, about 2 minutes) or 525 (new routes). Wait and retry.

Rollback: (a) delete the 2 routes (`roc-talon.org/*`, `www.roc-talon.org/*`): dashboard, zone `roc-talon.org`, Workers Routes; or the API call `DELETE /zones/<zone id>/workers/routes/<route id>` (the ids come from `GET .../workers/routes`). The apex then answers as in 1.1. (b) `wrangler delete --name talon-install --config install-site/wrangler.toml`. Do (a) first: a route with no script is a route to a missing Worker. Not run: nothing is deployed.

Token: the lead says it has zone `worker:edit`. A new Worker also needs the account scope Workers Scripts Edit, and `workers_dev = true` needs the account `workers.dev` subdomain. `talon-registry` deploys with a token of the same kind, so the scopes are probably there. I did not read `.env` and did not test: step 2 shows it. If step 4 fails with an authentication error, the missing scope is Zone, Workers Routes, Edit. The token needs no DNS right and no zone-settings right for this design.

Size: the whole job is 3 files and 2 routes (`roc-talon.org/*`, `www.roc-talon.org/*`). The user can stop after step 3 and use the `workers.dev` URL, with no change to the zone.

## 5. Text proposals

### README.md, "Install" table (TW24: text is a proposal)

```markdown
| System | Command |
| --- | --- |
| Linux, macOS | `curl -fsSL https://roc-talon.org/install.sh \| sh` |
| Windows (PowerShell 5.1 or later) | `irm https://roc-talon.org/install.ps1 \| iex` |

`roc-talon.org` redirects to the script of the newest GitHub release. The script is the same as
`https://github.com/roc-talon/talon/releases/latest/download/install.sh`. Use the `https://` form:
with no scheme, `curl` starts with `http://` and the server then redirects to `https://`.
To stop a downgrade of the first request, use `curl --proto '=https' --tlsv1.2 -fsSL <URL> | sh`.
Run the script again to repair an install: it downloads the binary only when the installed file differs.
```

The `sh -s -- --version 0.0.2` example changes to the short URL. The line "Open a new shell after the install" stays. If the user wants no redirect service, the long GitHub URL stays valid.

### DESIGN-CLI.md 6.5 (rows, placeholders for ids)

| Id | Rule |
| --- | --- |
| R-IS9 | The Worker `talon-install` (`install-site/`) has exactly two routes on the zone `roc-talon.org`: `roc-talon.org/*` and `www.roc-talon.org/*`. It never has `*.roc-talon.org/*`: `registry.roc-talon.org` is a custom domain of `talon-registry` and stays out. The Worker answers in this order: (1) a method that is not `GET` and not `HEAD`: 405 with `Allow: GET, HEAD`, for every host and path. (2) Host `www.roc-talon.org` (http or https, any path): 301 to `https://roc-talon.org<path>`, the query dropped. (3) http on another host: 301 to `https://<same host><path>`, the query dropped. (4) Path exactly `/install.sh` or `/install.ps1`: 302 to `https://github.com/roc-talon/talon/releases/latest/download/<file>`, the query ignored. (5) Path exactly `/`: 302 to `https://github.com/roc-talon/talon`. (6) Any other path: 404. Every answer has `Cache-Control: no-store` and no `Set-Cookie`. A redirect has an empty body. A 404 or 405 has a short text body. The status for http is 301, not 308, because Windows PowerShell 5.1 (.NET Framework `HttpWebRequest`) does not follow 308, and `irm roc-talon.org/install.ps1` with no scheme starts with http. The method change of 301 does not matter, because only `GET` and `HEAD` get a redirect. The Worker never serves a script or a copy of one, so R-IS1, R-S1 and R-IS3 stay. The DNS records do not change. (Design Q674) |
| R-IS10 | R-IN6 stays: a CI file uses the `download/v<version>` URL of GitHub, not the short URL. |
| R-IS11 | `install.sh` runs no command before its last line has been read (all code is in `main`, called on the last line). |
| R-IS12 | `install.sh` gets `sha256sums.txt` before the binary. When the sha256 of the installed `tln` in the data bin dir equals the line for the asset, it does not download the binary, and it runs `tln setup`. |
| R-IS13 | `install.sh` prints a note when `command -v tln` is a file outside the data bin dir and `~/.local/bin`. |

### DESIGN.md 8, row R-SE13 (add text)

"The short URL `roc-talon.org/install.sh` is a redirect. Whoever can deploy the Worker `talon-install` or change the zone `roc-talon.org` can change the script that `curl | sh` runs: the sha256 and the attestation do not cover the script. The GitHub URL does not have this risk."

### Files

| File | Change |
| --- | --- |
| `install-site/wrangler.toml`, `worker.js`, `test.mjs` | New (slice 266) |
| `install/install.sh` | G1, G2, G3 (slice 266, code agent) |
| `install/test.sh` | New cases of 3 (test agent, TW18) |
| `.github/workflows/ci.yml` or `nightly.yml` | Jobs `install-linux` and `install-macos` |
| `README.md`, `DESIGN-CLI.md` 6.5, `DESIGN.md` R-SE13 | Text of 5 |
| `docs/registry/deploy.md` | Not touched: a second deploy doc is `install-site/README` only if the lead wants it |

## 6. Open questions (TW17)

| Q | Question | Recommendation | Blocks? |
| --- | --- | --- | --- |
| 1 | Is the short URL a redirect, as here? | Yes, redirect, with the trust text of 1.5 | **Yes** (design choice). **Answered by the user 2026-12-02: yes.** |
| 2 | Does the owner accept 2 routes in front of the parked origin (`roc-talon.org/*`, `www.roc-talon.org/*` since Q674; first `roc-talon.org/install.sh*`, `roc-talon.org/install.ps1*`)? Who owns the parked origin and the future website? | Yes. (Before Q674 the Worker never touched `/`; now `/` gives 302 to the repository.) | **Yes** (the zone is shared). **Answered by the user 2026-12-02: yes.** |
| 3 | G4 (wider than macOS: Ubuntu `bash -lc` and Alpine `sh -lc` also miss `tln`): on macOS, does `tln setup` write `.bash_profile` for bash (R-ST4)? | Yes, on macOS only. Small slice of its own. | No (zsh is the macOS default) |
| 4 | G3: does `tln setup` warn about a foreign `tln` earlier on `PATH` as it does for `roc` (R-ST3)? | Not now. The `install.sh` note is enough. | No |
| 5 | Turn on HSTS and "Always Use HTTPS" on the zone? | No: a zone setting that also changes the future website and the registry host. Ask the owner later. | No |
| 6 | G2 skip: also skip the attestation check when the hash is equal? | Yes: the file was checked when it was installed | No. **Answered by the user 2026-12-02: yes (a skip also skips the attestation).** |
| 7 | Does the README line stay `https://github.com/...` until 0.0.2 is released? `latest` is v0.0.1, whose `install.sh` has none of G1 to G3. | Deploy the Worker now. Make the README change in the commit that releases 0.0.2. | **Yes** (timing). **Answered by the user 2026-12-02: README with 0.0.2.** |
| 8 | CI jobs for Linux containers and macOS (3): in the release workflow or a nightly job? | Nightly, after the route is live: they use the network and the real site | No |
