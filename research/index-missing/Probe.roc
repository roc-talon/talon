app [main!] { base58: "https://github.com/Karakatiza666/roc-base58/releases/download/0.1.0/BgUuQGqWY94NikfEx4rBkWkgxYhngMim3ZEnD8wpM4NS.tar.zst", header: "https://github.com/Karakatiza666/roc-app-header/releases/download/0.1.1/Ev4sYWkY8XDbQsPxtaaXZaARYjH9KS2x2dbmVch2d4qS.tar.zst", jwt: "https://github.com/Karakatiza666/roc-jwt/releases/download/0.0.2/7ESeFAzCDh6EXL1J5Mv4ThPDuPq6tUb9EgL5ur6Y8J7f.tar.zst", lib: "../../worker/lib/main.roc", records: "../../packages/records/main.roc", semver: "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst", tar: "https://github.com/Karakatiza666/roc-tar/releases/download/0.0.2/ynGk61syE32Lobjgwd3ZNRURf78xPGxr8Nzi1bSuhUr.tar.zst" }

## Probe of the 3 refused releases (research/index-missing/RESULT.md). `roc test Probe.roc`. Each `expect` states a fact that was read in a run.
## The real `main.roc` of each archive is embedded as bytes (data only, never run).
import lib.ArchiveRead
import lib.Ingest
import header.PackageUrl
import base58.Base58

import "fixtures/star-0.9.0-main.roc" as star_main : List(U8)
import "fixtures/signals-0.8.0-main.roc" as signals_080_main : List(U8)
import "fixtures/signals-0.7.0-main.roc" as signals_070_main : List(U8)

main! = |_args| Ok({})

sat_hash = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"
sat_url = "https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/${sat_hash}.tar.zst"
engine_hash = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
engine_url = "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0/engine-${engine_hash}.tar.zst"
star_hash = "H3eSzfPVYWLuu72sYBELu47Au5orUA34FBPBfeW88qaX"

# 1. The own hash of each asset is 32 bytes (so `is_package_asset` and `parse_url` accept the asset).
expect Base58.decode(star_hash).map_ok(|b| b.len()) == Ok(32)
expect Base58.decode("G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA").map_ok(|b| b.len()) == Ok(32)
expect Ingest.is_package_asset("${star_hash}.tar.zst")
expect Ingest.is_package_asset("G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA.tar.zst")
expect !Ingest.is_package_asset("engine-${engine_hash}.tar.zst")
expect Ingest.parse_url("https://github.com/lukewilliamboswell/roc-star/releases/download/0.9.0/${star_hash}.tar.zst").is_ok()
expect Ingest.parse_url("https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0/G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA.tar.zst").is_ok()

# 2. Star: the dep hash of `sat` decodes to 31 bytes (a hash with a leading zero byte is written with 43 characters), not 32.
expect sat_hash.count_utf8_bytes() == 43
expect Base58.decode(sat_hash).map_ok(|b| b.len()) == Ok(31)
# `PackageUrl.parse` accepts the URL; the 32-byte check of `dep_of` (ArchiveRead.roc lines 417 to 420) is what refuses.
expect PackageUrl.parse(sat_url).is_ok()

# 3. Signals 0.8.0: the dep file is `engine-<hash>.tar.zst`. `PackageUrl.parse` accepts the URL, and its `hash()` is the whole file name part `engine-<hash>`;
# `Base58.decode` refuses it ('-' is not a base58 character), so the same check of `dep_of` (line 417 to 420) gives `BadDep`.
expect PackageUrl.parse(engine_url).is_ok()
expect PackageUrl.parse(engine_url).map_ok(|u| u.hash()) == Ok("engine-${engine_hash}")
expect Base58.decode("engine-${engine_hash}").is_err()
expect Base58.decode(engine_hash).map_ok(|b| b.len()) == Ok(32)

# 4. The header of each real main.roc, through `ArchiveRead.header_fields` (the function of the Worker).
expect ArchiveRead.header_fields(signals_070_main).is_ok()
expect match ArchiveRead.header_fields(star_main) {
	Err(BadDep({ alias, url })) => alias == "sat" and url == sat_url
	_ => Bool.False
}
expect match ArchiveRead.header_fields(signals_080_main) {
	Err(BadDep({ alias, url })) => alias == "engine" and url == engine_url
	_ => Bool.False
}

# 5. The steps before the archive read, on the real GitHub answers (fixtures/rel-*.json, fixtures/list-*.json, got with `gh api` on 2026-12-02).
# 5a. The release read by id (IndexQueue.release_work!, `Webhook.parse_release`, `Webhook.release_step`): each of the 3 releases gives `Index(<asset URL>)`.
import "fixtures/rel-star-0.9.0.json" as rel_star_090 : Str
import "fixtures/rel-star-0.8.0.json" as rel_star_080 : Str
import "fixtures/rel-signals-0.8.0.json" as rel_signals_080 : Str
import "fixtures/rel-signals-0.7.0.json" as rel_signals_070 : Str
import "fixtures/list-roc-star.json" as list_star : Str
import "fixtures/list-roc-signals.json" as list_signals : Str
import lib.Webhook
import lib.Reconcile

step_of = |text, full_name| match Webhook.parse_release(text) {
	Ok(read) => Ok(Webhook.release_step({ action: "published", full_name, read }))
	Err(BadRelease) => Err(BadRelease)
}

expect step_of(rel_star_090, "lukewilliamboswell/roc-star") == Ok(Index("https://github.com/lukewilliamboswell/roc-star/releases/download/0.9.0/${star_hash}.tar.zst"))
expect step_of(rel_star_080, "lukewilliamboswell/roc-star") == Ok(Index("https://github.com/lukewilliamboswell/roc-star/releases/download/0.8.0/BUNcJDHxCd7xLVSe3WBioyXqR6tm1MqXwzwGgtnmqK43.tar.zst"))
expect step_of(rel_signals_080, "lukewilliamboswell/roc-signals") == Ok(Index("https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0/G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA.tar.zst"))
expect step_of(rel_signals_070, "lukewilliamboswell/roc-signals") == Ok(Index("https://github.com/lukewilliamboswell/roc-signals/releases/download/0.7.0/DTUffmxWRRZJJPwBjn6wkdmm1v4xwAvM6jN7pfSso28W.tar.zst"))

# 5b. The list read of the reconcile (`Reconcile.parse_list`, `Reconcile.list_work`): the real lists parse, and the 3 releases are candidates (the job is queued).
has_id = |work, id| work.candidates.contains(id)
star_work : Try(Reconcile.Work, [BadList])
star_work = match Reconcile.parse_list(list_star) {
	Ok(list) => Ok(Reconcile.list_work({ full_name: "lukewilliamboswell/roc-star", rows: [], list }))
	Err(BadList) => Err(BadList)
}
signals_rows = [
	{ log_index: 366, tag: "0.7.0", hash: "DTUffmxWRRZJJPwBjn6wkdmm1v4xwAvM6jN7pfSso28W", withdrawn: Err(None) },
	{ log_index: 338, tag: "0.6.0", hash: "3kWiwEo2KWAQTrPidpkPTMNGCY6AX7qup9K6tJVYMhB9", withdrawn: Err(None) },
]
signals_work : Try(Reconcile.Work, [BadList])
signals_work = match Reconcile.parse_list(list_signals) {
	Ok(list) => Ok(Reconcile.list_work({ full_name: "lukewilliamboswell/roc-signals", rows: signals_rows, list }))
	Err(BadList) => Err(BadList)
}
expect star_work.map_ok(|w| has_id(w, 464619378) and has_id(w, 456604865)) == Ok(Bool.True)
expect signals_work.map_ok(|w| has_id(w, 464026695)) == Ok(Bool.True)

# 5c. `Ingest.candidate` (R-PU6, R-DI3 to R-DI5) on the real release answers: each gives `Ok(published_at)`, so the release rules do not refuse.
candidate_of = |url, text| match (Ingest.parse_url(url), Ingest.parse_release(text)) {
	(Ok(target), Ok(release)) => Ingest.candidate(target, release).is_ok()
	_ => Bool.False
}
expect candidate_of("https://github.com/lukewilliamboswell/roc-star/releases/download/0.9.0/${star_hash}.tar.zst", rel_star_090)
expect candidate_of("https://github.com/lukewilliamboswell/roc-star/releases/download/0.8.0/BUNcJDHxCd7xLVSe3WBioyXqR6tm1MqXwzwGgtnmqK43.tar.zst", rel_star_080)
expect candidate_of("https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0/G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA.tar.zst", rel_signals_080)
