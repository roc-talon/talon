import records.Release
import records.Artifact
import records.Code

## Real rows of the registry, cut down (tools/gen_fixtures.py). Generated: do not edit by hand.
RealRows :: [].{

	row : U64, Str, Str, Str, Str, Str, U64, Try(Str, [None]), Str -> Release.Row
	row = |log_index, group, series, version, hash, repo, published_at, withdrawn, url| {
		log_index,
		hash,
		group,
		series,
		version,
		url,
		tag: Err(None),
		kind: Err(None),
		roc_version: Err(None),
		repo: Ok(repo),
		published_at,
		yanked: Bool.False,
		yank_reason: Err(None),
		withdrawn,
		provenance: ["poll"],
	}

	dep : Str, Str, Str, Str, Str, Bool -> Artifact.Dep
	dep = |alias, hash, group, version, url, is_platform| { alias, hash, group, series: Err(None), version: Ok(version), url, is_platform }

	art : Str, Code.Kind, List(Str), List(Str), U64, List(Artifact.Dep) -> Artifact.Row
	art = |hash, kind, exposed, target_names, size, deps| { hash, kind, exposed, platform_hash: Err(None), roc_pin: Err(None), size, deps, target_names }

	releases : List(Release.Row)
	releases = [
		row(1, "github.com/Karakatiza666/roc-semver/releases/download/{v}/", "0.2", "0.2.0", "BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i", "karakatiza666/roc-semver", 1793553620000, Err(None), "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.0/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst"),
		row(2, "github.com/Karakatiza666/roc-semver/releases/download/{v}/", "0.1", "0.1.0", "KFKmXaroJeaPkQmAaqm83fTP9yhnEkTQwE97a5BtFSX", "karakatiza666/roc-semver", 1792154231000, Err(None), "https://github.com/Karakatiza666/roc-semver/releases/download/0.1.0/KFKmXaroJeaPkQmAaqm83fTP9yhnEkTQwE97a5BtFSX.tar.zst"),
		row(390, "github.com/Karakatiza666/roc-semver/releases/download/{v}/", "0.2", "0.2.1", "6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L", "karakatiza666/roc-semver", 1795462361000, Err(None), "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst"),
		row(168, "github.com/roc-lang/path/releases/download/{v}/", "1", "1.0.0", "8p8iryUUorAFTUDeqYcwc9bFYSwpbVqhYpuHvRAS5Cq4", "roc-lang/path", 1783303818000, Err(None), "https://github.com/roc-lang/path/releases/download/1.0.0/8p8iryUUorAFTUDeqYcwc9bFYSwpbVqhYpuHvRAS5Cq4.tar.zst"),
		row(169, "github.com/roc-lang/path/releases/download/{v}/", "2", "2.0.0", "6fPkHewxjJj48A6yaApCeXhqfSFwDe77gDD9dcU62qaK", "roc-lang/path", 1783404626000, Err(None), "https://github.com/roc-lang/path/releases/download/2.0.0/6fPkHewxjJj48A6yaApCeXhqfSFwDe77gDD9dcU62qaK.tar.zst"),
		row(170, "github.com/roc-lang/path/releases/download/{v}-rc1/", "3", "3.0.0", "CgzGStCBCM4Cdt3izycwFuXZi5RPUiqSXJEnjSEMgmeG", "roc-lang/path", 1784695564000, Ok("prereleased"), "https://github.com/roc-lang/path/releases/download/3.0.0-rc1/CgzGStCBCM4Cdt3izycwFuXZi5RPUiqSXJEnjSEMgmeG.tar.zst"),
		row(171, "github.com/roc-lang/path/releases/download/{v}/", "4", "4.0.0", "7YfABZPwJAXtLBY2vm8FqMyGAtNxncCJ65HdNKHFGNnE", "roc-lang/path", 1785099888000, Err(None), "https://github.com/roc-lang/path/releases/download/4.0.0/7YfABZPwJAXtLBY2vm8FqMyGAtNxncCJ65HdNKHFGNnE.tar.zst"),
		row(435, "github.com/roc-lang/path/releases/download/{v}/", "3", "3.0.0-rc1", "CgzGStCBCM4Cdt3izycwFuXZi5RPUiqSXJEnjSEMgmeG", "roc-lang/path", 1784695564000, Err(None), "https://github.com/roc-lang/path/releases/download/3.0.0-rc1/CgzGStCBCM4Cdt3izycwFuXZi5RPUiqSXJEnjSEMgmeG.tar.zst"),
		row(236, "github.com/lukewilliamboswell/roc-blueprint/releases/download/ir-{v}/", "0.2", "0.2.0", "GcFqrqq5GzkJxmydsFJPLekZVXpPKpq6CXd4GydXHS8H", "lukewilliamboswell/roc-blueprint", 1790134936000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/ir-0.2.0/GcFqrqq5GzkJxmydsFJPLekZVXpPKpq6CXd4GydXHS8H.tar.zst"),
		row(237, "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/", "0.2", "0.2.0", "6FvgYL7j69pr34XyfCCPQNGemJ1nK89FCnGt5UvFg596", "lukewilliamboswell/roc-blueprint", 1790135503000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.2.0/6FvgYL7j69pr34XyfCCPQNGemJ1nK89FCnGt5UvFg596.tar.zst"),
		row(436, "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/", "0.14", "0.14.1", "G2veMusZmn6j9C9kWKES8ezNGRKUWBxRzoJgUyjeJMya", "lukewilliamboswell/roc-blueprint", 1795656797000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.14.1/G2veMusZmn6j9C9kWKES8ezNGRKUWBxRzoJgUyjeJMya.tar.zst"),
		row(649, "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/", "0.15", "0.15.0", "5giAmGTfXJEHeG1gewGLv1fCGsF8cWowLJLkk7qij9di", "lukewilliamboswell/roc-blueprint", 1796885997000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.15.0/5giAmGTfXJEHeG1gewGLv1fCGsF8cWowLJLkk7qij9di.tar.zst"),
		row(240, "github.com/lukewilliamboswell/roc-blueprint/releases/download/core-{v}/", "0.4", "0.4.0", "915JXd6z7anN5SZ4xurPAnJnKT4VQ9dd7CtYajyh9GKV", "lukewilliamboswell/roc-blueprint", 1791720139000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/core-0.4.0/915JXd6z7anN5SZ4xurPAnJnKT4VQ9dd7CtYajyh9GKV.tar.zst"),
		row(439, "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/roc-blueprint-core-", "0.14", "0.14.1", "DrVNWdAxrs7tHAAAhW8WzsaKLNVjYrwzN6NjU2p8MhWT", "lukewilliamboswell/roc-blueprint", 1795656797000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.14.1/roc-blueprint-core-DrVNWdAxrs7tHAAAhW8WzsaKLNVjYrwzN6NjU2p8MhWT.tar.zst"),
		row(650, "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/roc-blueprint-core-", "0.15", "0.15.0", "3LZtcSeC23Na88nP4nAosKB5VHAtndw6fgmZQUHd7u3r", "lukewilliamboswell/roc-blueprint", 1796885997000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.15.0/roc-blueprint-core-3LZtcSeC23Na88nP4nAosKB5VHAtndw6fgmZQUHd7u3r.tar.zst"),
		row(443, "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/roc-blueprint-sbom-", "0.14", "0.14.1", "x1SfR7rpBjw6kzc4px5kcd5mDTZQEbG1DLMB1yKCoWX", "lukewilliamboswell/roc-blueprint", 1795656797000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.14.1/roc-blueprint-sbom-x1SfR7rpBjw6kzc4px5kcd5mDTZQEbG1DLMB1yKCoWX.tar.zst"),
		row(651, "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/roc-blueprint-sbom-", "0.15", "0.15.0", "6qVbnefn9PSgtrn36qhXpdkbvhfSPAKGP1o3Nan9N2ih", "lukewilliamboswell/roc-blueprint", 1796885997000, Err(None), "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.15.0/roc-blueprint-sbom-6qVbnefn9PSgtrn36qhXpdkbvhfSPAKGP1o3Nan9N2ih.tar.zst"),
		row(656, "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/", "0.10", "0.10.1", "J6Dq7kXvGEmY7EeG4fTz5A2Zz5PNmZn2yk6qaTrqUtVY", "lukewilliamboswell/roc-signals", 1796951675000, Err(None), "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.10.1/J6Dq7kXvGEmY7EeG4fTz5A2Zz5PNmZn2yk6qaTrqUtVY.tar.zst"),
		row(652, "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/engine-", "0.10", "0.10.0", "DEgjeYswFwzf74NtPnnwgoTVc2rToDkrsjxUhHRS5nAF", "lukewilliamboswell/roc-signals", 1796883626000, Err(None), "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.10.0/engine-DEgjeYswFwzf74NtPnnwgoTVc2rToDkrsjxUhHRS5nAF.tar.zst"),
		row(655, "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/engine-", "0.10", "0.10.1", "DEgjeYswFwzf74NtPnnwgoTVc2rToDkrsjxUhHRS5nAF", "lukewilliamboswell/roc-signals", 1796951675000, Err(None), "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.10.1/engine-DEgjeYswFwzf74NtPnnwgoTVc2rToDkrsjxUhHRS5nAF.tar.zst"),
		row(657, "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/signals-", "0.10", "0.10.1", "CJi6c4xYj6Ep3GtSTSEjNfBmAhbu8JqWcADCFSrFJMGZ", "lukewilliamboswell/roc-signals", 1796951675000, Err(None), "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.10.1/signals-CJi6c4xYj6Ep3GtSTSEjNfBmAhbu8JqWcADCFSrFJMGZ.tar.zst"),
		row(197, "github.com/lukewilliamboswell/roc-fuzz/releases/download/{v}/", "0.5", "0.5.0", "9WT86CuwM7ZJBSs8iTd1jLyrUFTTiGp5hcJE63TwswGE", "lukewilliamboswell/roc-fuzz", 1793167846000, Err(None), "https://github.com/lukewilliamboswell/roc-fuzz/releases/download/0.5.0/9WT86CuwM7ZJBSs8iTd1jLyrUFTTiGp5hcJE63TwswGE.tar.zst"),
		row(362, "github.com/lukewilliamboswell/roc-fuzz/releases/download/{v}/", "0.7", "0.7.0", "HBigHQhVZWEF2EkLxpYK35u8P6UNsAmPYxpNFTxXK1Br", "lukewilliamboswell/roc-fuzz", 1795041299000, Err(None), "https://github.com/lukewilliamboswell/roc-fuzz/releases/download/0.7.0/HBigHQhVZWEF2EkLxpYK35u8P6UNsAmPYxpNFTxXK1Br.tar.zst"),
		row(474, "github.com/lukewilliamboswell/roc-star/releases/download/{v}/", "0.9", "0.9.0", "H3eSzfPVYWLuu72sYBELu47Au5orUA34FBPBfeW88qaX", "lukewilliamboswell/roc-star", 1796121706000, Err(None), "https://github.com/lukewilliamboswell/roc-star/releases/download/0.9.0/H3eSzfPVYWLuu72sYBELu47Au5orUA34FBPBfeW88qaX.tar.zst"),
		row(712, "github.com/lukewilliamboswell/roc-star/releases/download/{v}/", "0.10", "0.10.0", "HvZo5etN2kJru2755g1baLos2sRtLGWk4YAsX8k6Lokp", "lukewilliamboswell/roc-star", 1797064915000, Err(None), "https://github.com/lukewilliamboswell/roc-star/releases/download/0.10.0/HvZo5etN2kJru2755g1baLos2sRtLGWk4YAsX8k6Lokp.tar.zst"),
		row(300, "github.com/roc-lang/basic-cli/releases/download/{v}/", "0.28", "0.28.0", "2yhxoR7cZPSYbyUzPWULFw8AA6QEcdsgFNRmzu7pZbst", "roc-lang/basic-cli", 1794378368000, Err(None), "https://github.com/roc-lang/basic-cli/releases/download/0.28.0/2yhxoR7cZPSYbyUzPWULFw8AA6QEcdsgFNRmzu7pZbst.tar.zst"),
		row(325, "github.com/roc-lang/basic-cli/releases/download/{v}/", "0.28", "0.28.1", "7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr", "roc-lang/basic-cli", 1794609818000, Err(None), "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst"),
		row(725, "github.com/roc-lang/basic-cli/releases/download/{v}/", "0.29", "0.29.0", "9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC", "roc-lang/basic-cli", 1797214565000, Err(None), "https://github.com/roc-lang/basic-cli/releases/download/0.29.0/9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC.tar.zst"),
	]

	artifacts : List(Artifact.Row)
	artifacts = [
		art("6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L", Package, ["Semver", "VersionReq"], [], 8313, []),
		art("7YfABZPwJAXtLBY2vm8FqMyGAtNxncCJ65HdNKHFGNnE", Package, ["Path"], [], 3789, []),
		art("5giAmGTfXJEHeG1gewGLv1fCGsF8cWowLJLkk7qij9di", Platform, ["Config", "EnvName", "FlakeRef", "InputName"], ["arm64mac", "arm64musl", "x64mac", "x64musl", "x64win"], 6096235, [dep("core", "3LZtcSeC23Na88nP4nAosKB5VHAtndw6fgmZQUHd7u3r", "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/roc-blueprint-core-", "0.15.0", "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.15.0/roc-blueprint-core-3LZtcSeC23Na88nP4nAosKB5VHAtndw6fgmZQUHd7u3r.tar.zst", Bool.False)]),
		art("3LZtcSeC23Na88nP4nAosKB5VHAtndw6fgmZQUHd7u3r", Package, ["Activation", "BuildModel", "CycloneDx", "JsonData"], [], 139447, [dep("parser", "FZVf39nPJLaMEmchcwTU5rWtMrcipBGbGsTk3nHzvjzk", "github.com/lukewilliamboswell/roc-parser/releases/download/{v}/", "4.0.0", "https://github.com/lukewilliamboswell/roc-parser/releases/download/4.0.0/FZVf39nPJLaMEmchcwTU5rWtMrcipBGbGsTk3nHzvjzk.tar.zst", Bool.False)]),
		art("6qVbnefn9PSgtrn36qhXpdkbvhfSPAKGP1o3Nan9N2ih", App, [], [], 7061, [dep("core", "3LZtcSeC23Na88nP4nAosKB5VHAtndw6fgmZQUHd7u3r", "github.com/lukewilliamboswell/roc-blueprint/releases/download/{v}/roc-blueprint-core-", "0.15.0", "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.15.0/roc-blueprint-core-3LZtcSeC23Na88nP4nAosKB5VHAtndw6fgmZQUHd7u3r.tar.zst", Bool.False)]),
		art("J6Dq7kXvGEmY7EeG4fTz5A2Zz5PNmZn2yk6qaTrqUtVY", Platform, ["Base64", "Clipboard", "Engine", "FileType"], ["arm64mac", "wasm32", "x64mac", "x64musl", "x64win"], 1883481, [dep("cbor", "J3xX4n61WoMZKK3tdWTnZBdKaVbi8SvXvmtC5i3qDAER", "github.com/lukewilliamboswell/roc-cbor/releases/download/{v}/", "0.6.3", "https://github.com/lukewilliamboswell/roc-cbor/releases/download/0.6.3/J3xX4n61WoMZKK3tdWTnZBdKaVbi8SvXvmtC5i3qDAER.tar.zst", Bool.False), dep("engine", "DEgjeYswFwzf74NtPnnwgoTVc2rToDkrsjxUhHRS5nAF", "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/engine-", "0.10.1", "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.10.1/engine-DEgjeYswFwzf74NtPnnwgoTVc2rToDkrsjxUhHRS5nAF.tar.zst", Bool.False), dep("parser", "822J9njyNR1vgyX1KG4ck496dBx3AnLfvn2zHXn15Ksw", "github.com/lukewilliamboswell/roc-parser/releases/download/{v}-rc.5/", "6.0.0", "https://github.com/lukewilliamboswell/roc-parser/releases/download/6.0.0-rc.5/822J9njyNR1vgyX1KG4ck496dBx3AnLfvn2zHXn15Ksw.tar.zst", Bool.False), dep("unicode", "AJfFMmhvmbgn7THAF1E1sofC3dZaVWPFmVV7GH8Bc7k7", "github.com/roc-lang/unicode/releases/download/{v}/", "4.3.3", "https://github.com/roc-lang/unicode/releases/download/4.3.3/AJfFMmhvmbgn7THAF1E1sofC3dZaVWPFmVV7GH8Bc7k7.tar.zst", Bool.False)]),
		art("DEgjeYswFwzf74NtPnnwgoTVc2rToDkrsjxUhHRS5nAF", Package, ["Engine", "EngineHost", "EngineMarkup", "Layout"], [], 295543, [dep("cbor", "J3xX4n61WoMZKK3tdWTnZBdKaVbi8SvXvmtC5i3qDAER", "github.com/lukewilliamboswell/roc-cbor/releases/download/{v}/", "0.6.3", "https://github.com/lukewilliamboswell/roc-cbor/releases/download/0.6.3/J3xX4n61WoMZKK3tdWTnZBdKaVbi8SvXvmtC5i3qDAER.tar.zst", Bool.False), dep("parser", "822J9njyNR1vgyX1KG4ck496dBx3AnLfvn2zHXn15Ksw", "github.com/lukewilliamboswell/roc-parser/releases/download/{v}-rc.5/", "6.0.0", "https://github.com/lukewilliamboswell/roc-parser/releases/download/6.0.0-rc.5/822J9njyNR1vgyX1KG4ck496dBx3AnLfvn2zHXn15Ksw.tar.zst", Bool.False)]),
		art("CJi6c4xYj6Ep3GtSTSEjNfBmAhbu8JqWcADCFSrFJMGZ", Package, ["Signals"], [], 159896, [dep("cli", "7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr", "github.com/roc-lang/basic-cli/releases/download/{v}/", "0.28.1", "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst", Bool.True)]),
		art("HBigHQhVZWEF2EkLxpYK35u8P6UNsAmPYxpNFTxXK1Br", Platform, ["Arbitrary", "Fuzz", "Target"], ["arm64mac", "x64musl"], 2259070, []),
		art("HvZo5etN2kJru2755g1baLos2sRtLGWk4YAsX8k6Lokp", Platform, ["Arbitrary", "Bench", "Fuzz", "Health"], ["arm64mac", "x64mingw", "x64musl"], 15119334, [dep("sat", "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu", "github.com/lukewilliamboswell/rocsat/releases/download/{v}/", "0.0.2", "https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu.tar.zst", Bool.False)]),
		art("9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC", Platform, ["Cmd", "Duration", "Env", "File"], ["arm64mac", "arm64musl", "x64mac", "x64musl", "x64win"], 23916789, [dep("http", "6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS", "github.com/roc-lang/http/releases/download/{v}/", "1.0.0", "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst", Bool.False)]),
	]
}
