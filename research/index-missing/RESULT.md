# Why the registry does not index roc-star 0.9.0, 0.8.0 and roc-signals 0.8.0

Date: 2026-12-02. Cause only. No fix. No file outside `research/index-missing/` was changed. Only GET requests to the registry and to GitHub.

## Answer

The first step that refuses all 3 releases is the **archive read**, in `dep_of` of `worker/lib/ArchiveRead.roc`, lines 417 to 420 (`match Base58.decode(dep.hash)` with `_ => Err(bad)`). It reads each `main.roc` header entry that is a dep and wants a URL of the form `.../<hash>.tar.zst`, where `<hash>` is base58 of exactly 32 bytes. The refusal is `BadDep`, then 422 `not-a-candidate`. In the queue job, `IndexQueue.roc` line 274 acks a 4xx refusal with one `warn` log line (`index job refused`). So the reconcile passes (it only finds the candidate and queues the job), and no row is made.

| Release | Header entry that refuses | Why `Base58.decode` is not 32 bytes | Kind |
| --- | --- | --- | --- |
| roc-star 0.9.0 | `sat` = `.../rocsat/releases/download/0.0.2/3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu.tar.zst` | The hash has 43 characters and decodes to **31 bytes** (the BLAKE3 hash starts with a zero byte, and base58 drops it) | Hash length |
| roc-star 0.8.0 | the same `sat` dep (same URL) | the same | Hash length |
| roc-signals 0.8.0 | `engine` = `.../roc-signals/releases/download/0.8.0/engine-AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU.tar.zst` | `PackageUrl.parse` accepts the URL, but its `hash()` is `engine-AEVC...` (the file name with the prefix). `-` is not a base58 character | File name prefix |
| roc-signals 0.7.0 (control, indexed) | deps `cbor`, `parser`, `unicode`: all `<32-byte hash>.tar.zst` | not applicable | accepted, 200 |

Both causes are one check (the 32-byte check after `PackageUrl.parse`). They are not a bug of the archive reader size, window, tar, `roc-app-header` or `roc-tar`: the headers parse.

## Evidence

Status: PROVEN = a run gave the output. INFERRED = read from the code only.

| # | Check | Command | Output | Status |
| --- | --- | --- | --- | --- |
| 1 | Live index | `curl .../v1/packages/lukewilliamboswell/roc-star/releases` | 404 `no indexed release`. `.../roc-signals/releases`: rows 0.1.1 to 0.7.0, none for 0.8.0 | PROVEN |
| 2 | Name of the star repo | same GET for `roc-fuzz` | Rows 0.1.0 to 0.7.0, `state: moved`, `successor: lukewilliamboswell/roc-star`. So roc-star is the renamed repo (id 616831110). 0.8.0 and 0.9.0 are new under the new name | PROVEN |
| 3 | Real archive read, built test app `.work/worker-archive/489206109-708439/archive-test.wasm` (built 2026-11-30, `Archive.roc` and `ArchiveRead.roc` are older, so it is current), Miniflare, fake GitHub from the local files | `node research/index-missing/archive-run.mjs <wasm> <miniflare> <url> <file> ...` | star 0.9.0: 422 `main.roc has a header entry sat that is not a package URL with a hash: https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/3vAUW...tar.zst`. star 0.8.0: the same text. signals 0.8.0: 422 `... header entry engine ...engine-AEVCB1CE...tar.zst`. signals 0.7.0: **200**, kind `platform`, 3 deps, size 2005938 | PROVEN |
| 4 | Same check in pure code on the real `main.roc` bytes | `roc test research/index-missing/Probe.roc` (compiler `nightly-2026-11-27-f79ae91`) | 26 tests passed. They state: the 43-character `sat` hash decodes to 31 bytes; `PackageUrl.parse` is Ok for both URLs; `hash()` of the engine URL is `engine-<hash>`; `ArchiveRead.header_fields` gives `BadDep` with alias `sat` and `engine`, and Ok for 0.7.0 | PROVEN |
| 5 | Step: release read by id and the step (`Webhook.parse_release`, `release_step`) | `Probe.roc`, real GitHub JSON of the 4 releases | Each gives `Index(<asset URL>)`. Body sizes 21 to 30 KB (limit 1 MiB): not a cause | PROVEN |
| 6 | Step: list read of the reconcile (`Reconcile.parse_list`, `list_work`) | `Probe.roc`, real lists (30 and 36 releases, one page, 430 KB, no `Link` next) | The lists parse. The ids of the 3 releases are candidates, so the job is queued | PROVEN |
| 7 | Step: `Ingest.parse_url`, `is_package_asset`, `Ingest.candidate` (R-PU6, R-DI3 to R-DI5) | `Probe.roc` | All accept the 3 releases. One package asset each. Own hashes are 32 bytes. `engine-<hash>.tar.zst` and `signals-<hash>.tar.zst` are not package assets, so signals has exactly one | PROVEN |
| 8 | Header parse of `roc-app-header` 0.1.1 on the 3 real `main.roc` | `Probe.roc` (`header_fields`) | Parses. Only `dep_of` refuses | PROVEN |
| 9 | Size and window | `zstd -lv` | star: window 8 MiB (the limit; `ZstdStream` default is 8388608, equal passes: the run reached the header), unpacked 36 MB (limit 285 MB). signals: window 2 MiB | PROVEN |
| 10 | `identity!` (id and owner of roc-star against the `moved` row) comes before the archive read in the queue job | read `IndexQueue.roc` `index_label!` and `IngestRoutes.identity!` | Same repository id and owner id: `Identity.decide` gives `Go`. Not run with a D1 state | INFERRED |
| 11 | The 4xx refusal is silent | `IndexQueue.roc` line 274, `refused!` | 4xx gives one `warn` line and an `Ok` (ack). No retry, no `fail_count` | INFERRED (code), the 422 itself is PROVEN by 3 |

The production log was not read (no Cloudflare access). So the line `index job refused` for these ids is not seen. It is what the code writes for the 422 of run 3.

## Other live repositories

Method: for the 50 repositories in the live index (`GET /v1/releases?after=0`, 295 releases), `gh api releases` gives final releases with one package asset and a version tag that are not in the index. 6 repositories have such releases (5 other than the three above). Each missing archive was read with the same test app.

| Repository | Missing releases | Refusal (from the run) | Same cause? |
| --- | --- | --- | --- |
| lukewilliamboswell/roc-blueprint | 11 (0.5.0 to 0.14.1) | `core` dep is `.../roc-blueprint-core-<hash>.tar.zst` (file name prefix) | Yes, same as signals |
| niclas-ahden/roc-hmac | 1 (0.1.0) | `nz` dep is `../../roc-non-zero/package/main.roc` (a path, not `https://`) | Same step, other input |
| thebrandonlucas/kai | 2 (v0.0.1, v0.0.2) | `kai` dep `./package.roc`, `blueprint` dep `blueprint/package.roc` (paths) | Same step, other input |
| hasnep/roc-ascii | 1 (v0.4.1) | `the archive has no main.roc at its root` | No, another refusal (R-PU38 row 17) |
| lukewilliamboswell/roc-fuzz (= roc-star) | 2 | the `sat` dep | Yes, same as star |
| lukewilliamboswell/roc-signals | 1 | the `engine` dep | Yes |

So 4 repositories other than the 3 reported refuse on the dep check (roc-blueprint, roc-hmac, kai), 1 more refuses for another reason (roc-ascii), and 15 live releases are missing in total. Repositories that are not in the index at all cannot be counted from outside: any repository with a dep that is a path, a prefixed file name, or a hash with a leading zero byte (about 1 in 256 hashes) would be refused the same way. A package whose own hash has a leading zero byte is also never a candidate (`Ingest.is_package_asset`, `Ingest.parse_url` need 32 bytes): `rocsat` 0.0.2 itself is not in the index (404).

## What stays unproven

| Item | Why |
| --- | --- |
| The production `warn` line for these ids | No access to the Cloudflare log |
| A full Worker run (queue job, D1) of the 3 releases | The newest Worker wasm in `.work/worker/` is older than the sources and platform 0.0.11. A Worker build is `--opt=speed` and was not made. The archive test app wasm is current and runs the same `Archive.read!` |
| Whether `identity!` and the label read pass for roc-star in production | Needs the D1 state. Both would only matter if the archive read were not reached |

## Files

| File | Content |
| --- | --- |
| `archive-run.mjs` | Node driver: starts the archive test app in Miniflare, serves local files as the GitHub assets, prints each answer |
| `Probe.roc` | `roc test` of the pure modules on the real headers, release answers and lists |
| `fixtures/` | The 3 real `main.roc` (data, never run) and the GitHub JSON answers used by `Probe.roc` |
