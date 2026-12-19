import bot.Bot
import lib.Fail
import records.Work

BotTest :: [].{}

# Slice 223 (Registry R-MX1, R-MX4, R-MX10, R-MX13, R-MX15, R-MX17, R-AP2, R-AP6, R-AP10, R-AP39, R-AP40): the pure part of the compat bot. The flow is the L2 cases `bot/b1` to `bot/b21`. The work-list and audit decoders are in the records tests (slice 104k, Design Q575).
# Texts of the bot (stdout, stderr, the job words) are proposals for the review (R-OUT2, TW24); the readings are the questions Q1 to Q8 of docs/slices/223-compat-bot.md.
# ' stands for " in a JSON text.

ha = "3JF3sEqM796hk5WFqA6EtmEwJQ9quALszsfJyvXNQKy3"

hb = "4Ss5JMkXAD9Z7cktFEdrqeMuT6jGMF1pVozTyPHZ6zT4"

hc = "7tj9biW3KRJ7EEWmVUGigHiouCTXhV2dzcyvwma7Cyu7"

hd = "29d2S7vB453rNYFdR5Ycwt7y9haRT5fwVwL9zTmBhfV2"

tag = "nightly-2026-10-29-aaaaaaa"

origin = "http://127.0.0.1:9"

js = |text| text.replace_each("'", "\"")

# The stdout of `tln probe --json` for a unit check (the form of ProbeCmd `data`, kind unit).
unit_doc = |hash, compiler, outcome| js("{'schema':1,'command':'probe','ok':true,'data':{'kind':'unit','hash':'${hash}','label':'acme/json 2.1.0','compiler':'${compiler}','outcome':'${outcome}','modules':[],'probes':1},'error':null}")

# "none" or the result of a row, to compare in one `expect`.
row_text : Try(_, Str) -> Str
row_text = |r| match r {
	Ok(row) => "${row.hash} ${row.nightly} ${row.target} ${row.result} ${if (row.error_digest.is_err()) "null" else "digest"}"
	Err(_) => "none"
}

# R-AP6, R-AP39, R-AP40, R-AP2, R-AP10: the URL of each route.
expect {
	u = |route| Bot.url({ origin, route })
	u(Put(tag)) == "http://127.0.0.1:9/v1/toolchains/${tag}" and u(Sweeps(tag)) == "http://127.0.0.1:9/v1/sweeps/${tag}" and u(Audit(200)) == "http://127.0.0.1:9/v1/compat_hints?audit=200" and u(Artifact(ha)) == "http://127.0.0.1:9/v1/artifacts/${ha}" and u(Compat) == "http://127.0.0.1:9/v1/compat"
}

# R-AP2, R-MX18 item 1 (Q566): the URL of the first release that is not withdrawn (a yanked one counts).
expect {
	rel = |url, withdrawn, yanked| "{'url':'${url}','withdrawn':${withdrawn},'yanked':${yanked}}"
	good = "https://github.com/acme/json/releases/download/2.1.0/${ha}.tar.zst"
	body = js("{'artifact':{},'releases':[${rel("https://x/gone", "1792065600000", "false")},${rel(good, "null", "true")},${rel("https://x/y", "null", "false")}],'repos':[]}")
	only_withdrawn = js("{'artifact':{},'releases':[${rel("https://x/gone", "1792065600000", "false")}],'repos':[]}")
	Bot.release_url(body) == Ok(good) and Bot.release_url(only_withdrawn) == Err(NoRelease) and Bot.release_url(js("{'artifact':{},'releases':[],'repos':[]}")) == Err(NoRelease) and Bot.release_url("x").is_err()
}

# R-MX15, R-PB1, R-PB7 (Q1): the 2 jobs of one unit probe.
expect {
	Bot.fetch_job({ dir: "/t", hash: ha, url: "https://h/a.tar.zst" }) == ["curl", "-fsSL", "--output", "/t/${ha}.tar.zst", "https://h/a.tar.zst"] and Bot.probe_job({ dir: "/t", tag, hash: ha }) == ["env", "ROC_TOOLCHAIN=${tag}", "tln", "probe", "--json", "--yes", "/t/${ha}.tar.zst"]
}

# R-MX17, R-AP10: the row of a probe: the 4 results, the target any, no digest.
expect {
	r = |outcome| row_text(Bot.row({ tag, hash: ha, stdout: unit_doc(ha, tag, outcome) }))
	r("pass") == "${ha} ${tag} any pass null" and r("fail") == "${ha} ${tag} any fail null" and r("hang") == "${ha} ${tag} any hang null" and r("crash") == "${ha} ${tag} any crash null"
}

# R-MX17, R-MX18 item 5 (Q570): the compiler is compared by the nightly id, so the 2 forms of a tag are equal; another date is no row.
expect {
	july = "nightly-2026-07-31-123c5d7"
	got = |compiler| row_text(Bot.row({ tag: july, hash: ha, stdout: unit_doc(ha, compiler, "pass") }))
	got("nightly-2026-July-31-123c5d7") == "${ha} ${july} any pass null" and got(july) == "${ha} ${july} any pass null" and got("nightly-2026-08-01-123c5d7") == "none"
}

# R-MX17 (Q570): no row for an answer that is not a unit check of this hash on this nightly.
expect {
	none = |stdout| row_text(Bot.row({ tag, hash: ha, stdout })) == "none"
	failed = js("{'schema':1,'command':'probe','ok':false,'data':null,'error':{'kind':'internal','code':1,'message':'no fact','details':null}}")
	range = js("{'schema':1,'command':'probe','ok':true,'data':{'kind':'range','hash':'${ha}','label':'x','range':null,'probes':3,'downloads':0},'error':null}")
	none(failed) and none(range) and none(unit_doc(hb, tag, "pass")) and none(unit_doc(ha, "nightly-2026-10-28-bbbbbbb", "pass")) and none("") and none("not json")
}

# R-MX4: the sweep of the run: the bound is the log size of the read, and it goes only when each missing hash has a row.
expect {
	work : Work.Answer
	work = { log_size: 8, members: 3, missing: [ha, hb], sweep: Err(None) }
	full = Bot.sweep({ tag, work, rowed: [hb, hc, ha] })
	open = Bot.sweep({ tag, work, rowed: [ha] })
	none_missing = Bot.sweep({ tag, work: { ..work, missing: [] }, rowed: [] })
	full == Ok({ nightly: tag, target: "any", upto_log_index: 8 }) and open == Err(None) and none_missing == Ok({ nightly: tag, target: "any", upto_log_index: 8 })
}

# R-MX13, R-MX10: the audit groups: one group for each nightly, the unit pairs only (a smoke pair is Q3).
expect {
	n2 = "nightly-2026-10-20-bbbbbbb"
	pair = |hash, nightly, target| { hash, nightly, target, pass_count: 1, fail_count: 1, crash_count: 0 }
	Bot.audit_groups([pair(ha, tag, "any"), pair(hb, tag, "x64glibc"), pair(hc, n2, "any"), pair(hd, tag, "any")]) == [{ nightly: tag, hashes: [ha, hd] }, { nightly: n2, hashes: [hc] }] and Bot.audit_groups([pair(hb, tag, "x64glibc")]) == [] and Bot.audit_groups([]) == []
}

# R-MX18 item 2 (Q720, B1, B2): the newest nightly of the GitHub list (newest first): one tag, no `-safe` twin, no other tag. Slice 270: this replaces the test of `Bot.tags` (all nightlies, oldest first).
expect {
	item = |t| "{'tag_name':'${t}','draft':false,'prerelease':false}"
	n1 = "nightly-2026-12-18-7727458"
	n2 = "nightly-2026-12-17-47f9cd2"
	live = js("[${item("${n1}-safe")},${item(n1)},${item("${n2}-safe")},${item(n2)}]")
	other_first = js("[${item("latest")},${item(n2)},${item(n1)}]")
	only_safe = js("[${item("${n1}-safe")},${item("${n2}-safe")}]")
	Bot.newest_nightly(live) == Ok(n1) and Bot.newest_nightly(other_first) == Ok(n2) and Bot.newest_nightly(js("[${item(n1)}]")) == Ok(n1) and Bot.newest_nightly(only_safe) == Err(None) and Bot.newest_nightly("[]") == Err(None) and Bot.newest_nightly(js("[{'tag_name':'latest'}]")) == Err(None) and Bot.newest_nightly("{}").is_err() and Bot.newest_nightly("x").is_err()
}

# R-MX18 item 2 (Q720, B4): the newest stable release of the list of roc-lang/roc: `X.Y.Z`, not a draft, not a prerelease. The real tags of 2026-12-19 and the traps: a draft and a prerelease with an `X.Y.Z` tag, an RC, an alpha tag.
expect {
	item = |t, draft, pre| "{'tag_name':'${t}','draft':${draft},'prerelease':${pre}}"
	live = js("[${item("0.1.0", "false", "false")},${item("0.1.0-RC2", "false", "true")},${item("0.1.0_RC1", "false", "true")},${item("alpha4-rolling", "false", "false")},${item("alpha3-rolling", "false", "false")},${item("0.0.0-alpha2-rolling", "false", "false")},${item("nightly", "false", "true")}]")
	traps = js("[${item("0.1.2", "true", "false")},${item("0.1.1", "false", "true")},${item("0.1.0-RC2", "false", "false")},${item("alpha4-rolling", "false", "false")},${item("0.1.0", "false", "false")},${item("0.0.9", "false", "false")}]")
	two = js("[${item("0.1.1", "false", "false")},${item("0.1.0", "false", "false")}]")
	no_flags = js("[{'tag_name':'0.1.0'}]")
	Bot.newest_release(live) == Ok("0.1.0") and Bot.newest_release(traps) == Ok("0.1.0") and Bot.newest_release(two) == Ok("0.1.1") and Bot.newest_release(no_flags) == Ok("0.1.0") and Bot.newest_release(js("[${item("alpha4-rolling", "false", "false")},${item("0.1.0-RC2", "false", "true")}]")) == Err(None) and Bot.newest_release("[]") == Err(None) and Bot.newest_release("{}").is_err() and Bot.newest_release("x").is_err()
}

# R-MX18 item 2 (Q720, B3): the operand forms. A nightly tag (the 2 forms of the month are read by `Nightlies.parts`) and a release tag `X.Y.Z` are good. A prerelease, a `-safe` tag, `v0.1.0` and other text are not.
expect {
	good = ["nightly-2026-12-18-7727458", "0.1.0", "0.1.1", "10.20.30"].all(|t| Bot.operand_ok(t))
	bad = ["0.1.0-RC2", "0.1.0_RC1", "alpha4-rolling", "nightly-2026-12-18-7727458-safe", "v0.1.0", "0.1", "0.1.0.0", "1.2.x", "latest", "nightly", ""].all(|t| !Bot.operand_ok(t))
	rel = ["0.1.0", "0.0.0", "12.0.3"].all(|t| Bot.is_release_tag(t)) and ["0.1.0-RC2", "0.1.0_RC1", "0.1.0-safe", "nightly-2026-12-18-7727458", "0.1", "0..1", "-1.0.0", "1.0.0 ", ""].all(|t| !Bot.is_release_tag(t))
	good and bad and rel
}

# R-MX18 item 2 (Q720, Q567 changed): the URL of each list. One request, per_page=30 (the doc of `Bot.list_url` says why).
expect {
	Bot.list_url(Releases) == "https://api.github.com/repos/roc-lang/roc/releases?per_page=30" and Bot.list_url(Nightlies) == "https://api.github.com/repos/roc-lang/nightlies/releases?per_page=30"
}

# R-MX18 item 2, item 13 (Q720 changes Q596, Q582): a list that failed or has no wanted tag is exit 15 (kind network) at the END of the run: the texts name the list.
expect {
	got = |list, found| {
		f = Bot.list_fail({ list, found })
		(f.kind.name(), f.kind.code(), f.message)
	}
	tail = "The bot went on with the other list, and the next run starts again."
	got(Releases, Failed("503")) == ("network", 15, "the list of releases at api.github.com did not answer (503). ${tail}") and got(Nightlies, Failed("no answer")) == ("network", 15, "the list of nightlies at api.github.com did not answer (no answer). ${tail}") and got(Releases, Empty(8)) == ("network", 15, "the list of releases at api.github.com has no release tag (8 releases read). ${tail}") and got(Nightlies, Empty(7)) == ("network", 15, "the list of nightlies at api.github.com has no nightly tag (7 releases read). ${tail}")
}

# R-MX18 item 1, R-MX17 (Q720, B7): the row of a probe on a release. The compiler id of the probe is the release tag, which is no nightly id: the row is good when it is equal to the tag. Another release is no fact.
expect {
	r = |t, compiler| row_text(Bot.row({ tag: t, hash: ha, stdout: unit_doc(ha, compiler, "pass") }))
	r("0.1.0", "0.1.0") == "${ha} 0.1.0 any pass null" and r("0.1.0", "0.1.1") == "none" and r("0.1.0", tag) == "none" and r(tag, "0.1.0") == "none"
}

# R-MX13 (Q720, B7): the audit groups take a release tag as they take a nightly: one group for each tag text, in the order of the first pair. The probe job runs on the release.
expect {
	pair = |hash, nightly, target| { hash, nightly, target, pass_count: 1, fail_count: 1, crash_count: 0 }
	Bot.audit_groups([pair(ha, "0.1.0", "any"), pair(hb, tag, "any"), pair(hc, "0.1.0", "any")]) == [{ nightly: "0.1.0", hashes: [ha, hc] }, { nightly: tag, hashes: [hb] }] and Bot.probe_job({ dir: "/t", tag: "0.1.0", hash: ha }) == ["env", "ROC_TOOLCHAIN=0.1.0", "tln", "probe", "--json", "--yes", "/t/${ha}.tar.zst"]
}

# R-MX18 item 7 (Q572): a work list with nothing to do: no `missing` and a sweep bound that is at least the log size.
expect {
	row = |bound| Ok({ nightly: tag, target: "any", time: 1767225609000, upto_log_index: bound })
	work : Work.Answer
	work = { log_size: 8, members: 3, missing: [], sweep: row(8) }
	Bot.done(work) and Bot.done({ ..work, sweep: row(9) }) and !Bot.done({ ..work, sweep: row(7) }) and !Bot.done({ ..work, sweep: Err(None) }) and !Bot.done({ ..work, missing: [ha] })
}

# R-MX18 item 7 (Q572, R-AP46): the chunks of 500 rows, the sweep only in the last one.
expect {
	one = { hash: ha, nightly: tag, target: "any", result: "pass", error_digest: Err(None) }
	sweep = { nightly: tag, target: "any", upto_log_index: 8 }
	sizes = |posts| posts.map(|p| p.rows.len())
	sweeps = |posts| posts.map(|p| p.sweep.is_ok())
	p501 = Bot.chunks({ rows: List.repeat(one, 501), sweep: Ok(sweep) })
	p500 = Bot.chunks({ rows: List.repeat(one, 500), sweep: Ok(sweep) })
	p1000 = Bot.chunks({ rows: List.repeat(one, 1000), sweep: Err(None) })
	p0 = Bot.chunks({ rows: [], sweep: Ok(sweep) })
	sizes(p501) == [500, 1] and sweeps(p501) == [Bool.False, Bool.True] and sizes(p500) == [500] and sweeps(p500) == [Bool.True] and sizes(p1000) == [500, 500] and sweeps(p1000) == [Bool.False, Bool.False] and sizes(p0) == [0] and sweeps(p0) == [Bool.True] and Bot.chunks({ rows: [], sweep: Err(None) }) == []
}

# R-MX18 item 13 (Q585): the failure texts, the kinds and the exit codes. A real problem body (R-AP21). No text has a token.
expect {
	origin_ = "http://127.0.0.1:9"
	problem : Str, U16 -> Str
	problem = |type, status| js("{'type':'/errors/${type}','title':'T','status':${status.to_str()},'detail':'D'}")
	got : [Put(Str), Post(Str), PostAudit(Str), List, GetSweeps(Str), GetAudit, GetArtifact(Str)], Try({ status : U16, body : Str }, [NoAnswer(Str)]) -> (Str, I32, Str)
	got = |step, reply| {
		f = Bot.failure({ origin: origin_, step, reply })
		(f.kind.name(), f.kind.code(), f.message)
	}
	token_text = |type, detail| "the registry ${origin_} refused the OIDC token of this run (/errors/${type}): ${detail}. Check that the run is the workflow of BOT_WORKFLOW_REF on the default branch of BOT_REPOSITORY_ID (R-TP7) and that the job has permissions: id-token: write."
	fault_text = |step, type| "the registry ${origin_} refused the ${step} (/errors/${type}): D. The bot stops. This is a fault of the bot or of the registry data, not of the run."
	gave_up = |step, what| "the registry ${origin_} did not take the ${step} after 4 requests (${what}). The bot stops, and the next run starts again."
	r401 = got(Post(tag), Ok({ status: 401, body: problem("unauthenticated", 401) }))
	r403 = got(Put(tag), Ok({ status: 403, body: problem("forbidden", 403) }))
	r422 = got(Put(tag), Ok({ status: 422, body: problem("not-a-candidate", 422) }))
	r404 = got(PostAudit(tag), Ok({ status: 404, body: problem("not-found", 404) }))
	r400 = got(Post(tag), Ok({ status: 400, body: problem("bad-request", 400) }))
	r409 = got(Post(tag), Ok({ status: 409, body: problem("label-conflict", 409) }))
	n503 = got(Post(tag), Ok({ status: 503, body: problem("busy", 503) }))
	n429 = got(Put(tag), Ok({ status: 429, body: problem("rate-limited", 429) }))
	n502 = got(PostAudit(tag), Ok({ status: 502, body: problem("upstream", 502) }))
	none = got(Put(tag), Err(NoAnswer("no answer in 20 s")))
	all = [r401, r403, r422, r404, r400, r409, n503, n429, n502, none]
	no_token = all.all(|(_, _, m)| !m.contains("Bearer") and !m.contains("jwt") and !m.contains("eyJ"))
	r401 == ("rejected", 20, token_text("unauthenticated", "D")) and r403 == ("rejected", 20, token_text("forbidden", "D")) and r422 == ("rejected", 20, fault_text("put ${tag}", "not-a-candidate")) and r404 == ("rejected", 20, fault_text("post audit ${tag}", "not-found")) and r400 == ("rejected", 20, fault_text("post ${tag}", "bad-request")) and r409 == ("rejected", 20, fault_text("post ${tag}", "label-conflict")) and n503 == ("network", 15, gave_up("post ${tag}", "503")) and n429 == ("network", 15, gave_up("put ${tag}", "429")) and n502 == ("network", 15, gave_up("post audit ${tag}", "502")) and none == ("network", 15, gave_up("put ${tag}", "no answer")) and no_token
}

# R-MX18 items 13, 14 (Q594): `Bot.failure` for the 3 read steps `get sweeps <tag>`, `get audit` and `get artifact <hash>`: no answer, 429, 5xx and busy after the retries are 15; a 4xx is 20. No text has a token.
expect {
	problem : Str, U16 -> Str
	problem = |type, status| js("{'type':'/errors/${type}','title':'T','status':${status.to_str()},'detail':'D'}")
	got : [Put(Str), Post(Str), PostAudit(Str), List, GetSweeps(Str), GetAudit, GetArtifact(Str)], Try({ status : U16, body : Str }, [NoAnswer(Str)]) -> (Str, I32, Str)
	got = |step, reply| {
		f = Bot.failure({ origin, step, reply })
		(f.kind.name(), f.kind.code(), f.message)
	}
	gave_up = |step, what| "the registry ${origin} did not take the ${step} after 4 requests (${what}). The bot stops, and the next run starts again."
	fault = |step, type| "the registry ${origin} refused the ${step} (/errors/${type}): D. The bot stops. This is a fault of the bot or of the registry data, not of the run."
	a = got(GetSweeps(tag), Err(NoAnswer("no answer in 20 s")))
	b = got(GetAudit, Ok({ status: 429, body: problem("rate-limited", 429) }))
	c = got(GetArtifact(ha), Ok({ status: 503, body: problem("busy", 503) }))
	d = got(GetSweeps(tag), Ok({ status: 502, body: problem("upstream", 502) }))
	e = got(GetSweeps(tag), Ok({ status: 404, body: problem("not-found", 404) }))
	f = got(GetAudit, Ok({ status: 400, body: problem("bad-request", 400) }))
	g = got(GetArtifact(ha), Ok({ status: 404, body: problem("not-found", 404) }))
	no_token = [a, b, c, d, e, f, g].all(|(_, _, m)| !m.contains("Bearer") and !m.contains("jwt") and !m.contains("eyJ"))
	a == ("network", 15, gave_up("get sweeps ${tag}", "no answer")) and b == ("network", 15, gave_up("get audit", "429")) and c == ("network", 15, gave_up("get artifact ${ha}", "503")) and d == ("network", 15, gave_up("get sweeps ${tag}", "502")) and e == ("rejected", 20, fault("get sweeps ${tag}", "not-found")) and f == ("rejected", 20, fault("get audit", "bad-request")) and g == ("rejected", 20, fault("get artifact ${ha}", "not-found")) and no_token
}

# Slice 229 (Design Q606, Registry R-MX18): the stats of the probes of the bot.

st = |wall_ms, cpu_ms, rss_kb| { wall_ms, cpu_ms, rss_kb }

# Q606 item 1: the numbers of GNU time (`%e %U %S %M`): wall ms, CPU ms (user plus system), RSS KB. The first line of a failed command is ignored. 2 decimals are exact ms.
expect {
	Bot.time_stats("12.34 5.67 0.89 123456\n") == Ok(st(12340, 6560, 123456)) and Bot.time_stats("0.07 0.00 0.01 9") == Ok(st(70, 10, 9)) and Bot.time_stats("Command exited with non-zero status 1\n3.00 1.00 0.50 2048\n") == Ok(st(3000, 1500, 2048)) and Bot.time_stats("Command terminated by signal 9\n0.10 0.00 0.00 100\n") == Ok(st(100, 0, 100))
}

# Q606 item 1, the bad text: a missing or bad time file gives `Err`, never a crash.
expect {
	bad = |text| Bot.time_stats(text).is_err()
	bad("") and bad("\n") and bad("garbage") and bad("Command exited with non-zero status 1\n") and bad("1.00 2.00 3.00") and bad("1.00 x 3.00 4") and bad("1.00 2.00 3.00 4 5") and bad("-1.00 2.00 3.00 4")
}

# Q606 item 1: the probe job runs under GNU time, `-o` keeps the stats out of stdout. The job of R-MX15 is the tail, not changed.
expect {
	argv = Bot.probe_job({ dir: "/t", tag, hash: ha })
	Bot.timed_job({ time_file: "/t/${ha}.time", argv }) == ["/usr/bin/time", "-f", "%e %U %S %M", "-o", "/t/${ha}.time"].concat(argv) and Bot.time_file({ dir: "/t", hash: ha }) == "/t/${ha}.time" and Bot.probe_job({ dir: "/t", tag, hash: ha }) == ["env", "ROC_TOOLCHAIN=${tag}", "tln", "probe", "--json", "--yes", "/t/${ha}.tar.zst"]
}

# Q606 item 3 (proposal, R-OUT2): the `repo` column is the `repo` of the release that `release_url` picks. A withdrawn first release is skipped. No release or no `repo`: the empty text.
expect {
	rel = |repo, withdrawn| "{'url':'https://x/${repo}','repo':'${repo}','withdrawn':${withdrawn},'yanked':false}"
	body = js("{'artifact':{},'releases':[${rel("gone/one", "1792065600000")},${rel("acme/json", "null")},${rel("other/two", "null")}],'repos':[]}")
	Bot.release_repo(body) == "acme/json" and Bot.release_repo(js("{'artifact':{},'releases':[],'repos':[]}")) == "" and Bot.release_repo(js("{'artifact':{},'releases':[{'url':'https://x/y','withdrawn':null}],'repos':[]}")) == "" and Bot.release_repo(js("{'artifact':{},'releases':[{'url':'https://x/y','repo':null,'withdrawn':null}],'repos':[]}")) == "" and Bot.release_repo("x") == ""
}

# Q606 item 3 (proposal, R-OUT2): the 2 header lines and the monthly file name (UTC, the month of the time).
expect {
	Bot.header(Probes) == "run,time,nightly,hash,repo,target,result,wall_ms,cpu_ms,rss_kb" and Bot.header(Runs) == "run,time,tags,probes,no_stats,wall_ms,cpu_ms,rss_kb" and Bot.month_file(1792065600) == "2026-10.csv" and Bot.month_file(1793491199) == "2026-10.csv" and Bot.month_file(1793491200) == "2026-11.csv" and Bot.month_file(0) == "1970-01.csv"
}

# Q606 item 3 (proposal): the CSV line of a probe. `Err` stats give 3 empty fields. A field with a comma or a quote is quoted (RFC 4180).
expect {
	line = |repo, stats| Bot.probe_line({ run: "9001", time: 1792065600, nightly: tag, hash: ha, repo, target: "any", result: "pass", stats })
	line("acme/json", Ok(st(12340, 6560, 123456))) == "9001,2026-10-15T12:00:00Z,${tag},${ha},acme/json,any,pass,12340,6560,123456" and line("acme/json", Err("no time file")) == "9001,2026-10-15T12:00:00Z,${tag},${ha},acme/json,any,pass,,," and line("", Ok(st(1, 2, 3))) == "9001,2026-10-15T12:00:00Z,${tag},${ha},,any,pass,1,2,3" and line("a,b\"c", Ok(st(1, 2, 3))) == "9001,2026-10-15T12:00:00Z,${tag},${ha},\"a,b\"\"c\",any,pass,1,2,3"
}

# Q606 item 3 (proposal): the CSV line of a run: the counts, the sums over the probes that have stats, the largest RSS. No probe: zeros.
expect {
	run = |probes| Bot.run_line({ run: "9001", time: 1792065600, tags: 1, probes })
	run([Ok(st(12340, 6560, 123456)), Err("none"), Ok(st(3000, 1500, 2048))]) == "9001,2026-10-15T12:00:00Z,1,3,1,15340,8060,123456" and run([]) == "9001,2026-10-15T12:00:00Z,1,0,0,0,0,0" and run([Err("none")]) == "9001,2026-10-15T12:00:00Z,1,1,1,0,0,0"
}

# Q608 (slice 229b): the install job is `tln roc install <tag>`, with no flag and no GNU time.
expect {
	Bot.install_job({ tag: tag }) == ["tln", "roc", "install", tag]
}
