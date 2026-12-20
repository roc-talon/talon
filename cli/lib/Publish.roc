import records.Compat
import records.Problem
import records.Release
import Compiler
import Db
import Fail
import Github
import AppName
import Ident
import Index
import Release as Header
import JsonDoc
import PinOrder
import ProbeShare
import QueueSend
import Registry

## `tln publish`, part A (slice 221; CLI 1 R-CM13, R-PUB1 to R-PUB3; Registry R-AP8, R-AP26, R-AP27, R-AP34, R-AP71, R-TP2, R-TP17, R-PU2, R-PU5; Resolution R-PB5; CLI 3 R-E6). Pure decisions. The command code is `PublishFlow`.
## Reuse, no second copy: `Registry.headers` (the headers of the request), `Registry.refuse` (the answer of an error: kind, `details`), `Registry.no_answer`, `Registry.retry_after_of` (the value of `Retry-After`),
## `Index` (the candidate of one release: R-DI3 to R-DI5; the code agent may expose its private asset reader), `Github.rate_limit` and `Github.rate_limit_failure` (R-DI13, R-RG3), `Github.status_failure`,
## `records.Compat.encode_publish` (R-AP71), `records.Release.decode` (the answer of R-AP8), `Db.Query` `FactsOf` (slice 217), `Fx.sleep!`.
##
## All texts are proposals for the review (R-OUT2, TW24), except the three of CLI 3 R-E6 (see `failure`) and the one of R-PUB3.
Publish :: [].{

	## What the job gives (R-PUB1). `tag` has no `refs/tags/`.
	Job : { owner : Str, repo : Str, tag : Str }

	## The OIDC variables of GitHub Actions (R-TP2): the request URL and the request token.
	Oidc : { url : Str, token : Str }

	## The answer of the GitHub API (`Fx.http_get!`) or of `Fx.http_send!`.
	Reply : QueueSend.Reply

	## A request of `Fx.http_send!`.
	Request : { method : [Get, Post, Put, Delete], url : Str, headers : List((Str, Str)), body : Str, timeout_s : U64 }

	## One fact of the `compat` member (R-AP71): `result` is the word of `Db.outcome_word`. Same shape as `records.Compat.Fact`.
	Fact : { nightly : Str, target : Str, result : Str, error_digest : Try(Str, [None]) }

	## R-PUB1, Registry R-AP27: `GITHUB_REPOSITORY` (`owner/repo`) and `GITHUB_REF` of the environment, no request. Checks in this order, each failure is kind `Usage` (exit 2):
	##
	## | Case | Message (proposal) |
	## | --- | --- |
	## | `GITHUB_REPOSITORY` missing or empty | `GITHUB_REPOSITORY is not set or is empty. tln publish runs in a GitHub Actions job.` |
	## | `GITHUB_REF` missing or empty | `GITHUB_REF is not set or is empty. tln publish runs in a GitHub Actions job.` |
	## | `GITHUB_REF` does not start with `refs/tags/` (`refs/heads/main`, `refs/pull/1/merge`) | `GITHUB_REF is <ref>, not a tag. The job must run on a tag: tln publish registers the release of the tag.` |
	##
	## | `GITHUB_REPOSITORY` is not 2 non-empty parts split by one `/`, each of ASCII letters, digits, `.`, `_`, `-` (R-PUB4 item 5) | `GITHUB_REPOSITORY is <value>, not of the form owner/repo.` |
	## | the tag has a byte that is not a letter, a digit, `.`, `_`, `-`, `+` or `~` (R-PUB4 item 8) | `the tag <tag> is not one safe part of an asset URL: use letters, digits, . _ - + ~. Name the tag with a version.` |
	##
	## An empty value is the same as no value. The checks run in the order of the table, so a bad repository comes before the ref.
	job : List((Str, Str)) -> Try(Publish.Job, Fail)
	job = |env| {
		repository = Publish.env_var(env, "GITHUB_REPOSITORY")
		repo_text = match repository {
			Ok(text) => text
			Err(Unset) => return Err(Fail.new(Usage, "GITHUB_REPOSITORY is not set or is empty. tln publish runs in a GitHub Actions job."))
		}
		parts = repo_text.split_on("/")
		bad_repo = Fail.new(Usage, "GITHUB_REPOSITORY is ${repo_text}, not of the form owner/repo.")
		if parts.len() != 2 {
			return Err(bad_repo)
		}
		owner = parts.first() ?? ""
		repo = parts.last() ?? ""
		if !Publish.safe_name(owner, "._-") or !Publish.safe_name(repo, "._-") {
			return Err(bad_repo)
		}
		ref = match Publish.env_var(env, "GITHUB_REF") {
			Ok(text) => text
			Err(Unset) => return Err(Fail.new(Usage, "GITHUB_REF is not set or is empty. tln publish runs in a GitHub Actions job."))
		}
		if !ref.starts_with("refs/tags/") {
			return Err(Fail.new(Usage, "GITHUB_REF is ${ref}, not a tag. The job must run on a tag: tln publish registers the release of the tag."))
		}
		tag = ref.drop_prefix("refs/tags/")
		if !Publish.safe_name(tag, "._-+~") {
			return Err(Fail.new(Usage, "the tag ${tag} is not one safe part of an asset URL: use letters, digits, . _ - + ~. Name the tag with a version."))
		}
		Ok({ owner, repo, tag })
	}

	## R-TP2, R-AP27: `ACTIONS_ID_TOKEN_REQUEST_URL` and `ACTIONS_ID_TOKEN_REQUEST_TOKEN` of the environment (an empty value is no value). No request. A missing one is kind `Usage` (exit 2). The URL is checked first.
	## Message (proposal): `tln publish needs an OIDC token, and <NAME> is not set. In a GitHub Actions job, set permissions: id-token: write.` with `<NAME>` the first missing variable. The message names `id-token: write` (R-AP27).
	oidc : List((Str, Str)) -> Try(Publish.Oidc, Fail)
	oidc = |env| {
		url = match Publish.env_var(env, "ACTIONS_ID_TOKEN_REQUEST_URL") {
			Ok(text) => text
			Err(Unset) => return Err(Publish.no_oidc("ACTIONS_ID_TOKEN_REQUEST_URL"))
		}
		token_text = match Publish.env_var(env, "ACTIONS_ID_TOKEN_REQUEST_TOKEN") {
			Ok(text) => text
			Err(Unset) => return Err(Publish.no_oidc("ACTIONS_ID_TOKEN_REQUEST_TOKEN"))
		}
		Ok({ url, token: token_text })
	}

	## R-DI2 (R-PUB2): `<api>/repos/<owner>/<repo>/releases/tags/<tag>`, the parts as they are (the tag is one safe part: `job`, Q514).
	release_url : { api : Str, owner : Str, repo : Str, tag : Str } -> Str
	release_url = |input| "${input.api}/repos/${input.owner}/${input.repo}/releases/tags/${input.tag}"

	## R-PUB2, R-DI3, R-DI4, R-DI5, R-DI13: the asset URL (`Ok`) from the answer of `release_url`. `now` is for the rate limit time (`Github.rate_limit`).
	##
	## | Answer | Result |
	## | --- | --- |
	## | `Ok` 200 with a release that has one `<hash>.tar.zst` asset (base58 of 32 bytes) and is not a draft, not a prerelease, and `Ident.of_url(asset URL)` is `Ok` | `Ok(<browser_download_url>)` |
	## | 404 | `Usage`: `<owner>/<repo> has no release for the tag <tag>. Create the release and upload the package first, then run tln publish.` |
	## | draft | `Usage`: `the release <tag> of <owner>/<repo> is a draft. A draft is not published: publish the release first.` |
	## | prerelease | `Usage`: `the release <tag> of <owner>/<repo> is a prerelease. A prerelease is not used.` |
	## | no package asset (also an asset with another name) | `Usage`: `the release <tag> of <owner>/<repo> has no <hash>.tar.zst asset. The upload must run before tln publish.` |
	## | 2 or more package assets | `Usage`: `the release <tag> of <owner>/<repo> has 2 package assets (<hash>, <hash>). A release has one.` (the number and the hashes in the order of the assets) |
	## | the asset URL has no readable version (`Ident.of_url` is `Err`) | `Usage`: `the asset URL <url> has no version X.Y.Z that tln can read. Name the tag with a version.` |
	## | the tag has text after `X.Y.Z` that is not a semver pre-release (`Ident.tag_kind` is `Refused`, slice 281a, R-DI5) | `Usage`: `the release <tag> of <owner>/<repo> has the text '<rest>' after its version. Only a semver pre-release (-rc1, -beta.2) can follow X.Y.Z.` |
	## | rate limit (403 or 429 with `x-ratelimit-remaining: 0` or `retry-after`) | `Github.rate_limit_failure` (kind `Network`, 15) |
	## | 5xx, a body that is not a release object, another status | `Network` (15): `Github.status_failure` (`GitHub answered <status> for <url>`), with `url` = `release_url` |
	## | `Err(Timeout)`, `Err(Failed(text))` | `Network` (15): `cannot reach <url>: <why>. Try again later.` (`why` is `no answer in 20 s` or the text) |
	asset : { api : Str, owner : Str, repo : Str, tag : Str, now : U64, reply : Publish.Reply } -> Try(Str, Fail)
	asset = |input| {
		name = "${input.owner}/${input.repo}"
		other = Github.status_failure({ url: Publish.release_url({ api: input.api, owner: input.owner, repo: input.repo, tag: input.tag }), status: 200 })
		pairs = Publish.release_pairs_of(input)?
		found = Index.assets_of(pairs)
		match found {
			[] => Err(Fail.new(Usage, "the release ${input.tag} of ${name} has no <hash>.tar.zst asset. The upload must run before tln publish."))
			[one] => checked_url(input, pairs, one.name, other)
			_ => Err(Fail.new(Usage, "the release ${input.tag} of ${name} has ${found.len().to_str()} package assets (${Str.join_with(found.map(|a| a.hash), ", ")}). A release has one."))
		}
	}

	## Slice 279b (R-PUB2, R-DI4, Q664 (6), Q279-8): the URL of each package of the release (one for each prefix and one bare), in the order of the assets. The failures of `asset`
	## stay, but 2 package assets of 2 prefixes are 2 packages. 2 or more assets of one prefix stop the whole publish (before the token), text P9 (TW24):
	## `the release <tag> of <owner>/<repo> has <n> package assets with the prefix <prefix> (<hash>, <hash>). A release has one for each prefix.` (bare: `with no prefix`).
	## A name that a URL must percent-encode is not a package asset (Q279-9), with no warning here.
	assets : { api : Str, owner : Str, repo : Str, tag : Str, now : U64, reply : Publish.Reply } -> Try(List(Str), Fail)
	assets = |input| {
		name = "${input.owner}/${input.repo}"
		other = Github.status_failure({ url: Publish.release_url({ api: input.api, owner: input.owner, repo: input.repo, tag: input.tag }), status: 200 })
		pairs = Publish.release_pairs_of(input)?
		found = Index.assets_of(pairs)
		if found.is_empty() {
			return Err(Fail.new(Usage, "the release ${input.tag} of ${name} has no <hash>.tar.zst asset. The upload must run before tln publish."))
		}
		prefixes = found.fold([], |seen, a| if (seen.contains(a.prefix)) seen else seen.append(a.prefix))
		for prefix in prefixes {
			same = found.keep_if(|a| a.prefix == prefix)
			if same.len() > 1 {
				which = if (prefix.is_empty()) "with no prefix" else "with the prefix ${prefix}"
				return Err(Fail.new(Usage, "the release ${input.tag} of ${name} has ${same.len().to_str()} package assets ${which} (${Str.join_with(same.map(|a| a.hash), ", ")}). A release has one for each prefix."))
			}
		}
		found.map_try(|a| checked_url(input, pairs, a.name, other))
	}

	# ---- Slice 313b (docs/slices/313-app-beside-platform.md section 9.3, J18 to J20): a prefix with 2 bundles, one an app. Stubs: the code agent writes the bodies (TW18). ----

	## J18: one item of the plan, in the order of the first asset of each prefix. `One(url)`: one bundle for the prefix. `Pair`: exactly 2 bundles of the prefix (`first` and `second` are their URLs, in asset order).
	Planned : [One(Str), Pair({ prefix : Str, first : Str, second : Str })]

	## J19: the read of one bundle. `Fault(fail)`: a failure of kind `Network` (exit 15). `Unreadable(why)`: each other failure (`Integrity`, `Input`, `Environment`).
	KindRead : [Read([App, Package, Platform]), Unreadable(Str), Fault(Fail)]

	## J18 (R-PUB2, R-DI4): as `Publish.assets`, but a prefix with exactly 2 package assets is a `Pair`, not a failure. 3 or more of a prefix stop the whole publish with the text P9 of `assets`.
	## The failures that come before (no release, a draft, no asset, a bad URL or tag) are those of `assets`. Before the token request.
	plan : { api : Str, owner : Str, repo : Str, tag : Str, now : U64, reply : Publish.Reply } -> Try(List(Publish.Planned), Fail)
	plan = |input| {
		name = "${input.owner}/${input.repo}"
		other = Github.status_failure({ url: Publish.release_url({ api: input.api, owner: input.owner, repo: input.repo, tag: input.tag }), status: 200 })
		pairs = Publish.release_pairs_of(input)?
		found = Index.assets_of(pairs)
		if found.is_empty() {
			return Err(Fail.new(Usage, "the release ${input.tag} of ${name} has no <hash>.tar.zst asset. The upload must run before tln publish."))
		}
		prefixes = found.fold([], |seen, a| if (seen.contains(a.prefix)) seen else seen.append(a.prefix))
		for prefix in prefixes {
			same = found.keep_if(|a| a.prefix == prefix)
			if same.len() > 2 {
				return Err(Publish.many_assets(input.tag, name, prefix, same.map(|a| a.hash)))
			}
		}
		prefixes.map_try(
			|prefix| match found.keep_if(|a| a.prefix == prefix) {
				[a, b] => Ok(Pair({ prefix, first: checked_url(input, pairs, a.name, other)?, second: checked_url(input, pairs, b.name, other)? }))
				[one] => Ok(One(checked_url(input, pairs, one.name, other)?))
				_ => Err(Fail.new(Internal, "a prefix of the release has no package asset"))
			},
		)
	}

	## P9 (TW24): the failure of 2 or more package assets of one prefix. `which` is `with no prefix` or `with the prefix <prefix>`.
	many_assets : Str, Str, Str, List(Str) -> Fail
	many_assets = |tag, name, prefix, hashes| {
		which = if (prefix.is_empty()) "with no prefix" else "with the prefix ${prefix}"
		Fail.new(Usage, "the release ${tag} of ${name} has ${hashes.len().to_str()} package assets ${which} (${Str.join_with(hashes, ", ")}). A release has one for each prefix.")
	}

	## J19: `Ok(release)` is `Read(release.kind)`. `Err(fail)` of kind `Network` is `Fault(fail)`. Each other kind is `Unreadable(fail.message)`.
	read_of : Try(Header, Fail) -> Publish.KindRead
	read_of = |result| match result {
		Ok(release) => Read(release.kind)
		Err(fail) => match fail.kind {
			Network => Fault(fail)
			_ => Unreadable(fail.message)
		}
	}

	## J20 (J2): only `Read(_)` is true: after `Unreadable` or `Fault` of the first bundle, the flow reads no second bundle.
	needs_second : Publish.KindRead -> Bool
	needs_second = |first| match first {
		Read(_) => Bool.True
		_ => Bool.False
	}

	## J20: the URL of the package of a pair (`Ok`), or the failure. One app and one non-app: `Ok(url of the non-app)`. 2 non-apps or 2 apps: `Usage` with the text P9 of `assets`
	## (`... has 2 package assets with the prefix <p> (<hash>, <hash>). A release has one for each prefix.`, bare: `with no prefix`). `first` `Unreadable(why)`, or `second` `Unreadable(why)` after a `first` that was read: `Usage`:
	## `the release <tag> of <owner>/<repo> has 2 package assets <which>, and <file name> cannot be read: <why>. A release has one for each prefix.` (`<which>` as in P9; the name is of the bundle that failed).
	## A `Fault(fail)` of either read: `Err(fail)` (kind `Network`, exit 15). The first bundle decides first.
	settle : { tag : Str, owner : Str, repo : Str, pair : { prefix : Str, first : Str, second : Str }, first : Publish.KindRead, second : Publish.KindRead } -> Try(Str, Fail)
	settle = |input| {
		name = "${input.owner}/${input.repo}"
		file_of = |url| url.split_on("/").last() ?? ""
		hash_of = |url| file_of(url).drop_prefix(input.pair.prefix).drop_suffix(".tar.zst")
		unreadable = |url, why| {
			which = if (input.pair.prefix.is_empty()) "with no prefix" else "with the prefix ${input.pair.prefix}"
			Fail.new(Usage, "the release ${input.tag} of ${name} has 2 package assets ${which}, and ${file_of(url)} cannot be read: ${why}. A release has one for each prefix.")
		}
		match input.first {
			Fault(fail) => Err(fail)
			Unreadable(why) => Err(unreadable(input.pair.first, why))
			Read(a) => match input.second {
				Fault(fail) => Err(fail)
				Unreadable(why) => Err(unreadable(input.pair.second, why))
				Read(b) => if a == App and b != App {
					Ok(input.pair.second)
				} else if a != App and b == App {
					Ok(input.pair.first)
				} else {
					Err(Publish.many_assets(input.tag, name, input.pair.prefix, [hash_of(input.pair.first), hash_of(input.pair.second)]))
				}
			}
		}
	}

	# ---- Slice 314c2b (docs/slices/314c2b-publish-yank-audit.md, Design Q724, rule N17). Stubs: the code agent writes the bodies (TW18). ----

	## N17: one write of `tln publish`. `url` is the asset URL. `app` is true for the URL of the app of a pair whose kind was read (so the API check of R-PUB4 item 13 does not run for it).
	Write : { url : Str, is_app : Bool }

	## N17, N3, N4 (the writes of one pair, instead of `settle`): the same failures as `settle` (a fault, an unreadable bundle, 2 apps, 2 non-apps), and the same non-app URL. With no file prefix (`pair.prefix` is empty) and one app: 2 writes, the non-app first, then the app (`is_app: True`),
	## whatever the order of the assets. With a file prefix: one write, the non-app (N4: the registry refuses the app of a pair with a real prefix, and 313 keeps only the package). `settle` stays for the old tests.
	writes : { tag : Str, owner : Str, repo : Str, pair : { prefix : Str, first : Str, second : Str }, first : Publish.KindRead, second : Publish.KindRead } -> Try(List(Publish.Write), Fail)
	writes = |input| {
		url = Publish.settle(input)?
		# `settle` is good only when exactly one of the 2 assets is an app: the other URL is that app.
		app_url = if (url == input.pair.first) input.pair.second else input.pair.first
		if input.pair.prefix.is_empty() {
			Ok([{ url, is_app: Bool.False }, { url: app_url, is_app: Bool.True }])
		} else {
			Ok([{ url, is_app: Bool.False }])
		}
	}

	## N17, N10, N12 (the name in the result line): the part after `owner/` of the name of a release that `tln publish` made. `body` is the answer of the registry (`records.Release.decode`). When the row is a derived row (N10: the last segment of `group` is a file prefix, and the last segment of `url` is `<hash>.tar.zst`),
	## the part is the name of the group (N12: `joy/joy` for the group `github.com/niclas-ahden/joy/releases/download/{v}/joy-`). Any other row, and a body that does not decode: `fallback` (the part that `Ident.of_url` gave: `repo`, or `repo/<shown>` for a real prefix).
	named : { owner : Str, fallback : Str, body : Str } -> Str
	named = |input| match Release.decode(input.body) {
		Err(_) => input.fallback
		Ok(row) => {
			file_prefix = Ident.of_url(row.url).map_ok(|ident| ident.prefix)
			match (file_prefix, AppName.row_name(row)) {
				(Ok(""), Ok(full)) => Str.join_with(full.split_on("/").drop_first(1), "/")
				_ => input.fallback
			}
		}
	}

	## The release object of the answer of `release_url` (the failure rows of `asset` before the asset rows).
	release_pairs_of : { api : Str, owner : Str, repo : Str, tag : Str, now : U64, reply : Publish.Reply } -> Try(List((Str, JsonDoc)), Fail)
	release_pairs_of = |input| {
		url = Publish.release_url({ api: input.api, owner: input.owner, repo: input.repo, tag: input.tag })
		reply = match input.reply {
			Ok(found) => found
			Err(Timeout) => return Err(Publish.unreachable(url, "no answer in 20 s"))
			Err(Failed(why)) => return Err(Publish.unreachable(url, why))
		}
		match Github.rate_limit({ status: reply.status, headers: reply.headers, now: input.now }) {
			Ok(limit) => return Err(Github.rate_limit_failure({ reset: limit.reset }))
			Err(NotLimited) => {}
		}
		name = "${input.owner}/${input.repo}"
		if reply.status == 404 {
			return Err(Fail.new(Usage, "${name} has no release for the tag ${input.tag}. Create the release and upload the package first, then run tln publish."))
		}
		other = Github.status_failure({ url, status: reply.status })
		if reply.status != 200 {
			return Err(other)
		}
		pairs = match JsonDoc.parse(reply.body) {
			Ok(Obj(found)) => found
			_ => return Err(other)
		}
		if Publish.flag(pairs, "draft") {
			return Err(Fail.new(Usage, "the release ${input.tag} of ${name} is a draft. A draft is not published: publish the release first."))
		}
		if Publish.flag(pairs, "prerelease") {
			return Err(Fail.new(Usage, "the release ${input.tag} of ${name} is a prerelease. A prerelease is not used."))
		}
		Ok(pairs)
	}

	## R-TP2, R-TP17: the request of the OIDC token. `GET <oidc.url>&audience=<origin>`: `origin` is the base URL form (R-TP17), percent-encoded with `Registry.encode` (Q513, R-PUB4 item 7): `http://127.0.0.1:9` gives `http%3A%2F%2F127.0.0.1%3A9`. One header, in this
	## text: `Authorization: bearer <oidc.token>` (the word `bearer` in lower case, as R-TP2 writes it). `timeout_s` 20 (R-DA9).
	token_request : { oidc : Publish.Oidc, origin : Str } -> Publish.Request
	token_request = |input| {
		method: Get,
		url: "${input.oidc.url}&audience=${Registry.encode(input.origin)}",
		headers: [("Authorization", "bearer ${input.oidc.token}")],
		body: "",
		timeout_s: 20,
	}

	## R-TP2: the JWT from the answer of the token request. A 200 whose body is a JSON object with a text member `value` (the form of GitHub, not in the design: Q9) gives `Ok(value)`.
	## A 401 or a 403 is kind `Usage` (exit 2, Q515, R-PUB4 item 7): `the GitHub OIDC token request was refused (<status>). The job needs permissions: id-token: write.` Any other answer (another status such as 429 or 5xx, a body that is not JSON or has no text `value`, no answer)
	## is kind `Network` (15): `the GitHub OIDC token request failed: <why>` with `<why>` = `answered <status>`, `the answer has no token` or the text of the failure (`no answer in 20 s`). The token is in no message.
	token : Publish.Reply -> Try(Str, Fail)
	token = |reply| {
		failed = |why| Fail.new(Network, "the GitHub OIDC token request failed: ${why}")
		got = match reply {
			Ok(found) => found
			Err(Timeout) => return Err(failed("no answer in 20 s"))
			Err(Failed(why)) => return Err(failed(why))
		}
		if got.status == 401 or got.status == 403 {
			return Err(Fail.new(Usage, "the GitHub OIDC token request was refused (${got.status.to_str()}). The job needs permissions: id-token: write."))
		}
		if got.status != 200 {
			return Err(failed("answered ${got.status.to_str()}"))
		}
		match JsonDoc.parse(got.body) {
			Ok(Obj(pairs)) => match pairs.find_first(|(key, _)| key == "value") {
				Ok((_, Text(jwt))) if !jwt.is_empty() => Ok(jwt)
				_ => Err(failed("the answer has no token"))
			}
			_ => Err(failed("the answer has no token"))
		}
	}

	## R-PU5, R-AP71, R-PB5: the facts of the `compat` member, from all stored rows (`Db.Query` `FactsOf`). A row goes when its `closure` is empty (a unit check, R-P4) and its `target` is `any` (R-AP71: another
	## target is 400). Each outcome goes (`pass`, `fail`, `hang`, `crash`: R-AP71 `result`). A row of another `hash` is ignored. `error_digest` is `Err(None)` (null) for each fact (Q509).
	## `list` is sorted by `nightly` (text order, the oldest tag first). More than 500 facts (Q510, R-PUB4 item 4): `list` has the 500 facts of the newest nightlies (the largest tags) and `warning` is
	## `Ok("sent 500 of <n> facts for <hash>: the registry takes at most 500 for a publish")` with `<n>` the number of facts that can go; else `Err(None)`.
	##
	## Slice 269a1 (R-PUB3, R-CH16, B1), slice 269d3 (B10, RQ16 (b), Q672 (2)): only a fact whose compiler is an official nightly tag or a release `X.Y.Z` goes (`Publish.goes`: the tag form, no check of a list). A fact on a prerelease, a `git-`, `link-` or `copy-` build or a user-channel build stays local, and does not count for the 500 limit.
	## Slice 269d3 (Q269d3-2 (b)): over 500 facts, all release facts stay in `list`, and the facts of the oldest nightlies (the smallest tags) are dropped first. `list` keeps the text order.
	##
	## Slice 277c (A19, Q277c-3 (b), R-AP71): `listed` are the tags of the registry compiler list of the run (`GET /v1/toolchains`). A fact on a `-safe` twin goes when `listed` has the twin (`PinOrder.same_id`: either tag form).
	## No `listed` (no list read): no twin fact goes.
	facts : { hash : Str, stored : List(Db.Fact), listed ?: List(Str) } -> { list : List(Publish.Fact), warning : Try(Str, [None]) }
	facts = |input| {
		listed = input.?listed ?? []
		mine = Publish.units({ hash: input.hash, stored: input.stored }).keep_if(|f| Publish.goes(f.nightly, listed))
		sorted = mine.sort_with(|a, b| ProbeShare.by_text(a.nightly, b.nightly))
		count = sorted.len()
		wire = |f| { nightly: f.nightly, target: f.target, result: Db.outcome_word(f.outcome), error_digest: Err(None) }
		if count > Publish.max_facts {
			var $left = count - Publish.max_facts
			var $kept = []
			for f in sorted {
				if $left > 0 and Compiler.kind(f.nightly) != Release {
					$left = $left - 1
				} else {
					$kept = $kept.append(f)
				}
			}
			{
				list: $kept.take_last(Publish.max_facts).map(wire),
				warning: Ok("sent ${Publish.max_facts.to_str()} of ${count.to_str()} facts for ${input.hash}: the registry takes at most ${Publish.max_facts.to_str()} for a publish"),
			}
		} else {
			{ list: sorted.map(wire), warning: Err(None) }
		}
	}

	## Slice 269d3 (R-PUB3, R-AP71, RQ16 (b), Q672 (2)): a stored unit fact on `id` goes to the registry: `id` is a nightly tag or a release `X.Y.Z` (`Compiler.is_official`), or a `-safe` twin that `listed` has (`twin_listed`).
	goes : Str, List(Str) -> Bool
	goes = |id, listed| Compiler.is_official(id) or Publish.twin_listed(id, listed)

	## R-AP8, R-AP26, R-AP45, R-AP71, R-PUB3: `POST <origin>/v1/releases`. Headers, in this order: `Registry.headers({ version, body: Json })` (`User-Agent`, `Content-Type`), then `Authorization: Bearer <token>`.
	## The body is `Compat.encode_publish({ url, compat })`: `compat` is `Ok(facts)` for at least one fact, and `Err(None)` (the member is left out) for no fact (R-PUB3). `timeout_s` 20 (R-DA9, Q511).
	request : { origin : Str, version : Str, token : Str, url : Str, facts : List(Publish.Fact) } -> Publish.Request
	request = |input| {
		compat = if (input.facts.is_empty()) Err(None) else Ok(input.facts)
		{
			method: Post,
			url: "${input.origin}/v1/releases",
			headers: Registry.headers({ version: input.version, body: Json }).append(("Authorization", "Bearer ${input.token}")),
			body: Compat.encode_publish({ url: input.url, compat }),
			timeout_s: 20,
		}
	}

	## Slice 277c (Q277c-3 (b)): true when `id` is a `-safe` twin and `listed` has it (either tag form).
	twin_listed : Str, List(Str) -> Bool
	twin_listed = |id, listed| PinOrder.plain_of(id).is_ok() and listed.any(|one| PinOrder.same_id(one, id))

	## Slice 277c (Q277c-3 (b)): the number of stored unit facts of `hash` on a `-safe` twin that `listed` does not have.
	unlisted : { hash : Str, stored : List(Db.Fact), listed : List(Str) } -> U64
	unlisted = |input| Publish.units({ hash: input.hash, stored: input.stored }).keep_if(|f| PinOrder.plain_of(f.nightly).is_ok() and !Publish.twin_listed(f.nightly, input.listed)).len()

	## R-PU5, R-AP71: the stored unit facts of the hash (closure empty, target `any`), before the filter of slice 269a1.
	units : { hash : Str, stored : List(Db.Fact) } -> List(Db.Fact)
	units = |input| input.stored.keep_if(|f| f.hash == input.hash and f.closure.is_empty() and f.target == "any")

	## Slice 269a1 (B1, TW24 proposal): the text about the unit facts that stay local. `stored` is the number of `units`, `sent` the number that the filter of `facts` keeps (before the 500 limit).
	## No stored fact, or all sent: `Err(None)`. None sent: a `Warning`. Else a `Note`.
	## Slice 277c (Q277c-3 (b), TW24 proposal): `unlisted` is the number of stored twin facts that the registry list does not have. Above 0 the reasons end with `, or a -safe build that the registry list does not have`.
	skipped : { hash : Str, sent : U64, stored : U64, unlisted ?: U64 } -> Try({ kind : [Note, Warning], text : Str }, [None])
	skipped = |x| {
		why = if (x.?unlisted ?? 0) > 0 {
			"a compiler that the registry does not take: a prerelease, a link, git or copy build, a user channel build, or a -safe build that the registry list does not have."
		} else {
			"a compiler that the registry does not take: a prerelease, a link, git or copy build, or a user channel build."
		}
		if x.stored == 0 or x.sent >= x.stored {
			Err(None)
		} else if x.sent == 0 {
			Ok({ kind: Warning, text: "none of the ${x.stored.to_str()} facts for ${x.hash} was sent. They are on ${why}" })
		} else {
			Ok({ kind: Note, text: "${x.sent.to_str()} of ${x.stored.to_str()} facts for ${x.hash} were sent. The other ${(x.stored - x.sent).to_str()} are on ${why}" })
		}
	}

	## R-PUB3 (the text is the design text): `no probe facts for <hash>: run tln probe --range <bundle file> before tln publish`. The command prints it on stderr as `warning: <text>` (proposal) when `facts` is empty.
	no_facts : Str -> Str
	no_facts = |hash| "no probe facts for ${hash}: run tln probe --range <bundle file> before tln publish"

	## Q517, R-PUB4 item 10: the warning for a `compat.db` that is busy or cannot be read (a newer format is exit 19, not this): `compat.db could not be read (<cause>): publishing with no probe facts`. `cause` is `busy` for `Busy`, the text for `Failed(text)`.
	## The command prints it as `warning: <text>` on stderr, once, and then sends the body with no `compat` member. It does not print the `no_facts` warning too.
	unread : Str -> Str
	unread = |cause| "compat.db could not be read (${cause}): publishing with no probe facts"

	## Q508, R-PUB4 items 1, 2: `--offline` is kind `Network` (exit 15), no request: `tln publish needs the network: --offline sends no request` (proposal; as `ProbeShare.offline`).
	offline : {} -> Fail
	offline = |_none| Fail.new(Network, "tln publish needs the network: --offline sends no request")

	## Q508, R-PUB4 item 2: an operand is kind `Usage` (exit 2): `tln publish takes no argument: '<operand>'` (the first operand). No operand is `Ok({})`.
	operand : List(Str) -> Try({}, Fail)
	operand = |operands| match operands {
		[] => Ok({})
		[first, ..] => Err(Fail.new(Usage, "tln publish takes no argument: '${first}'"))
	}

	## R-AP34, R-E6: what to do after one answer. `retries` is the number of waits done so far (0 for the first answer). `renewed` is true when a new token was already fetched after a 401.
	##
	## | Answer | Result |
	## | --- | --- |
	## | `Ok` with status 200 or 201 | `Done` |
	## | `Ok` 401 and `renewed` is false | `Renew`: a new token (R-TP2), the request again, no wait (and `retries` does not change) |
	## | 429, a 5xx, `Err(Timeout)`, `Err(Failed(_))` and `retries` is below 3 | `Wait(ms)` and then the request again. `ms` is the `Retry-After` of the answer when it is a whole number of seconds (at most 60 s: a larger value gives 60000, and 0 gives 0; Q519, R-PUB4 item 12), else the schedule 2000, 8000, 30000 for `retries` 0, 1, 2 |
	## | the same and `retries` is 3 | `Stop` |
	## | any other answer (a 4xx, a second 401, 3xx, 202, ...) | `Stop` |
	next : { retries : U64, renewed : Bool, reply : Publish.Reply } -> [Done, Renew, Wait(U64), Stop]
	next = |input| match input.reply {
		Ok(got) => if got.status == 200 or got.status == 201 {
			Done
		} else if got.status == 401 and !input.renewed {
			Renew
		} else if got.status == 429 or (got.status >= 500 and got.status <= 599) {
			Publish.wait(input.retries, Registry.retry_after_of(got.headers))
		} else {
			Stop
		}
		Err(_) => Publish.wait(input.retries, "")
	}

	## R-E6, R-AP22, R-J7, R-AP34 (CLI 3 example text): the failure after `Stop`. `tries` is the number of requests that were sent (1 to 4). `Registry.refuse` with `method: Post` and `retry_after` gives the kind, the `details` and the
	## message. For a status with problem details the message changes in 3 cases (the texts of the CLI 3 R-E6 example, a proposal there):
	##
	## | Case | Message |
	## | --- | --- |
	## | 409 or 403 or any status, type `/errors/label-conflict` | `<detail> (/errors/label-conflict). The tag was released again. Release a new version.` |
	## | type `/errors/forbidden` | `<detail> (/errors/forbidden). Run tln publish in a job for the tag.` |
	## | type `/errors/repository-changed` with `issues_url` (R-TP12, Q253-1, proposal) | `<detail>. Only the registry operator can change this. Open an issue: <issues_url>`. `issues_url` is not in `details` (Q253-2). With no `issues_url`: the message of `Registry.refuse` (Q253-3) |
	## | `tries` above 1 and the answer was a 5xx other than a busy 503, with problem details | `the registry answered <status> (<type>) <tries> times. Try again later.` |
	## | `tries` above 1 and the answer was 429 (Q516, proposal) | the message of `Registry.refuse` with ` after <tries> requests` after `(<type>)`: `the registry answered 429 (<type>) after 4 requests. Try again in 7 s.` |
	## | `tries` above 1 and the answer was 503 `/errors/busy` (Q516, proposal) | `the registry is busy (503) after <tries> requests. Try again in <n> s.` (`Try again later.` with no `Retry-After`) |
	## | 401 with `renewed` true (Q516, proposal) | kind `Rejected` (20): `<detail> (<type>): the registry refused the new token too.` |
	## | `Err(Timeout)`, `Err(Failed(_))` | `Registry.no_answer` (kind 15). With `tries` above 1 (Q511, proposal): `the registry <origin> gave no answer <tries> times: <why>. The publish may be done. Run the command again.` |
	## | any other case | the message of `Registry.refuse` |
	failure : { origin : Str, version : Str, tries : U64, renewed : Bool, reply : Publish.Reply, source ?: Str } -> Fail
	failure = |input| match input.reply {
		Err(Timeout) => Publish.no_reply(input, "no answer in 20 s", "publish")
		Err(Failed(why)) => Publish.no_reply(input, why, "publish")
		Ok(got) => {
			retry_after = Registry.retry_after_of(got.headers)
			refused = Registry.refuse({ origin: input.origin, version: input.version, method: Post, reply: { status: got.status, body: got.body }, retry_after, source: input.?source ?? "", needs: Bool.True })
			match Registry.problem({ status: got.status, body: got.body }) {
				Err(NotProblem) => refused
				Ok(body) => {
					type = body.type_text
					what = if (body.detail.is_empty()) body.title else body.detail
					text = if type == "/errors/label-conflict" {
						Ok("${what} (${type}). The tag was released again. Release a new version.")
					} else if type == "/errors/forbidden" {
						Ok("${what} (${type}). Run tln publish in a job for the tag.")
					} else {
						match Registry.operator_text(body) {
							Ok(message) => Ok(message)
							Err(None) => Publish.retry_text(input, { status: got.status, retry_after, body })
						}
					}
					match text {
						Ok(message) => { ..refused, message }
						Err(None) => refused
					}
				}
			}
		}
	}

	## R-AP8, R-AP51, R-E6: the answer of a good request. 201 is `created: true`, 200 is `created: false`. The body is `records.Release.decode`; a body that does not decode is kind `Network` (15):
	## `the answer of the registry <origin> is not a release: <text>`. `hash` and `version` are the members of the record.
	answer : { origin : Str, status : U16, body : Str } -> Try({ created : Bool, hash : Str, version : Str }, Fail)
	answer = |input| match Release.decode(input.body) {
		Ok(row) => Ok({ created: input.status == 201, hash: row.hash, version: row.version })
		Err(BadJson(why)) => Err(Fail.new(Network, "the answer of the registry ${input.origin} is not a release: ${why}"))
	}

	## R-OUT2 (proposal): the stdout lines, each with a line end. 201: `published <owner>/<repo> <tag>: <hash>, <n> facts sent` (`1 fact`, and `no facts sent` for 0). 200: `<owner>/<repo> <tag> is published already: <hash>, <n> facts sent`.
	lines : { owner : Str, repo : Str, tag : Str, hash : Str, created : Bool, facts : U64 } -> List(Str)
	lines = |run| {
		name = "${run.owner}/${run.repo} ${run.tag}"
		sent = match run.facts {
			0 => "no facts sent"
			1 => "1 fact sent"
			n => "${n.to_str()} facts sent"
		}
		if run.created {
			["published ${name}: ${run.hash}, ${sent}\n"]
		} else {
			["${name} is published already: ${run.hash}, ${sent}\n"]
		}
	}

	## R-OUT2, R-OUT4 (proposal): the `--json` `data`: `{"publish":{"repository","tag","hash","created","facts"}}`, `repository` is `owner/repo`, `facts` the number of facts sent.
	data : { owner : Str, repo : Str, tag : Str, hash : Str, created : Bool, facts : U64 } -> JsonDoc
	data = |run| Obj([("publish", Obj([("repository", Text("${run.owner}/${run.repo}")), ("tag", Text(run.tag)), ("hash", Text(run.hash)), ("created", Flag(run.created)), ("facts", Num(run.facts.to_i64_wrap()))]))])

	## Slice 279b (R-PUB2, Q279-8, `--json` proposal, TW24): `data` of one package is `data` as before. Several packages: `{"publish": [<the object of each>]}`, in asset order.
	data_all : List({ owner : Str, repo : Str, tag : Str, hash : Str, created : Bool, facts : U64 }) -> JsonDoc
	data_all = |runs| match runs {
		[one] => Publish.data(one)
		_ => Obj([
			(
				"publish",
				Arr(
					runs.map(
						|run| match Publish.data(run) {
							Obj([(_, inner)]) => inner
							other => other
						},
					),
				),
			),
		])
	}

	## Slice 279c (R-PUB2, R-J5, P11, TW24 proposal): the failure of a later package, with `published` (the object of each package published already, as `data` gives it inside `publish`, in asset order) as the last member of
	## `details` (after `status` and `type` of a registry refusal). Kind and message do not change. `[]` (the first package failed) gives the failure as it is.
	with_published : Fail, List({ owner : Str, repo : Str, tag : Str, hash : Str, created : Bool, facts : U64 }) -> Fail
	with_published = |fail, runs| if (runs.is_empty()) fail else {
		objects = runs.map(
			|run| match Publish.data(run) {
				Obj([(_, inner)]) => inner
				other => other
			},
		)
		member = ("published", Arr(objects))
		details = match fail.details {
			Ok(Obj(members)) => Obj(members.append(member))
			Ok(other) => other
			Err(NoDetails) => Obj([member])
		}
		{ ..fail, details: Ok(details) }
	}

	## Q32 (Design), R-EC2: the `direct` registry is kind `Usage` (exit 2). `tln publish needs a registry, and the registry is direct. Set --registry, TALON_REGISTRY or registry in config.toml.` (as `ShareAccount.direct_text`)
	direct : {} -> Fail
	direct = |_none| Fail.new(Usage, "tln publish needs a registry, and the registry is direct. Set --registry, TALON_REGISTRY or registry in config.toml.")

	## The largest number of facts of one publish (R-PUB4 item 4, R-AP71).
	max_facts : U64
	max_facts = 500

	## The value of an environment variable. An empty value is no value.
	env_var : List((Str, Str)), Str -> Try(Str, [Unset])
	env_var = |env, name| match env.find_first(|(n, _)| n == name) {
		Ok((_, value)) => if (value.is_empty()) Err(Unset) else Ok(value)
		Err(_) => Err(Unset)
	}

	## A text that is not empty and has only ASCII letters, digits and the bytes of `extra`.
	safe_name : Str, Str -> Bool
	safe_name = |text, extra| {
		extras = extra.to_utf8()
		!text.is_empty() and text.to_utf8().all(|b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9') or extras.contains(b))
	}

	no_oidc : Str -> Fail
	no_oidc = |name| Fail.new(Usage, "tln publish needs an OIDC token, and ${name} is not set. In a GitHub Actions job, set permissions: id-token: write.")

	unreachable : Str, Str -> Fail
	unreachable = |url, why| Fail.new(Network, "cannot reach ${url}: ${why}. Try again later.")

	## A member of a JSON object that is `true`.
	flag : List((Str, JsonDoc)), Str -> Bool
	flag = |pairs, key| match pairs.find_first(|(k, _)| k == key) {
		Ok((_, Flag(b))) => b
		_ => Bool.False
	}

	## The `browser_download_url` of the asset with this name.
	download_url : List((Str, JsonDoc)), Str -> Try(Str, [None])
	download_url = |pairs, name| match pairs.find_first(|(k, _)| k == "assets") {
		Ok((_, Arr(items))) => {
			urls = items.keep_oks(
				|item| match item {
					Obj(entry) => match (entry.find_first(|(k, _)| k == "name"), entry.find_first(|(k, _)| k == "browser_download_url")) {
						(Ok((_, Text(n))), Ok((_, Text(u)))) if n == name => Ok(u)
						_ => Err(None)
					}
					_ => Err(None)
				},
			)
			urls.first().map_err(|_| None)
		}
		_ => Err(None)
	}

	## The wait before the next request (R-AP34): `Retry-After` as whole seconds (at most 60 s), else 2 s, 8 s, 30 s.
	wait : U64, Str -> [Done, Renew, Wait(U64), Stop]
	wait = |retries, retry_after| {
		if retries >= 3 {
			Stop
		} else {
			text = retry_after.trim()
			if !text.is_empty() and text.to_utf8().all(|b| b >= '0' and b <= '9') {
				Wait(
					match U64.from_str(text) {
						Ok(n) => if (n > 60) 60000 else n * 1000
						Err(_) => 60000
					},
				)
			} else {
				Wait(
					match retries {
						0 => 2000
						1 => 8000
						_ => 30000
					},
				)
			}
		}
	}

	## Q602: ` (<source>)` after the URL, or nothing with no source.
	source_text : { origin : Str, version : Str, tries : U64, renewed : Bool, reply : Publish.Reply, source ?: Str } -> Str
	source_text = |input| match input.?source ?? "" {
		"" => ""
		source => " (${source})"
	}

	## `what` is the word of the work that may be done (`publish`, `yank`, `undo`).
	no_reply : { origin : Str, version : Str, tries : U64, renewed : Bool, reply : Publish.Reply, source ?: Str }, Str, Str -> Fail
	no_reply = |input, why, what| if input.tries > 1 {
		Fail.new(Network, "the registry ${input.origin}${Publish.source_text(input)} gave no answer ${input.tries.to_str()} times: ${why}. The ${what} may be done. Run the command again.")
	} else {
		Registry.no_answer({ origin: input.origin, why, source: input.?source ?? "", needs: Bool.True })
	}

	## The message of a write that failed after more than one request, or that got a new token (R-AP34, Q516, Q602). `Err(None)`: the text of `Registry.refuse`.
	retry_text : { origin : Str, version : Str, tries : U64, renewed : Bool, reply : Publish.Reply, source ?: Str }, { status : U16, retry_after : Str, body : Problem.Body } -> Try(Str, [None])
	retry_text = |input, got| {
		what = if (got.body.detail.is_empty()) got.body.title else got.body.detail
		type = got.body.type_text
		status = got.status.to_str()
		tries = input.tries.to_str()
		source = input.?source ?? ""
		who = if (source == "") "the registry" else "the registry ${input.origin} (${source})"
		if got.status == 401 and input.renewed {
			Ok("${what} (${type}): the registry refused the new token too.")
		} else if input.tries > 1 and got.status == 429 {
			Ok("${who} answered 429 (${type}) after ${tries} requests. ${Registry.wait_text(got.retry_after)}")
		} else if input.tries > 1 and got.status == 503 and type == "/errors/busy" {
			Ok("${who} is busy (503) after ${tries} requests. ${Registry.wait_text(got.retry_after)}")
		} else if input.tries > 1 and got.status >= 500 {
			Ok("${who} answered ${status} (${type}) ${tries} times. Try again later.")
		} else {
			Err(None)
		}
	}
}

# R-PUB2, R-DI5: the `browser_download_url` of one package asset, with a version that `Ident` reads and a tag that `Ident.tag_kind` takes.
checked_url : { api : Str, owner : Str, repo : Str, tag : Str, now : U64, reply : Publish.Reply }, List((Str, JsonDoc)), Str, Fail -> Try(Str, Fail)
checked_url = |input, pairs, asset_name, other| {
	asset_url = match Publish.download_url(pairs, asset_name) {
		Ok(text) => text
		Err(None) => return Err(other)
	}
	match Ident.of_url(asset_url) {
		Ok(_) => match (Ident.tag_kind(input.tag), Ident.tag_rest(input.tag)) {
			(Refused, Ok(rest)) => Err(Fail.new(Usage, "the release ${input.tag} of ${input.owner}/${input.repo} has the text '${rest}' after its version. Only a semver pre-release (-rc1, -beta.2) can follow X.Y.Z."))
			_ => Ok(asset_url)
		}
		Err(Foreign) => Err(Fail.new(Usage, "the asset URL ${asset_url} has no version X.Y.Z that tln can read. Name the tag with a version."))
	}
}
