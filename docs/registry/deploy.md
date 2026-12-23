# Deploy of the registry Worker

The deploy is 5 `tln run` scripts in `worker/`, in this order. Run each script alone, in its own capped scope (Time limit). With nightly 2026-11-27 (platform 0.0.11) one Worker build takes 6 to 7 min, so the whole flow does not fit in one scope of 600 s. A script builds or deploys; no script does both.

| # | Script | Does | Measured 2026-11-30 |
| --- | --- | --- | --- |
| 1 | `deploy-test-build` | `scripts/test.sh wbuild` in the talon root: the test build into `.work/worker/<stamp>/`. Nothing when the stamp is up to date. | 409 to 414 s (cold) |
| 2 | `deploy-test` | `scripts/test.sh w0 wbuild w2 wtrap` on the build of script 1 (`wbuild` is up to date, so it does not build again) | 42 s |
| 3 | `deploy-build` | `@check`: `roc build` of `app.wasm` in `worker/`, then `roc-cfw sync --check` | 349, 390, 427 s (3 runs) |
| 4 | `deploy-dry` | `roc-cfw deploy --dry-run` of that `app.wasm`: preflight and `wrangler deploy --dry-run` only. No build, no remote change. | 2 s |
| 5 | `deploy` | `roc-cfw deploy` of that `app.wasm` (Steps of `deploy`). No build. | |

Scripts 4 and 5 give no `--wasm`, so `roc-cfw` (0.0.4) does the age check: when an input of the build (a `.roc` file under `worker/` or of a path package such as `packages/records`, an embedded file, a `talon.toml`) is newer than `app.wasm`, it stops with exit 1: `app.wasm is older than <file>: build it again (tln run check). Nothing changed.` The check reads only file times: `roc-cfw.toml`, `wrangler.toml` and URL packages are not inputs.

### After a failed script

| Failed | Do |
| --- | --- |
| 1 or 2 | Fix, then run from script 1. Script 1 builds again only when the sources changed (a new stamp). |
| 3 | Run script 3 again. |
| 4, or 5 before the upload | Scripts 4 and 5 never build. For the age check stop: run script 3 again (and scripts 1 and 2 when a source changed). |
| 5 after the upload | Exit codes of `roc-cfw deploy`. |

## Steps of `deploy`

| # | Step | Does | Who |
| --- | --- | --- | --- |
| 1 | Scripts 1 to 4 | The registry tests, the build of `app.wasm`, the dry run (see above) | `talon.toml`, one scope each |
| 2 | `roc-cfw deploy` (script 5) | Preflight, record the live version, before reads of the `same-body` routes, `wrangler versions upload`, `d1 migrations apply DB --remote` (after the upload, before the deploy; the pending list must be empty after it), `versions deploy`, smoke checks, rollback when a check fails | `roc-cfw`, settings in `worker/roc-cfw.toml` |
| 3 | Triggers, only when `[triggers] crons` or `routes` in `wrangler.toml` changed | `wrangler triggers deploy` (in `worker/`, token loaded). Then read the schedules (dashboard: Worker, Settings, Trigger Events) | Manual. `wrangler versions deploy` does not send triggers: they are not part of a version (it prints `No non-versioned settings to sync. Skipping...`). Found at the first deploy of slice 257, 2026-11-23. |
| 4 | Log tail | `wrangler tail`: look for errors for some minutes | Manual |
| 5 | Dead letter consumer | In the log tail, look for the output of the dead-letter consumer (`IndexQueue.dead!`). The registry Worker is the consumer of `talon-index-dlq`, so a dead message is taken off at once and the queue never shows a count. | Manual |

`roc-cfw deploy --dry-run` (script `deploy-dry`) does the preflight and `wrangler deploy --dry-run` only.

## Exit codes of `roc-cfw deploy`

| Code | Meaning | State |
| --- | --- | --- |
| 0 | All steps passed | New version live |
| 1 | Failure before the new version got traffic | Old version live (applied migrations stay) |
| 2 | Bad command line or `roc-cfw.toml`, a tool does not start | No change |
| 3 | Smoke check failed, rollback passed | Old version live |
| 4 | Smoke check failed, no rollback | New version live: run the rollback command that was printed |

A migration is never rolled back. It runs after the upload, so a failed upload changes no schema. Write migrations that the old code can use.

## Smoke checks

`worker/roc-cfw.toml` lists them. `same-body` only for routes whose body does not change by itself. Not `/v1/toolchains`, `/v1/sweeps/*`, `.../compat`, lists that grow: they are status only. The releases routes of a package (R-AP1, R-AP13) end with the `checked` item (R-AP29): `checked_at` and `stale` change with no write of the deploy. They use `same-body = true` with `ignore = ["/checked"]` (roc-cfw 0.0.3), so every other member is compared. The artifact route (R-AP2) has no `checked` item, so it is compared whole. Each request has a time limit of `timeout = 10` s (the slowest route took 0.36 s).

## Rules for the operator

| Rule | Reason |
| --- | --- |
| Run each script from `worker/` | `roc-cfw.toml` and `.roc-cfw/` are read from the current directory |
| Load the token first: from the talon root, `set -a; . ./.env; set +a` (the file is gitignored, mode 600; never print it) | `tln run` reads no `.env` file (R-RUN9) |
| Run each script alone in its own capped scope: `systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 tln run <script>` (see Time limit). One heavy job at a time (`flock ../.tmp/heavy.lock`). Do not chain scripts in one scope. | A job that dies at the cap or the time limit is a finding; never raise the cap or the time limit |
| Do not use `wrangler deploy` by hand | `roc-cfw deploy` records the rollback target and checks the new version |

A worktree has no `cloudflare-workers/.cache/nightlies/`. When the scripts run in a worktree, set `ROC` and `ROC_WORKER` to the compilers in the main checkout's `cloudflare-workers/.cache/nightlies/<tag>/roc` (done for the deploy of 2026-11-30).

## Before the first run

| Need | Command |
| --- | --- |
| The compiler of the `roc:` pin of `worker/main.roc` for Talon | `tln roc install nightly-2026-11-27-f79ae91` (else script 3 stops with `error[consent]`) |
| The compiler that builds the tool `roc-cfw` 0.0.4 | `tln roc install nightly-2026-10-14-38a3029 --registry direct`. The registry toolchain list starts at 10-30, so without `--registry direct` it gives `no compiler matches`. `--registry direct` downloads the asset of the roc-lang/nightlies release (73.9 MB, no source build). `tln roc link` does not work: tln never builds a tool with a linked compiler (CLI R-T30, R-NS6). Check: `tln roc list` shows `nightly-2026-10-14-38a3029  nightly`. The first `tln run deploy-dry` prints `building Karakatiza666/roc-cloudflare-workers-cli 0.0.4 with nightly-2026-10-14-38a3029` (34 s). |
| Node 26 or later, and Miniflare (the tests) | see `TESTING.md` 9 |
| `CLOUDFLARE_API_TOKEN` for `wrangler` | load `.env` into the shell (Rules for the operator) |

Script 3 builds again and does not copy the tested build of script 1. With nightly 2026-11-06 the two builds gave the same `app.wasm` bytes (checked 2026-11-11: sha256 `91c9d9dd...`). With nightly 2026-11-27 the bytes were not compared yet.

## Time limit

| Item | Value |
| --- | --- |
| Limit of each script | 600 s (the machine rule; never more). |
| Slowest script, 2026-11-30 | `deploy-build`: worst of 3 runs 427 s (margin 173 s). `deploy-test-build`: 414 s. |
| Whole flow, scripts 1 to 4 | about 860 s in 4 scopes |
| Command | `systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 tln run <script>` |
| Load | The times above are at a machine load of about 3. At load 8 to 46 (other sessions' builds), scripts 1 and 2 hit the 600 s limit 4 times on 2026-11-30. Run the build scripts when the machine is quiet (check `uptime`). A script at the limit is a finding. |
| Deploy of 2026-11-30 (platform 0.0.11) | At load about 3: `deploy-test-build` 283 s, `deploy-test` 33 s, `deploy-build` 280 s, `deploy-dry` 2 s, `deploy` 28 s. For this deploy only, the user allowed `timeout 900` for the two build scripts (the others 600 s, memory 16G). |
| Before 2026-11-30 (nightly 2026-11-06) | one script `deploy` (tests, build, deploy) with `timeout 900`, about 413 s. No longer used. |

## Deploys

| Date | Change | New version | Rollback target | Result |
| --- | --- | --- | --- | --- |
| 2026-11-23 | Slices 256 to 258, the log (slice 257) | `ce61c0e9-1b66-48cf-93f8-00d06ca25f72` | `3a49a792-e59c-4e14-9c6b-e3b0908cadb2` | 16 smoke checks ok. Then `wrangler triggers deploy` for the cron. |
| 2026-11-30 | Platform 0.0.11, nightly 2026-11-27, roc-cfw 0.0.4, roc-jwt 0.0.2, roc-semver 0.2.1, roc-app-header 0.1.1 (`daed5ec0`, the 5 scripts) | `3a3480d2-87ce-4805-ad33-b207f41fab0a` | `d0f93690-b5ca-4a4b-b0f8-9437660c4191` | 20 smoke checks ok (with the 4 `/log` rows). Checkpoint signature ok at size 429; the newest `log_index` is 429, so the log is up to date (R-SG2: the tree size is `MAX(idx)`). The crons are registered. A cron write by the new version is not seen yet: with no new leaf, the checkpoint stays (last write 2026-11-30 02:51 UTC). Logs: `.tmp/deploy-0.0.11/`. |
| 2026-12-02 | Slices 267, 272 to 274, 273b, 278, 280, 283; platform 0.0.12; roc-base58 0.2.0; roc-app-header 0.2.0; D1 migrations 0005 and 0006 (`61159286`) | `6c22b895-27fc-4bd1-bb09-eb87f1a90b0e` | `3a3480d2-87ce-4805-ad33-b207f41fab0a` (the Worker only: migrations are forward-only) | 20 smoke checks ok. Tail of 6 min: 3 cron events, all ok, one warn line `alert off` (no `ALERT_TO` yet). The first `deploy-build` stopped at exit 2 on a build warning (`warn_many` with no `!`), fixed in `61159286`. Builds took 381 s and about 7 min, under the cap. Logs: `.tmp/deploy/0012-*`. |
| 2026-12-02 (2) | Slices 268 and 271: release rows, the member `yanked`, the listing cron `1-59/5`, the switches NIGHTLY_LISTING and RELEASE_LISTING (off) and BOT_PUT (on); D1 migration 0007 (`095f306c`) | `be69d894-ad4a-4337-88a7-84ff005180ea` | `6c22b895-27fc-4bd1-bb09-eb87f1a90b0e` (the Worker only: migrations are forward-only) | 20 smoke checks ok. `wrangler triggers deploy` sent the 4th cron. The first run of `1-59/5` came at 18:36 UTC, about 13 min after the triggers deploy (none at 18:26). All cron events ok; warn `alert off` as before. The first `deploy-build` stopped at the 600 s limit (exit 124) at load 32; the retry at load under 10 passed. Logs: `.tmp/deploy/0268-*`. |
| 2026-12-02 (3) | NIGHTLY_LISTING and RELEASE_LISTING on in `wrangler.toml` (no code change, scripts 4 and 5 only) | `8be387ba-6622-4b98-b812-835f1adbec50` | `be69d894-ad4a-4337-88a7-84ff005180ea` | 20 smoke checks ok. The `1-59/5` run at 18:51 UTC added 80 rows: the `-safe` twins of the 15 nightlies 2026-11-12 to 2026-11-30 (5 targets each, group `roc-lang/nightlies`) and release `0.1.0` (5 targets, group `roc-lang/roc`). The log wrote 80 leaves above idx 492 (size 572). The run at 18:56 added none. All cron events ok. Logs: `.tmp/deploy/0268-6.log`, `0268-7.log`, `0268-tail3.json`. |
| 2026-12-19 | Slice 312a: GitHub description, topics and licence in D1 (`repo_about`), `GET /v1/repos`; D1 migration 0008 (`e28ee5a7`) | `61de55a3-9b19-4c2e-87e0-4083d3ec0351` | `8be387ba-6622-4b98-b812-835f1adbec50` (the Worker only: migrations are forward-only) | 21 smoke checks ok. Re-scan after the deploy: `repo_etag` NULL and `next_check_at` now for the 53 repositories that are not `moved`; all 53 rows came in 2 cron runs, `fail_count` 0. Compared with GitHub: 51 descriptions, 50 licences, 8 with tags, no difference that 7.4 does not explain. Found: an answer from the Cloudflare cache has `max-age=14400`, not the value of the Worker, on each cached route (also before this deploy). Cause: the zone setting Browser Cache TTL. The user set it to "Respect Existing Headers" on 2026-12-19; after that a cached answer has the value of the Worker (60 or 300 s) |
| 2026-12-19 (2) | Slice 313a: a package or a platform beside an app in one release is the candidate (Design Q722); no migration (`6f1502f2`, HEAD `d3e20915`) | `20f4b075-37b5-4f3a-ac76-7954c1398864` | `61de55a3-9b19-4c2e-87e0-4083d3ec0351` | 21 smoke checks ok. Tail of 15 minutes: 3 runs of each cron and 6 queue batches, all `ok`, `fail_count` 0. Releases 477 to 478, log rows 836 to 837, withdrawn 1 as before. The new row is the platform of joy 0.35.0 (provenance `poll`, log index 837): the reconcile found it, so no ingest by hand was necessary. Its app is not indexed |
| 2026-12-20 | Slice 314a: path entries that stay in the bundle and hide no URL (Design Q723); no migration (`0932ee60`, HEAD `2b04535a`) | `b7c5d932-5eed-43a7-9fc1-ff89793e24ee` | `20f4b075-37b5-4f3a-ac76-7954c1398864` | 21 smoke checks ok. Tail of 15 minutes: 3 runs of each cron, all `ok`, no refused job, `fail_count` 0. Releases 478, log rows 837, withdrawn 1, all as before: no release came in by the new rule yet |
| 2026-12-20 | Slice 314b: `kind` in the releases of R-AP1, R-AP2, R-AP13, R-AP14 (Design Q723); no migration (`181ec754`) | `7894dc98-e3f7-48ef-84eb-f5702a88c018` | `b7c5d932-5eed-43a7-9fc1-ff89793e24ee` | 21 smoke checks ok. Tail of 15 minutes: 23 events, all `ok`, no error line. Releases 487, log rows 846, withdrawn 1, `fail_count` 0. A `tln` built from `main` chose `lukewilliamboswell/roc-blueprint/blueprint-sbom` for `tool install lukewilliamboswell/roc-blueprint` |
| 2026-12-20 (2) | Slices 314c1 (the name of an app with no prefix, member `apps`, Design Q724) and 316 (GitHub's spelling, Design Q726), and the release row in 2 parts (research/worker-build-time); no migration (`a0233598`) | `2f5a5312-0a4f-4e2f-bd9e-6f00a7ce2a85` | `7894dc98-e3f7-48ef-84eb-f5702a88c018` | 21 smoke checks ok. `deploy-test-build` 256 s. Tail of 15 minutes: 28 events, all `ok`, no error line. CPU time of `/v1/releases?after=0`: 203, 158, 108, 80 ms (after 314b: 140, 82, 75 ms), so the 2 parts probably cost about 40 ms for a full page; the sample is small. Releases 487, log rows 846, withdrawn 1, `fail_count` 0: no derived row yet |
| 2026-12-20 (3) | Slice 319 (`POST /v1/closure` finds a group in another letter case, Design Q726); no migration (`f975995d`) | `c6e8c4a0-b733-4594-96e6-843d25cd7521` | `2f5a5312-0a4f-4e2f-bd9e-6f00a7ce2a85` | All smoke checks ok. `deploy-test-build` 114 s. Closure of `hasnep/roc-ascii`: 0 releases before, after it the same bytes as `Hasnep/roc-ascii`; the exact spelling gives the same bytes before and after. Tail of 15 minutes: 26 events, all `ok`, no exception. Releases 488, log rows 847, `fail_count` 0. **The first derived row is there** (`niclas-ahden/joy` 0.35.0, log index 847, from the poll), so a rollback to a version before 314c1 needs the cron stop first (Rollback after slice 314c1) |
| 2026-12-20 (4) | Slice 320: the fields of `package.toml` for each artifact (`artifact_about`), the member `about` of R-AP2 (Design Q728); D1 migration 0009 (`1d46714c`) | `ca109a38-6d4a-40f3-8348-3cae71b4b617` | `c6e8c4a0-b733-4594-96e6-843d25cd7521` (the Worker only: migrations are forward-only) | All smoke checks ok. The body of R-AP2 of an artifact with no row has the same bytes as before. Tail of 15 minutes: 18 events, all `ok`, no exception, only the known `alert off` warnings; `fail_count` 0. Releases 488, log rows 857, `artifact_about` 0 rows: no new release came in. No backfill (Q728 (6)) |
| 2026-12-21 | Slice 321a: GitHub stars of each repository, one row for each provider (`repo_ratings`), member `ratings` of `GET /v1/repos` (Design Q729); D1 migration 0010 (`e05c66b6`) | `bc5b81f1-5e06-4764-b349-3fd84df910de` | `ca109a38-6d4a-40f3-8348-3cae71b4b617` (the Worker only: migrations are forward-only) | 21 smoke checks ok. Re-scan after the deploy: `repo_etag` NULL and `next_check_at` now for the 53 repositories that are not `moved`; all 53 rows came in, `fail_count` 0. `repo_ratings`: 53 rows, 807 stars, 18 with 0; each count is equal to the GitHub value. Tail 15 min: 81 events, all ok, 0 exceptions; warnings only `alert off` and the known roc-ray `no candidate`. Site staging `1c3347cf` (orders Popular, Relevance, Newest): e2e 200 ok, 1 known failure |
| 2026-12-21 | Slice 322a: keys `module_docs` and `docs` of package.toml, the GitHub homepage (`repo_about.homepage`), the key `example` dropped (Design Q730); D1 migration 0011 (`032644d4`) | `424af65b-5bf7-4999-a2bf-ccf8b2d17021` | `bc5b81f1-5e06-4764-b349-3fd84df910de` (the Worker only: migrations are forward-only) | 21 smoke checks ok. Re-scan: `repo_etag` NULL and `next_check_at` now for the 53 repositories that are not `moved`; all came in, 0 due after, `fail_count` 0. `repo_about`: 53 rows, 39 with a homepage; `artifact_about.module_docs`: 0 rows (no release has the key yet). Tail 15 min: 44 events, all ok, 0 exceptions; warnings only `alert off`, one `not-a-candidate` and the known roc-ray `no candidate`. Site staging `15abeb1d` (slices 322, 326): e2e 206 ok, 1 known failure |
| 2026-12-23 | Slice 344: the packed size limit of an archive is 256 MiB (Design Q745); no migration (`f0d971179`) | `f8b2e52c-9a3d-472f-b66e-8153feb21071` | `f133e472-6b0c-4a79-bddb-01b099f84bdc` | 21 smoke checks ok. Then the ingest of roc-gui 0.2.0 (log 1095, 7.2 s, CPU 4.2 s) and 0.1.0 (log 1096, 7.8 s) |

## First deploy with the log (slice 257, Design Q636)

The registry Worker writes the log tiles to the R2 bucket `talon-log` and signs the checkpoint with the secret `LOG_KEY`. Do these steps once, before `tln run deploy`. Load the token first (Rules for the operator). Without the bucket, `wrangler versions upload` fails. Without the secret, each cron run of the log fails with one log line (`log step failed`) and the log routes answer 404.

| # | Step | Command (in `worker/`) | Note |
| --- | --- | --- | --- |
| 1 | Make the bucket | `wrangler r2 bucket create talon-log` | One time. The binding is `LOG` in `wrangler.toml`. |
| 2 | Make the key | `node ../research/log-key/log-key.mjs make --signer-out ~/.config/talon-log/signer.key --verifier-out ~/.config/talon-log/verifier.key` | Make the directory first (`mkdir -m 700 ~/.config/talon-log`). The tool refuses to overwrite and never prints the signer key text. Keep both files. Back up the signer file: a lost key cannot be made again. |
| 3 | Set the secret | `wrangler secret put LOG_KEY < ~/.config/talon-log/signer.key` | The signer file has no newline (the tool writes none). Do not use `echo` or a here-string: they add a newline. Do this before the deploy of step 4: the old code ignores the secret. |
| 4 | Deploy | The 5 scripts (top of this file) | See Steps of `deploy`. |
| 5 | Send the cron | `wrangler triggers deploy` | `tln run deploy` does not send the new cron (Steps of `deploy`, step 3). It also sends the custom domain again, with no change. |
| 6 | Check the log | see below | |

### The cron `2-59/5 * * * *` (confirmed 2026-11-23)

| Item | State |
| --- | --- |
| Why this text | The reconcile has `*/5 * * * *`. `Worker.cron` takes one handler for each text. The log job gets its own text, and it starts 2 min after the reconcile (Design Q636 (9)). |
| Docs | The Cloudflare cron docs list `*`, `,`, `-` and `/`. They give no example of a range with a step. Wrangler on this machine has no check of the text (no cron parser found in `wrangler-dist`). Miniflare passes any text to the handler. So this is NOT confirmed. |
| Result | `wrangler triggers deploy` accepted the text on 2026-11-23 (03:40 UTC). The first run of the log wrote its objects at 03:52:08 UTC, 8 s after the 03:52 slot. Note: `wrangler tail` did not show that scheduled event. To check a run, read the `last_modified` time of the `checkpoint` object, not the tail only. |
| Fallback (Design Q636 (9)) | If the edge refuses `2-59/5`, or never runs it: remove the text from `LogStep.cron`, `main.roc` and `wrangler.toml`, and run the step in the 5-minute handler before the reconcile. This is a code change (a new slice step with tests), not an operator step. |

### The first catch-up run (backfill)

| Item | Value |
| --- | --- |
| What it does | The first run finds no checkpoint and builds the log from size 0: all leaves of P2 (releases and compiler assets, R-SG2, R-SG3). The first checkpoint is the size of D1 at that time (Design Q636 (11)). |
| Steps | At most 65,536 leaves for each step. The cron loops step by step in one run until the checkpoint size is the largest `idx`. So `ceil(leaves / 65536)` steps in 1 run; no second run is needed for less than about 1M leaves (about 15 min of the cron limit). |
| Estimate of the leaves | Not measured. `research/deploy-121/awesome/RESULT.md`: 17 new releases in the last ingest run (231 answers 200 or 201 for 347 attempts, most of them repeats). Compiler leaves: about 1 for each target for each nightly tag. A guess is below 5,000 leaves in total, so 1 step in 1 cron run. Measure it first (read only): `wrangler d1 execute DB --remote --command "SELECT MAX(idx) FROM log"`. |
| Time | The first checkpoint is there at the first run after the deploy: minute 2, 7, 12 ... |

### How to check the log

| # | Check | Command | Expect |
| --- | --- | --- | --- |
| 1 | The checkpoint | `curl -s https://registry.roc-talon.org/log/checkpoint -o checkpoint.txt` (outside the repository) | 200, `text/plain; charset=utf-8`, `cache-control: max-age=5`. Before the first run: 404 `not-found`. |
| 2 | Its signature | `node research/log-key/log-key.mjs verify --verifier-file ~/.config/talon-log/verifier.key --checkpoint-file checkpoint.txt` | `ok: registry.roc-talon.org/log size <N> root <hash>` |
| 3 | The size | Compare `<N>` with `SELECT MAX(idx) FROM log` | Equal, or smaller by the leaves of the last minutes |
| 4 | A tile | `curl -sI https://registry.roc-talon.org/log/tile/0/000` (full tile for N of 256 or more) or `.../log/tile/0/000.p/<N>` for a smaller N | 200, `application/octet-stream`, `cache-control: max-age=31536000, immutable` |
| 5 | The entries | `curl -s https://registry.roc-talon.org/log/tile/entries/000.p/<N>` for N below 256 | Lines `<group> <version> <hash> <time>` with 2-byte length prefixes |
| 6 | The log tail | `wrangler tail` | `log wrote` after a write. No `log step failed`. |
| 7 | The edge cache of a tile | Ask the same tile twice; look at `cf-cache-status` | The second answer is `HIT` (open check: Miniflare is not the edge, slice 257d) |

### Smoke checks for `/log` (in `roc-cfw.toml` since 2026-11-23)

Four rows are in `worker/roc-cfw.toml`. Each route was read with `curl` on 2026-11-23 (the log had 386 leaves).

| Path | Setting | Live answer | Reason |
| --- | --- | --- | --- |
| `/log/checkpoint` | status 200 only | 200, `text/plain; charset=utf-8`, `max-age=5` | It changes with each write of the log. |
| `/log/tile/0/000` | `same-body = true` | 200, `application/octet-stream`, `max-age=31536000, immutable` | A full tile (256 leaves) is write-once (R-SG7). |
| `/log/tile/entries/000` | `same-body = true` | 200, same type and cache header | A full entry bundle is write-once. |
| `/log/tile/0/0` | status 404 | 404, `application/problem+json` | A bad path reads no R2 object (R-AP48). |

| Not in the file | Reason |
| --- | --- |
| Partial tiles (`.p/<W>`) and tile `001` | They change while the log grows (tile `001` has 130 of 256 leaves now). |
| `HEAD`, `405`, the signature, the cache headers | A smoke row is a `GET` with a status and an optional body compare. Use the checks above (the `verify` command). |

When the log has no checkpoint (a new bucket), the first row fails with 404. Then deploy once with `--no-rollback`, or remove the first row for that deploy (slice 257, 12.3, C3). The full tile rows need a log of 256 leaves or more.

Check of the file (2026-11-23): the TOML parses and each row has only `path`, `status`, `same-body`, `ignore` (the keys of roc-cfw 0.0.3). `roc-cfw` was not run: `deploy --dry-run` is part of `tln run deploy-dry`, which runs the full tests first. Run `tln run deploy-dry` before the next deploy.

### Rollback

| Item | State after a rollback |
| --- | --- |
| The old version | Live. It has no `LOG` binding and no log routes: `/log/...` is 404 and the log cron does not run (the cron text can stay in the account until the next deploy). |
| The bucket `talon-log` and its objects | Stay. They are write-once tiles and a checkpoint. They are not read. Harmless. |
| The secret `LOG_KEY` | Stays. Harmless. |
| The next deploy of the log code | The first step reads the checkpoint, finds the tiles of the old size and goes on. The tiles are a function of the leaves, so a step also repairs a stop in the middle. Do not delete the bucket: the key and the checkpoint would not match a new bucket that has other tiles. If you must start again, make a new bucket and a new key (a new log). |

### Rollback after slice 314c1 (derived groups, Design Q724)

An app with no file prefix has a row with a derived group (`.../{v}/joy-`). The Worker of before this slice makes the file name from the group and the hash (`joy-<hash>.tar.zst`). No release has this file.

| State at the rollback | What the old Worker does | What to do |
| --- | --- | --- |
| No derived row yet | Nothing is different | Roll back as usual |
| One derived row or more | Each reconcile that gets a new list, and each webhook job of such a release, sets `withdrawn` = `asset-replaced` on the derived rows. The read routes give these rows in `releases`, not in `apps`. An `ingest` of a bare app writes a permanent leaf with the plain group | Stop the reconcile cron BEFORE the rollback (remove its line from `crons` in `wrangler.toml`, then `wrangler triggers deploy`). The webhook jobs go on: keep the time with the old version short, or stop the queue consumer too |

After the next deploy of the new code, start the cron again. The job or the reconcile of the release clears `asset-replaced` when the file is in the release (R-PU20). A 304 list clears nothing, so set `etag` to NULL for the repositories of these rows.

### The bench

See the slice file, section 257e. The bench has its own bucket `talon-log-bench`, its own key and origin, and no cron. The platform session deploys it.

## Order for tln 0.0.2

`tln` 0.0.2 needs a registry with these slices live. Deploy the registry first. Each step with a live write needs the user's OK.

| # | Step | Why |
|---|---|---|
| 1 | Deploy the Worker with slices 267, 272 to 274, 278, 280 and 283, and apply the D1 migrations 0005 (compiler lines) and 0006 (alert tables) | 283 (a list of windows in `compilers`) has no fallback in `tln` (Design Q667): an older Worker answers 400 |
| 2 | Before the deploy of 280: Email Routing on roc-talon.org, the verified address, `wrangler secret put ALERT_TO` (the user) | Design Q666 |
| 3 | After the deploy: clear the `etag` of the `roc-lang/path` row once, and of each repository with prefixed assets after 273b (live D1 writes) | A kept etag gives 304 and hides the new candidates (Design Q662, Q658 part 2) |
| 4 | Smoke checks, then release `tln` 0.0.2 (slices 277, 279, 281) | `tln` sends one closure request with 2 windows for a `-safe` twin |
