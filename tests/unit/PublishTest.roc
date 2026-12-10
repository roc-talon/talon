import lib.Db
import lib.Fail
import lib.JsonDoc
import lib.Publish

PublishTest :: [].{}

# Slice 221 (CLI 1 R-CM13, R-PUB1 to R-PUB3; Registry R-AP8, R-AP27, R-AP34, R-AP71, R-TP2, R-TP17; Resolution R-PB5; CLI 3 R-E6): the pure part of `tln publish`. The flow is the L2 cases `publish/pu1` to `pu8`.
# The texts and the `data` members are proposals for the review (R-OUT2, TW24), except the 3 texts of the CLI 3 R-E6 example and the text of R-PUB3. A fact that the design does not give is a question in the slice file (Q3 to Q11).
# ' stands for " in a JSON text.

h1 = "4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq"

h2 = "895yiekWBru1NBsyGpzBzHzqjLdBGbe5MkhtZ4325wWw"

asset_url = "https://github.com/acme/json/releases/download/2.1.0/${h1}.tar.zst"

origin = "http://127.0.0.1:9"

js = |text| text.replace_each("'", "\"")

# "ok", or the name of the kind of the failure.
kind_of : Try(a, Fail) -> Str
kind_of = |result| match result {
	Ok(_) => "ok"
	Err(fail) => fail.kind.name()
}

# The message of a failure, or "ok".
msg_of : Try(a, Fail) -> Str
msg_of = |result| match result {
	Ok(_) => "ok"
	Err(fail) => fail.message
}

# R-PUB1, R-AP27: the job. A good environment gives the repository and the tag (no `refs/tags/`). Each failure is `Usage` (exit 2) with the text that names the variable, and a branch ref says that the job must run on a tag.
expect {
	good = [("GITHUB_REPOSITORY", "acme/json"), ("GITHUB_REF", "refs/tags/2.1.0"), ("HOME", "/h")]
	set_var = |name, value| good.map(|(n, v)| if (n == name) (n, value) else (n, v))
	drop_var = |name| good.keep_if(|(n, _)| n != name)
	run_text = "tln publish runs in a GitHub Actions job."
	Publish.job(good) == Ok({ owner: "acme", repo: "json", tag: "2.1.0" })
		and msg_of(Publish.job(drop_var("GITHUB_REPOSITORY"))) == "GITHUB_REPOSITORY is not set or is empty. ${run_text}"
		and msg_of(Publish.job(set_var("GITHUB_REPOSITORY", ""))) == "GITHUB_REPOSITORY is not set or is empty. ${run_text}"
		and msg_of(Publish.job(drop_var("GITHUB_REF"))) == "GITHUB_REF is not set or is empty. ${run_text}"
		and msg_of(Publish.job(set_var("GITHUB_REF", ""))) == "GITHUB_REF is not set or is empty. ${run_text}"
		and msg_of(Publish.job(set_var("GITHUB_REF", "refs/heads/main"))) == "GITHUB_REF is refs/heads/main, not a tag. The job must run on a tag: tln publish registers the release of the tag."
		and msg_of(Publish.job(set_var("GITHUB_REF", "refs/pull/1/merge"))) == "GITHUB_REF is refs/pull/1/merge, not a tag. The job must run on a tag: tln publish registers the release of the tag."
		and kind_of(Publish.job(drop_var("GITHUB_REF"))) == "usage"
		and kind_of(Publish.job(set_var("GITHUB_REF", "refs/heads/main"))) == "usage"
		# Q512, R-PUB4 item 5: the repository is 2 non-empty parts of letters, digits, . _ - split by one /. Q514, item 8: the tag is one safe path part. Both are exit 2.
		and ["a", "a/b/c", "/b", "a/", "a b/c", "a/b c", "a/b%1", ""].all(|repo| kind_of(Publish.job(set_var("GITHUB_REPOSITORY", repo))) == "usage")
		and msg_of(Publish.job(set_var("GITHUB_REPOSITORY", "a/b/c"))) == "GITHUB_REPOSITORY is a/b/c, not of the form owner/repo."
		and Publish.job(set_var("GITHUB_REPOSITORY", "Ac_me-1.x/j.s_o-n")) == Ok({ owner: "Ac_me-1.x", repo: "j.s_o-n", tag: "2.1.0" })
		and msg_of(Publish.job(set_var("GITHUB_REF", "refs/tags/pkg/v1"))) == "the tag pkg/v1 is not one safe part of an asset URL: use letters, digits, . _ - + ~. Name the tag with a version."
		and ["v 1", "v%1", "v?x", "a/b", "v1#"].all(|tag| kind_of(Publish.job(set_var("GITHUB_REF", "refs/tags/${tag}"))) == "usage")
		and Publish.job(set_var("GITHUB_REF", "refs/tags/v1.0.0-rc.1+b~2_x")) == Ok({ owner: "acme", repo: "json", tag: "v1.0.0-rc.1+b~2_x" })
		# The repository is checked first when both are missing.
		and msg_of(Publish.job([])) == "GITHUB_REPOSITORY is not set or is empty. ${run_text}"
}

# R-AP27, R-TP2: no OIDC variable, no token, exit 2 (`Usage`). The message names `id-token: write` and the first missing variable (the URL first). An empty value is no value.
expect {
	good = [("ACTIONS_ID_TOKEN_REQUEST_URL", "http://r/token?api-version=2.0"), ("ACTIONS_ID_TOKEN_REQUEST_TOKEN", "req1")]
	text = |name| "tln publish needs an OIDC token, and ${name} is not set. In a GitHub Actions job, set permissions: id-token: write."
	Publish.oidc(good) == Ok({ url: "http://r/token?api-version=2.0", token: "req1" })
		and msg_of(Publish.oidc([])) == text("ACTIONS_ID_TOKEN_REQUEST_URL")
		and msg_of(Publish.oidc([("ACTIONS_ID_TOKEN_REQUEST_URL", ""), ("ACTIONS_ID_TOKEN_REQUEST_TOKEN", "req1")])) == text("ACTIONS_ID_TOKEN_REQUEST_URL")
		and msg_of(Publish.oidc([("ACTIONS_ID_TOKEN_REQUEST_URL", "http://r/t?x=1")])) == text("ACTIONS_ID_TOKEN_REQUEST_TOKEN")
		and msg_of(Publish.oidc([("ACTIONS_ID_TOKEN_REQUEST_URL", "http://r/t?x=1"), ("ACTIONS_ID_TOKEN_REQUEST_TOKEN", "")])) == text("ACTIONS_ID_TOKEN_REQUEST_TOKEN")
		and kind_of(Publish.oidc([])) == "usage"
}

# R-PUB2: the URL of the release of the tag, on the API base of the run (R-EV19).
expect {
	Publish.release_url({ api: "https://api.github.com", owner: "acme", repo: "json", tag: "2.1.0" }) == "https://api.github.com/repos/acme/json/releases/tags/2.1.0"
		and Publish.release_url({ api: "http://127.0.0.1:5", owner: "o", repo: "r", tag: "v1.0.0" }) == "http://127.0.0.1:5/repos/o/r/releases/tags/v1.0.0"
}

release = |tag, flags, assets| js("{'tag_name':'${tag}',${flags}'published_at':'2026-10-14T10:00:00Z','assets':[${Str.join_with(assets, ",")}]}")

pkg = |tag, hash| js("{'name':'${hash}.tar.zst','size':1234,'browser_download_url':'https://github.com/acme/json/releases/download/${tag}/${hash}.tar.zst'}")

asset_of = |reply| Publish.asset({ api: "https://api.github.com", owner: "acme", repo: "json", tag: "2.1.0", now: 1792065600, reply })

ok_reply = |body| Ok({ status: 200, headers: [], body })

status_reply = |status, headers| Ok({ status, headers, body: js("{'message':'x'}") })

# R-PUB2, R-DI3, R-DI4, R-DI5: the asset URL of a good release, and each release that is no candidate: exit 2 (`Usage`), the message names the case. The upload must run before `tln publish` (R-PB5).
expect {
	good = release("2.1.0", "'draft':false,'prerelease':false,", [pkg("2.1.0", h1)])
	other = js("{'name':'docs.tar.gz','size':5,'browser_download_url':'https://github.com/acme/json/releases/download/2.1.0/docs.tar.gz'}")
	asset_of(ok_reply(good)) == Ok(asset_url)
		and asset_of(ok_reply(release("2.1.0", "'draft':false,'prerelease':false,", [other, pkg("2.1.0", h1)]))) == Ok(asset_url)
		and msg_of(asset_of(status_reply(404, []))) == "acme/json has no release for the tag 2.1.0. Create the release and upload the package first, then run tln publish."
		and msg_of(asset_of(ok_reply(release("2.1.0", "'draft':true,'prerelease':false,", [pkg("2.1.0", h1)])))) == "the release 2.1.0 of acme/json is a draft. A draft is not published: publish the release first."
		and msg_of(asset_of(ok_reply(release("2.1.0", "'draft':false,'prerelease':true,", [pkg("2.1.0", h1)])))) == "the release 2.1.0 of acme/json is a prerelease. A prerelease is not used."
		and msg_of(asset_of(ok_reply(release("2.1.0", "'draft':false,'prerelease':false,", [other])))) == "the release 2.1.0 of acme/json has no <hash>.tar.zst asset. The upload must run before tln publish."
		and msg_of(asset_of(ok_reply(release("2.1.0", "'draft':false,'prerelease':false,", [])))) == "the release 2.1.0 of acme/json has no <hash>.tar.zst asset. The upload must run before tln publish."
		and msg_of(asset_of(ok_reply(release("2.1.0", "'draft':false,'prerelease':false,", [pkg("2.1.0", h1), pkg("2.1.0", h2)])))) == "the release 2.1.0 of acme/json has 2 package assets (${h1}, ${h2}). A release has one."
		and kind_of(asset_of(status_reply(404, []))) == "usage"
		and kind_of(asset_of(ok_reply(release("2.1.0", "'draft':true,'prerelease':false,", [pkg("2.1.0", h1)])))) == "usage"
		and kind_of(asset_of(ok_reply(release("2.1.0", "'draft':false,'prerelease':false,", [])))) == "usage"
		and kind_of(asset_of(ok_reply(release("2.1.0", "'draft':false,'prerelease':false,", [pkg("2.1.0", h1), pkg("2.1.0", h2)])))) == "usage"
}

# L0-A5. R-PUB2 R-DI4 Q658 (1) (3) (slice 279a): the package asset is `<hash>.tar.zst` with a roc hash text (A2). The real rocsat 0.0.2 asset `3vAU...` (43 characters,
# 1 zero byte) is the asset of the release. A release with only the padded text `13vAU...` has no package asset (the text of "no asset"). A release with both has one package asset.
# Red before 279a: `3vAU` decodes to 31 bytes with the standard base58 rule, so the release "has no <hash>.tar.zst asset", and `13vAU` is taken.
expect {
	sat = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"
	sat_asset = "https://github.com/acme/json/releases/download/2.1.0/${sat}.tar.zst"
	flags = "'draft':false,'prerelease':false,"
	no_asset = "the release 2.1.0 of acme/json has no <hash>.tar.zst asset. The upload must run before tln publish."
	asset_of(ok_reply(release("2.1.0", flags, [pkg("2.1.0", sat)]))) == Ok(sat_asset)
		and msg_of(asset_of(ok_reply(release("2.1.0", flags, [pkg("2.1.0", "1${sat}")])))) == no_asset
		and asset_of(ok_reply(release("2.1.0", flags, [pkg("2.1.0", "1${sat}"), pkg("2.1.0", sat)]))) == Ok(sat_asset)
}

# R-PUB2, R-DI5: an asset URL with no version that Talon reads (here the tag `rolling`) is exit 2, with the URL in the message.
expect {
	bad = release("rolling", "'draft':false,'prerelease':false,", [pkg("rolling", h1)])
	url = "https://github.com/acme/json/releases/download/rolling/${h1}.tar.zst"
	msg_of(asset_of(ok_reply(bad))) == "the asset URL ${url} has no version X.Y.Z that tln can read. Name the tag with a version."
		and kind_of(asset_of(ok_reply(bad))) == "usage"
}

# R-PUB2, R-DI13: a 5xx answer, another status, a body that is no release, no answer: exit 15 (`Network`). A rate limit (403 with `x-ratelimit-remaining: 0`) has the text of R-DI13 (`Github.rate_limit_failure`) and exit 15.
expect {
	url = "https://api.github.com/repos/acme/json/releases/tags/2.1.0"
	limited = status_reply(403, [("x-ratelimit-remaining", "0"), ("x-ratelimit-reset", "1792069200")])
	kind_of(asset_of(status_reply(502, []))) == "network"
		and msg_of(asset_of(status_reply(502, []))) == "GitHub answered 502 for ${url}"
		and kind_of(asset_of(status_reply(500, []))) == "network"
		and kind_of(asset_of(status_reply(403, []))) == "network"
		and kind_of(asset_of(ok_reply("not json"))) == "network"
		and msg_of(asset_of(Err(Timeout))) == "cannot reach ${url}: no answer in 20 s. Try again later."
		and msg_of(asset_of(Err(Failed("connection refused")))) == "cannot reach ${url}: connection refused. Try again later."
		and kind_of(asset_of(Err(Timeout))) == "network"
		and kind_of(asset_of(limited)) == "network"
		and msg_of(asset_of(limited)) == "GitHub API rate limit reached. It resets at 2026-10-15T13:00:00Z. Set GITHUB_TOKEN or GH_TOKEN, or log in with gh (gh auth login)."
}

# R-TP2, R-TP17: the token request is a GET of the request URL of GitHub Actions and `&audience=<registry base URL>` (the text B, percent-encoded: Q513), with the one header `Authorization: bearer <request token>` (the word in lower case). 20 s (R-DA9).
expect {
	got = Publish.token_request({ oidc: { url: "https://pipelines.actions.githubusercontent.com/x/y?api-version=2.0", token: "req1" }, origin: "https://registry.example.org" })
	got
		== {
			method: Get,
			url: "https://pipelines.actions.githubusercontent.com/x/y?api-version=2.0&audience=https%3A%2F%2Fregistry.example.org",
			headers: [("Authorization", "bearer req1")],
			body: "",
			timeout_s: 20,
		}
		and Publish.token_request({ oidc: { url: "http://127.0.0.1:8/token?api-version=2.0", token: "t" }, origin: origin }).url == "http://127.0.0.1:8/token?api-version=2.0&audience=http%3A%2F%2F127.0.0.1%3A9"
}

# R-TP2, Q515: the JWT is the member `value` of a 200 answer. A 401 or 403 is exit 2 with the `id-token: write` text. No answer, 5xx, 429, a body that is not JSON or has no text `value`: exit 15.
expect {
	ok = Ok({ status: 200, headers: [], body: js("{'count':1,'value':'jwt1'}") })
	Publish.token(ok) == Ok("jwt1")
		and kind_of(Publish.token(Ok({ status: 200, headers: [], body: js("{'count':1}") }))) == "network"
		and msg_of(Publish.token(Ok({ status: 200, headers: [], body: js("{'count':1}") }))) == "the GitHub OIDC token request failed: the answer has no token"
		and msg_of(Publish.token(Ok({ status: 403, headers: [], body: "" }))) == "the GitHub OIDC token request was refused (403). The job needs permissions: id-token: write."
		and msg_of(Publish.token(Ok({ status: 401, headers: [], body: "" }))) == "the GitHub OIDC token request was refused (401). The job needs permissions: id-token: write."
		and kind_of(Publish.token(Ok({ status: 403, headers: [], body: "" }))) == "usage"
		and kind_of(Publish.token(Ok({ status: 401, headers: [], body: "" }))) == "usage"
		and msg_of(Publish.token(Ok({ status: 429, headers: [], body: "" }))) == "the GitHub OIDC token request failed: answered 429"
		and kind_of(Publish.token(Ok({ status: 429, headers: [], body: "" }))) == "network"
		and kind_of(Publish.token(Ok({ status: 503, headers: [], body: "" }))) == "network"
		and kind_of(Publish.token(Ok({ status: 200, headers: [], body: "not json" }))) == "network"
		and kind_of(Publish.token(Ok({ status: 200, headers: [], body: js("{'value':5}") }))) == "network"
		and msg_of(Publish.token(Err(Timeout))) == "the GitHub OIDC token request failed: no answer in 20 s"
		and msg_of(Publish.token(Err(Failed("refused")))) == "the GitHub OIDC token request failed: refused"
		and kind_of(Publish.token(Err(Timeout))) == "network"
}

nights : U64 -> List(Str)
nights = |n| List.repeat("", n).map_with_index(
	|_, i| {
		pad = |k| if (k < 10) "0${k.to_str()}" else k.to_str()
		"nightly-${(2020 + i // 336).to_str()}-${pad(1 + (i % 336) // 28)}-${pad(1 + i % 28)}-0000${(1000 + i).to_str()}"
	},
)

fact = |hash, nightly, target, outcome, closure| { hash, nightly, target, outcome, modules: [], closure }

n1 = "nightly-2026-10-12-2664a27"

n2 = "nightly-2026-10-13-bbbbbbb"

n3 = "nightly-2026-10-14-38a3029"

n4 = "nightly-2026-10-15-0a0a0a0"

wire = |nightly, result| { nightly, target: "any", result, error_digest: Err(None) }

# R-PU5, R-PB5, R-AP71: the real facts of the hash. All 4 outcomes go (also a hang). A row with a `closure` (a build), a row with a target other than `any`, and a row of another hash do not go. Sorted by nightly (text order). `error_digest` is null (Q3).
expect {
	stored = [
		fact(h1, n3, "any", Fail, ""),
		fact(h1, n1, "any", Pass, ""),
		fact(h1, n4, "any", Crash, ""),
		fact(h1, n2, "any", Hang, ""),
		fact(h1, n1, "linux_x86_64", Pass, "abc"),
		fact(h1, n2, "x64musl", Pass, ""),
		fact(h2, n1, "any", Pass, ""),
	]
	Publish.facts({ hash: h1, stored })
		== { list: [wire(n1, "pass"), wire(n2, "hang"), wire(n3, "fail"), wire(n4, "crash")], warning: Err(None) }
		and Publish.facts({ hash: h1, stored: [] }) == { list: [], warning: Err(None) }
		and Publish.facts({ hash: h1, stored: [fact(h2, n1, "any", Pass, "")] }) == { list: [], warning: Err(None) }
		and Publish.facts({ hash: h1, stored: [fact(h1, n1, "linux_x86_64", Pass, "abc")] }) == { list: [], warning: Err(None) }
}

# R-PUB3 R-AP71 R-CH16 Q431 Q672 RQ16 (slice 269a1, B1, F6; slice 269d3, B10): `Publish.facts` sends the facts whose compiler is an official nightly tag or a release `X.Y.Z` (the tag form, RQ16 (b): no check of the list of the run; the Worker skips a fact whose id it does not have, R-AP71).
# A prerelease, a `git-`, a `link-`, a `copy-` build and a user-channel build stay local: the Worker answers 400 for the whole publish when one fact has such a compiler (`v0.1.0`, `0.1` and `0.1.0-rc1` are 400, R-AP71). R-CH16: no local id leaves the machine. Slice 305 (Design Q712, R-CH16): a user-channel tag of the form `nightly-<name>-<date>-<sha>` is a user build too: it stays local (guard).
# Slice 269a1 had the rule "a release stays local" (Design Q431): it is replaced by Q672 (2).
expect {
	local = ["0.1.0-RC2", "0.1.0-rc1", "v0.1.0", "git-0123abcd", "link-dev", "copy-fix-1", "acme-2026-10-09-abc1234", "nightly-reify-2026-10-09-abc1234"]
	stored = [fact(h1, n2, "any", Pass, "")].concat(local.map(|id| fact(h1, id, "any", Pass, ""))).append(fact(h1, n1, "any", Fail, "")).append(fact(h1, "0.1.0", "any", Pass, "")).append(fact(h1, "0.1.1", "any", Fail, ""))
	mixed = Publish.facts({ hash: h1, stored })
	only_local = Publish.facts({ hash: h1, stored: local.map(|id| fact(h1, id, "any", Pass, "")) })
	only_release = Publish.facts({ hash: h1, stored: [fact(h1, "0.1.0", "any", Pass, "")] })
	mixed.list == [wire("0.1.0", "pass"), wire("0.1.1", "fail"), wire(n1, "fail"), wire(n2, "pass")]
		and mixed.warning == Err(None)
		and only_local == { list: [], warning: Err(None) }
		and only_release == { list: [wire("0.1.0", "pass")], warning: Err(None) }
		and local.all(|id| Publish.facts({ hash: h1, stored: [fact(h1, id, "any", Pass, "")] }) == { list: [], warning: Err(None) })
}

# R-PUB3 R-AP71 Q672 (B10): a release fact has the same other conditions as a nightly fact: a unit check (empty closure) and the target `any`, on the hash of the publish. A release fact of another hash, a build row (another target) and a closure row stay out.
expect {
	stored = [
		fact(h1, "0.1.0", "any", Pass, ""),
		fact(h2, "0.1.0", "any", Pass, ""),
		fact(h1, "0.2.0", "linux_x86_64", Pass, ""),
		fact(h1, "0.3.0", "any", Hang, ""),
		fact(h1, "0.4.0", "any", Crash, ""),
	]
	got = Publish.facts({ hash: h1, stored })
	got.list == [wire("0.1.0", "pass"), wire("0.3.0", "hang"), wire("0.4.0", "crash")]
}

# R-PUB3 R-PUB4 Q510 (slice 269a1, B1): a fact that stays local does not count for the 500 limit. 500 nightlies and one prerelease: all 500 go, with no warning. 501 nightlies and a prerelease: the warning counts 501, not 502.
# Slice 269d3: the local fact is a prerelease (a release goes now, so it counts, Q672 (2)). Which facts the limit drops when releases and nightlies are more than 500 together is the question Q269d3-2 of the slice file: no test.
expect {
	tags = nights(501)
	nightlies = tags.take_first(500).map(|n| fact(h1, n, "any", Pass, ""))
	with_local = nightlies.append(fact(h1, "0.1.0-RC2", "any", Pass, ""))
	exact = Publish.facts({ hash: h1, stored: with_local })
	over = Publish.facts({ hash: h1, stored: with_local.append(fact(h1, tags.get(500) ?? "", "any", Pass, "")) })
	exact.list.len() == 500
		and exact.warning == Err(None)
		and over.list.len() == 500
		and over.warning == Ok("sent 500 of 501 facts for ${h1}: the registry takes at most 500 for a publish")
}

# R-PUB3 R-PUB4 Q510 Q269d3-2 (b) (the user, 2026-12-03): over 500 facts, `Publish.facts` keeps ALL release facts and drops the oldest nightly facts first. 3 releases and 499 nightlies are 502 facts: the 3 releases and the 497 newest nightlies go, the 2 oldest nightlies stay local, and the warning counts 502.
# 2 releases and 498 nightlies are 500: all go, no warning. The list keeps the text order (the releases first).
expect {
	tags = nights(499)
	releases = ["0.1.0", "0.1.1", "0.2.0"]
	stored = tags.map(|n| fact(h1, n, "any", Pass, "")).concat(releases.map(|r| fact(h1, r, "any", Pass, "")))
	over = Publish.facts({ hash: h1, stored })
	exact = Publish.facts({ hash: h1, stored: stored.drop_first(0).take_first(498).concat([fact(h1, "0.1.0", "any", Pass, ""), fact(h1, "0.1.1", "any", Pass, "")]) })
	over.list.len() == 500
		and over.list.take_first(3).map(|f| f.nightly) == releases
		and over.list.drop_first(3).map(|f| f.nightly) == tags.drop_first(2)
		and over.warning == Ok("sent 500 of 502 facts for ${h1}: the registry takes at most 500 for a publish")
		and exact.list.len() == 500
		and exact.warning == Err(None)
}

# R-PUB3 R-PUB4 Q510 Q269d3-2 (b) (slice 269d3, mutant M13): 501 releases and no nightly: no nightly can be dropped, so the limit drops the OLDEST release (the smallest tag) as it drops the oldest nightlies. The kept end is the right one.
expect {
	rels = List.repeat("", 501).map_with_index(|_, i| "1.${(i // 100).to_str()}.${(i % 100).to_str()}")
	got = Publish.facts({ hash: h1, stored: rels.map(|r| fact(h1, r, "any", Pass, "")) })
	got.list.len() == 500
		and !got.list.map(|f| f.nightly).contains("1.0.0")
		and got.list.map(|f| f.nightly).contains("1.5.0")
}

# R-PUB3 R-AP71 Q277c-3 (b) (slice 269d3, mutant M11): `Publish.goes`: a fact on a `-safe` twin that the list of the run has goes; a twin that the list does not have, and a run with no list, stay local.
expect {
	twin = "${n1}-safe"
	stored = [fact(h1, n1, "any", Pass, ""), fact(h1, twin, "any", Pass, "")]
	listed = Publish.facts({ hash: h1, stored, listed: [n1, twin] }).list.map(|f| f.nightly)
	unlisted = Publish.facts({ hash: h1, stored, listed: [n1] }).list.map(|f| f.nightly)
	none = Publish.facts({ hash: h1, stored }).list.map(|f| f.nightly)
	listed == [n1, twin] and unlisted == [n1] and none == [n1] and Publish.goes(twin, [twin]) and !Publish.goes(twin, [])
}

# R-PUB3 R-OUT2 (B12, TW24 proposal): the text about the stored facts that stay local. A release goes now, so the text no longer names it: `a prerelease` takes its place. Slice 269a1 text: `... a release, a link, git or copy build, or a user channel build.`
expect {
	why = "a compiler that the registry does not take: a prerelease, a link, git or copy build, or a user channel build."
	some = Publish.skipped({ hash: h1, sent: 2, stored: 8 })
	none = Publish.skipped({ hash: h1, sent: 0, stored: 4 })
	some == Ok({ kind: Note, text: "2 of 8 facts for ${h1} were sent. The other 6 are on ${why}" })
		and none == Ok({ kind: Warning, text: "none of the 4 facts for ${h1} was sent. They are on ${why}" })
		and Publish.skipped({ hash: h1, sent: 4, stored: 4 }) == Err(None)
		and Publish.skipped({ hash: h1, sent: 0, stored: 0 }) == Err(None)
}

# R-AP8, R-AP26, R-AP45, R-AP71, R-PU2: `POST <origin>/v1/releases` with the headers `User-Agent`, `Content-Type`, `Authorization: Bearer <JWT>` (in this order) and the body `{compat, url}` (the members of `records.Compat.encode_publish`, in its order). 20 s.
expect {
	got = Publish.request({ origin, version: "0.0.1", token: "jwt1", url: asset_url, facts: [wire(n1, "pass"), wire(n3, "fail")] })
	body = js("{'compat':[{'error_digest':null,'nightly':'${n1}','result':'pass','target':'any'},{'error_digest':null,'nightly':'${n3}','result':'fail','target':'any'}],'url':'${asset_url}'}")
	got
		== {
			method: Post,
			url: "http://127.0.0.1:9/v1/releases",
			headers: [("User-Agent", "tln/0.0.1"), ("Content-Type", "application/json"), ("Authorization", "Bearer jwt1")],
			body,
			timeout_s: 20,
		}
}

# R-PUB3, R-AP71: no fact, no `compat` member (it is optional). The warning text is the design text.
expect {
	got = Publish.request({ origin, version: "0.0.1", token: "jwt1", url: asset_url, facts: [] })
	got.body == js("{'url':'${asset_url}'}")
		and got.url == "http://127.0.0.1:9/v1/releases"
		and Publish.no_facts(h1) == "no probe facts for ${h1}: run tln probe --range <bundle file> before tln publish"
}

reply_of = |status, headers| Ok({ status, headers, body: "" })

# R-AP34: after a 429, a 5xx or no answer, wait and send again, at most 3 times. The wait is `Retry-After` (whole seconds, at most 60 s) or 2 s, 8 s, 30 s. The 4th failure stops.
expect {
	next = |retries, reply| Publish.next({ retries, renewed: Bool.False, reply })
	next(0, reply_of(502, [])) == Wait(2000)
		and next(1, reply_of(502, [])) == Wait(8000)
		and next(2, reply_of(502, [])) == Wait(30000)
		and next(3, reply_of(502, [])) == Stop
		and next(0, reply_of(429, [])) == Wait(2000)
		and next(1, reply_of(503, [])) == Wait(8000)
		and next(0, Err(Timeout)) == Wait(2000)
		and next(2, Err(Failed("refused"))) == Wait(30000)
		and next(3, Err(Timeout)) == Stop
		and next(0, reply_of(429, [("Retry-After", "7")])) == Wait(7000)
		and next(1, reply_of(503, [("retry-after", " 60 ")])) == Wait(60000)
		and next(2, reply_of(429, [("RETRY-AFTER", "120")])) == Wait(60000)
		and next(0, reply_of(429, [("Retry-After", "soon")])) == Wait(2000)
		and next(1, reply_of(429, [("Retry-After", "Wed, 21 Oct 2026 07:28:00 GMT")])) == Wait(8000)
		and next(0, reply_of(429, [("Retry-After", "0")])) == Wait(0)
		and next(3, reply_of(429, [("Retry-After", "7")])) == Stop
}

# R-AP34, R-E6: 200 and 201 are done. A 401 after a first token gets a new token (`Renew`, no wait, once). A second 401 stops. Another 4xx, 3xx and 202 stop, with no wait.
expect {
	next = |retries, renewed, reply| Publish.next({ retries, renewed, reply })
	next(0, Bool.False, reply_of(201, [])) == Done
		and next(2, Bool.True, reply_of(200, [])) == Done
		and next(0, Bool.False, reply_of(401, [])) == Renew
		and next(2, Bool.False, reply_of(401, [])) == Renew
		and next(0, Bool.True, reply_of(401, [])) == Stop
		and next(0, Bool.True, reply_of(502, [])) == Wait(2000)
		and [400, 403, 404, 409, 413, 422, 302, 202, 204].all(|status| next(0, Bool.False, reply_of(status, [])) == Stop)
}

problem = |status, type, detail| js("{'type':'/errors/${type}','title':'T','status':${status.to_str()},'detail':'${detail}'}")

fail_of = |status, type, detail, tries| Publish.failure({ origin: "https://registry.example.org", version: "0.0.1", tries, renewed: Bool.False, reply: Ok({ status, headers: [], body: problem(status, type, detail) }) })

# R-E6, CLI 3 (the 3 texts of the example): a refused write is exit 20 (`rejected`); the text of `label-conflict` and of `forbidden` ends with the advice of the example. After 4 requests a 502 is exit 15 with `4 times`.
expect {
	conflict = fail_of(409, "label-conflict", "the registry has roc-lang/json 2.1.0 with another hash", 1)
	forbidden = fail_of(403, "forbidden", "token claim ref is refs/heads/main, the asset URL has the tag 2.1.0", 1)
	busy = fail_of(502, "upstream", "x", 4)
	conflict.message == "the registry has roc-lang/json 2.1.0 with another hash (/errors/label-conflict). The tag was released again. Release a new version."
		and conflict.kind.name() == "rejected"
		and conflict.kind.code() == 20
		and forbidden.message == "token claim ref is refs/heads/main, the asset URL has the tag 2.1.0 (/errors/forbidden). Run tln publish in a job for the tag."
		and forbidden.kind.code() == 20
		and busy.message == "the registry answered 502 (/errors/upstream) 4 times. Try again later."
		and busy.kind.code() == 15
		and fail_of(502, "upstream", "x", 1).message == "the registry answered 502 (/errors/upstream). Try again later."
}

# R-E6, R-J7: the other answers keep the mapping of `Registry.refuse`: 401 and 422 are 20, 400 is 1, a 429 is 15. `details` has `status` and `type` (R-J7). A body that is not problem details is 15.
expect {
	code = |status, type| fail_of(status, type, "d", 1).kind.code()
	code(401, "unauthenticated") == 20
		and code(422, "not-a-candidate") == 20
		and code(403, "repository-changed") == 20
		and code(400, "bad-request") == 1
		and code(429, "rate-limited") == 15
		and fail_of(422, "not-a-candidate", "d", 1).details == Ok(JsonDoc.Obj([("status", Num(422)), ("type", Text("/errors/not-a-candidate"))]))
		and Publish.failure({ origin, version: "0.0.1", tries: 1, renewed: Bool.False, reply: Ok({ status: 404, headers: [], body: "<html>" }) }).kind.code() == 15
}

# R-AP34, R-E6: no answer after 4 requests is exit 15, with the number of requests in the text (a proposal). With one request: the text of `Registry.no_answer`.
expect {
	four = Publish.failure({ origin, version: "0.0.1", tries: 4, renewed: Bool.False, reply: Err(Timeout) })
	one = Publish.failure({ origin, version: "0.0.1", tries: 1, renewed: Bool.False, reply: Err(Failed("connection refused")) })
	four.message == "the registry ${origin} gave no answer 4 times: no answer in 20 s. The publish may be done. Run the command again."
		and four.kind.code() == 15
		and one.message == "the registry ${origin} gave no answer: connection refused. Try again later."
}

release_body = |hash| js("{'log_index':41,'hash':'${hash}','group':'github.com/acme/json/releases/download/{v}','series':'2','version':'2.1.0','url':'${asset_url}','tag':'2.1.0','roc_version':null,'repo':'acme/json','published_at':1792065600000,'yanked':false,'yank_reason':null,'withdrawn':null,'provenance':['oidc']}")

# R-AP8, R-AP51, R-E6: 201 is a new release, 200 is the same label with the same hash. A 2xx body that is no release is exit 15.
expect {
	body = release_body(h1)
	Publish.answer({ origin, status: 201, body }) == Ok({ created: Bool.True, hash: h1, version: "2.1.0" })
		and Publish.answer({ origin, status: 200, body }) == Ok({ created: Bool.False, hash: h1, version: "2.1.0" })
		and kind_of(Publish.answer({ origin, status: 201, body: "{}" })) == "network"
		and kind_of(Publish.answer({ origin, status: 200, body: "nope" })) == "network"
}

# R-OUT2, R-OUT4 (proposal): the lines and the `data` of a publish. `fact` for 1, `no facts sent` for 0, another text for a release that is there already.
expect {
	run = { owner: "acme", repo: "json", tag: "2.1.0", hash: h1, created: Bool.True, facts: 2 }
	Publish.lines(run) == ["published acme/json 2.1.0: ${h1}, 2 facts sent\n"]
		and Publish.lines({ ..run, facts: 1 }) == ["published acme/json 2.1.0: ${h1}, 1 fact sent\n"]
		and Publish.lines({ ..run, facts: 0 }) == ["published acme/json 2.1.0: ${h1}, no facts sent\n"]
		and Publish.lines({ ..run, created: Bool.False }) == ["acme/json 2.1.0 is published already: ${h1}, 2 facts sent\n"]
		and Publish.data(run).render() == js("{'publish':{'repository':'acme/json','tag':'2.1.0','hash':'${h1}','created':true,'facts':2}}")
		and Publish.data({ ..run, created: Bool.False, facts: 0 }).render() == js("{'publish':{'repository':'acme/json','tag':'2.1.0','hash':'${h1}','created':false,'facts':0}}")
}

# Q32, R-EC2: the `direct` registry is exit 2 (`Usage`).
expect {
	got = Publish.direct({})
	got.kind.name() == "usage"
		and got.message == "tln publish needs a registry, and the registry is direct. Set --registry, TALON_REGISTRY or registry in config.toml."
}

# Q510, R-PUB4 item 4: with more than 500 facts the 500 of the newest nightlies go (the oldest is dropped), sorted oldest first, with one warning that names the numbers and the hash. 500 facts: no warning.
expect {
	tags = nights(501)
	all = tags.map(|n| fact(h1, n, "any", Pass, ""))
	got = Publish.facts({ hash: h1, stored: tags.map_with_index(|_, i| fact(h1, tags.get(500 - i) ?? "", "any", Pass, "")) })
	exact = Publish.facts({ hash: h1, stored: all.take_first(500) })
	got.list.len() == 500
		and got.list.first() == Ok(wire(tags.get(1) ?? "", "pass"))
		and got.list.last() == Ok(wire(tags.get(500) ?? "", "pass"))
		and got.warning == Ok("sent 500 of 501 facts for ${h1}: the registry takes at most 500 for a publish")
		and exact.list.len() == 500
		and exact.warning == Err(None)
}

# Q517, R-PUB4 item 10: the warning for a `compat.db` that cannot be read.
expect {
	Publish.unread("busy") == "compat.db could not be read (busy): publishing with no probe facts"
		and Publish.unread("disk full") == "compat.db could not be read (disk full): publishing with no probe facts"
}

# Q508, R-PUB4 items 1, 2: `--offline` is exit 15 (network), an operand is exit 2 (usage).
expect {
	off = Publish.offline({})
	off.kind.code() == 15
		and off.message == "tln publish needs the network: --offline sends no request"
		and Publish.operand([]) == Ok({})
		and msg_of(Publish.operand(["x", "y"])) == "tln publish takes no argument: 'x'"
		and kind_of(Publish.operand(["x"])) == "usage"
}

# Q516, R-E6 (proposals): after the retries a 429 and a busy 503 are exit 15 with the text of `Registry.refuse` and `after 4 requests`; a 401 after the new token is exit 20 with the detail and `the registry refused the new token too`. With one request the texts are those of `Registry.refuse`.
expect {
	of = |status, type, headers, tries, renewed| Publish.failure({ origin: "https://registry.example.org", version: "0.0.1", tries, renewed, reply: Ok({ status, headers, body: problem(status, type, "D") }) })
	limited = of(429, "rate-limited", [("Retry-After", "7")], 4, Bool.False)
	busy = of(503, "busy", [("Retry-After", "7")], 4, Bool.False)
	busy_none = of(503, "busy", [], 4, Bool.False)
	refused = of(401, "unauthenticated", [], 2, Bool.True)
	limited.message == "the registry answered 429 (/errors/rate-limited) after 4 requests. Try again in 7 s."
		and limited.kind.code() == 15
		and busy.message == "the registry is busy (503) after 4 requests. Try again in 7 s."
		and busy_none.message == "the registry is busy (503) after 4 requests. Try again later."
		and busy.kind.code() == 15
		and refused.message == "D (/errors/unauthenticated): the registry refused the new token too."
		and refused.kind.code() == 20
		and of(401, "unauthenticated", [], 1, Bool.False).message == "D (/errors/unauthenticated). Fix the release or the workflow, then run the command again."
		and of(429, "rate-limited", [("Retry-After", "7")], 1, Bool.False).message == "the registry answered 429 (/errors/rate-limited). Try again in 7 s."
}

# R-TP12, R-E6, R-J7 (slice 253, Q253-1, Q253-2; follows the recommendation): a 403 `repository-changed` with `issues_url` is the detail, then the advice of R-TP12, then the URL (the text of `MoveCheck.failure`, Q251-8). Exit 20. `details` has `status` and `type` only.
expect {
	body = js("{'type':'/errors/repository-changed','title':'Repository changed','status':403,'detail':'acme/json is bound to another GitHub account (repository id 812345)','issues_url':'https://github.com/roc-talon/talon/issues'}")
	got = Publish.failure({ origin: "https://registry.example.org", version: "0.0.1", tries: 1, renewed: Bool.False, reply: Ok({ status: 403, headers: [], body }) })
	got.message == "acme/json is bound to another GitHub account (repository id 812345). Only the registry operator can change this. Open an issue: https://github.com/roc-talon/talon/issues"
		and got.kind.code() == 20
		and got.details == Ok(JsonDoc.Obj([("status", Num(403)), ("type", Text("/errors/repository-changed"))]))
}

# R-TP12, R-AP34 (slice 253, Q253-3): a 403 `repository-changed` is a refusal, not a retry: after 4 requests (`tries` 4) with a 403 the text is the same. The `issues_url` text applies only to the type `repository-changed`: another 403 with an `issues_url` member keeps its text.
expect {
	url = "'issues_url':'https://github.com/roc-talon/talon/issues'"
	changed = js("{'type':'/errors/repository-changed','title':'T','status':403,'detail':'D',${url}}")
	other = js("{'type':'/errors/forbidden','title':'T','status':403,'detail':'D',${url}}")
	of = |body, tries| Publish.failure({ origin: "https://registry.example.org", version: "0.0.1", tries, renewed: Bool.False, reply: Ok({ status: 403, headers: [], body }) })
	of(changed, 4).message == "D. Only the registry operator can change this. Open an issue: https://github.com/roc-talon/talon/issues"
		and of(other, 1).message == "D (/errors/forbidden). Run tln publish in a job for the tag."
}

# R-TP12 (slice 253, Q253-3, follows the recommendation): a 403 `repository-changed` with no `issues_url` (a registry that has no setting) keeps the text of `Registry.refuse`, exit 20.
expect {
	got = fail_of(403, "repository-changed", "D", 1)
	got.message == "D (/errors/repository-changed). Fix the release or the workflow, then run the command again."
		and got.kind.code() == 20
}

# Slice 281a. R-PUB2 R-DI3 R-DI5 R-PU6 Q662 (B7, T19; text: slice 281 section 7, a proposal, TW24): a release whose tag has text after `X.Y.Z` that is not a semver pre-release is no candidate,
# so `tln publish` stops with exit 2 (`Usage`) before the token, as for a flagged prerelease, and the registry never gets a request that it answers with 422. `<rest>` is the text after `X.Y.Z`.
# A tag with a semver pre-release and no GitHub flag (`0.26.0-rc1`) is a candidate: the asset URL. Red before 281a: the 5 refused tags go on (`Ident.of_url` is `Ok`).
expect {
	flags = "'draft':false,'prerelease':false,"
	of_tag = |tag| Publish.asset({ api: "https://api.github.com", owner: "acme", repo: "json", tag, now: 1792065600, reply: ok_reply(release(tag, flags, [pkg(tag, h1)])) })
	text = |tag, rest| "the release ${tag} of acme/json has the text '${rest}' after its version. Only a semver pre-release (-rc1, -beta.2) can follow X.Y.Z."
	rows = [("0.26.0+meta", "+meta"), ("0.26.0_x", "_x"), ("0.26.0-rc1+b", "-rc1+b"), ("0.26.0-", "-"), ("0.26.0-01", "-01")]
	bad = rows.keep_if(|(tag, rest)| msg_of(of_tag(tag)) != text(tag, rest) or kind_of(of_tag(tag)) != "usage").map(|(tag, _)| (tag, msg_of(of_tag(tag))))
	dbg bad
	bad == [] and of_tag("0.26.0-rc1") == Ok("https://github.com/acme/json/releases/download/0.26.0-rc1/${h1}.tar.zst")
}

# ---- Slice 279b, moved from research/slice-279b/PublishAssets.roc.txt (the stub `Publish.assets` exists: red by "todo" until the code step) ----

assets_of = |reply| Publish.assets({ api: "https://api.github.com", owner: "acme", repo: "json", tag: "2.1.0", now: 1792065600, reply })

named = |tag, file| js("{'name':'${file}.tar.zst','size':1234,'browser_download_url':'https://github.com/acme/json/releases/download/${tag}/${file}.tar.zst'}")

# L0-B10. R-PUB2 R-DI4 R-DI5 Q658 part 2 Q664 Q279-8 (A) (B9): a release with 3 packages (the assets of roc-signals 0.8.0: `engine-`, bare, `signals-`) gives 3 URLs in the order of the
# assets, and the other files do not count. 2 `engine-` assets stop with exit 2 (P9), also when a bare asset is there; 2 bare assets stop with the bare text. A space in a name: not a package asset.
expect {
	flags = "'draft':false,'prerelease':false,"
	at = |file| "https://github.com/acme/json/releases/download/2.1.0/${file}.tar.zst"
	e = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
	b = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"
	s = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"
	other = js("{'name':'runtime.mjs','size':5,'browser_download_url':'https://github.com/acme/json/releases/download/2.1.0/runtime.mjs'}")
	three = release("2.1.0", flags, [named("2.1.0", "engine-${e}"), other, named("2.1.0", b), named("2.1.0", "signals-${s}")])
	two_engine = release("2.1.0", flags, [named("2.1.0", b), named("2.1.0", "engine-${e}"), named("2.1.0", "engine-${s}")])
	two_bare = release("2.1.0", flags, [named("2.1.0", b), named("2.1.0", e)])
	space = release("2.1.0", flags, [named("2.1.0", "engine x-${e}"), named("2.1.0", b)])
	assets_of(ok_reply(three)) == Ok([at("engine-${e}"), at(b), at("signals-${s}")])
		and assets_of(ok_reply(release("2.1.0", flags, [named("2.1.0", "engine-${e}")]))) == Ok([at("engine-${e}")])
		and msg_of(assets_of(ok_reply(two_engine))) == "the release 2.1.0 of acme/json has 2 package assets with the prefix engine- (${e}, ${s}). A release has one for each prefix."
		and kind_of(assets_of(ok_reply(two_engine))) == "usage"
		and msg_of(assets_of(ok_reply(two_bare))) == "the release 2.1.0 of acme/json has 2 package assets with no prefix (${b}, ${e}). A release has one for each prefix."
		and assets_of(ok_reply(space)) == Ok([at(b)])
}

# Slice 279c (decision 3, R-PUB2 R-J5 R-OUT2, TW24 P11): `Publish.with_published` puts the packages that are published already in `error.details.published`, the last member (after `status` and `type` of a registry refusal). Each is the object of `data.publish`. Kind and message do not change. No package: the failure as it is.
expect {
	run = { owner: "acme", repo: "json/engine", tag: "2.1.0", hash: h1, created: Bool.True, facts: 4 }
	obj = JsonDoc.Obj([("repository", JsonDoc.Text("acme/json/engine")), ("tag", JsonDoc.Text("2.1.0")), ("hash", JsonDoc.Text(h1)), ("created", JsonDoc.Flag(Bool.True)), ("facts", JsonDoc.Num(4))])
	plain = Fail.new(Usage, "x")
	refused = fail_of(422, "not-a-candidate", "d", 1)
	got_plain = Publish.with_published(plain, [run])
	got_refused = Publish.with_published(refused, [run, run])
	Publish.with_published(plain, []) == plain
		and got_plain.details == Ok(JsonDoc.Obj([("published", JsonDoc.Arr([obj]))]))
		and got_plain.kind == plain.kind
		and got_plain.message == plain.message
		and got_refused.details == Ok(JsonDoc.Obj([("status", JsonDoc.Num(422)), ("type", JsonDoc.Text("/errors/not-a-candidate")), ("published", JsonDoc.Arr([obj, obj]))]))
}
