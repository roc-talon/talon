# Makes the files of the W2 cases of slice 278 (twin ids, rows, leaves, facts). Run from the repo root: python3 research/slice-278-fixtures/gen.py
# The twin id is the plain id + (2 << 59) (R-IK9), computed here and not by the Roc code.
import hashlib, json, os, shutil, datetime

CASES = "worker/tests/cases"
TWIN = 2 << 59
TARGETS = ["linux_arm64", "linux_x86_64", "macos_apple_silicon", "macos_x86_64", "windows_x86_64"]

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)

def jl(items):
    return "".join(json.dumps(i, separators=(",", ":")) + "\n" for i in items)

def ms(text):
    return int(datetime.datetime.strptime(text, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=datetime.timezone.utc).timestamp()) * 1000

def digest(seed):
    return hashlib.sha256(seed.encode()).hexdigest()

def asset_name(target, date, sha, safe):
    ext = ".zip" if target.startswith("windows_") else ".tar.gz"
    return "roc_nightly-%s-%s-%s%s%s" % (target, date, sha, "-safe" if safe else "", ext)

def asset(i, name, seed, size):
    return {"id": 9000 + i, "name": name, "size": size, "digest": "sha256:" + digest(seed), "content_type": "application/x-gtar"}

def release(tag, published, assets):
    return json.dumps({"id": 1000, "tag_name": tag, "name": tag, "draft": False, "prerelease": False, "published_at": published, "assets": assets}, separators=(",", ":"))

def gh_release_path(case, tag):
    return "%s/github/api.github.com/repos/roc-lang/nightlies/releases/tags/%s" % (case, tag)

def common(case, rules):
    src = CASES + "/toolchains/pu-new-tag"
    os.makedirs(case, exist_ok=True)
    shutil.copy(src + "/settings.json", case + "/settings.json")
    shutil.copy(src + "/tokens.json", case + "/tokens.json")
    os.makedirs(case + "/github/token.actions.githubusercontent.com/.well-known", exist_ok=True)
    shutil.copy(src + "/github/token.actions.githubusercontent.com/.well-known/jwks", case + "/github/token.actions.githubusercontent.com/.well-known/jwks")
    write(case + "/rules", rules + "\n")

def assets_of(date, sha, plain, safe, dup=None):
    out, n = [], 0
    out.append(asset(n, "echo.wasm.zst", "echo" + date, 7000000)); n += 1
    for t in TARGETS:
        if plain:
            out.append(asset(n, asset_name(t, date, sha, False), "p" + t + date, 60000000 + n)); n += 1
        if safe:
            out.append(asset(n, asset_name(t, date, sha, True), "s" + t + date, 70000000 + n)); n += 1
            if dup == t:
                out.append(asset(n, asset_name(t, date, sha, True).replace(sha, "0000000"), "d" + t + date, 70000000 + n)); n += 1
    return out

def row_cells(tag, target, name, sha, size, pub, idx, nightly):
    return "\t".join([str(nightly), target, tag, name, sha, str(size), str(pub), str(idx)])

# ---- toolchains/sf-put-twin ----
case = CASES + "/toolchains/sf-put-twin"
common(case, "R-AP6 R-AP57 R-AP41 R-AP49 R-AP80 R-CV1 R-CV2 R-CV3 R-CV8 R-PU7 R-PU8 R-PU9 R-SG3 R-SG8 R-RE4 R-IK9 R-IK4")
plain_nightly = 5569317737833
tag, ptag = "nightly-2026-10-21-5349569-safe", "nightly-2026-10-21-5349569"
pub = "2026-10-21T15:01:14Z"
a = assets_of("2026-10-21", "5349569", False, True)
write(gh_release_path(case, tag), release(tag, pub, a))
shutil.copy(CASES + "/toolchains/pu-new-tag/github/api.github.com/repos/roc-lang/nightlies/releases/tags/" + ptag, gh_release_path(case, ptag))
write(case + "/requests.jsonl", jl([
    {"method": "PUT", "path": "/v1/toolchains/" + tag, "token": "bot", "now": 1767225630000},
    {"method": "PUT", "path": "/v1/toolchains/" + tag, "token": "bot"},
    {"method": "PUT", "path": "/v1/toolchains/" + ptag, "token": "bot", "now": 1767225640000},
    {"method": "GET", "path": "/v1/toolchains?target=linux_x86_64"},
]))
safe_assets = {x["name"]: x for x in a}
tw_rows, leaves = [], []
for i, t in enumerate(TARGETS):
    n = asset_name(t, "2026-10-21", "5349569", True)
    x = safe_assets[n]
    sha = x["digest"][7:]
    tw_rows.append(row_cells(tag, t, n, sha, x["size"], ms(pub), i + 1, plain_nightly + TWIN))
    leaves.append("\t".join([str(i + 1), "roc-lang/nightlies:" + t, tag, "sha256:" + sha, "1767225630000"]))
pl = json.load(open(gh_release_path(case, ptag)))
pl_assets = {x["name"]: x for x in pl["assets"]}
for i, t in enumerate(TARGETS):
    n = asset_name(t, "2026-10-21", "5349569", False)
    x = pl_assets[n]
    sha = x["digest"][7:]
    tw_rows.append(row_cells(ptag, t, n, sha, x["size"], ms(pl["published_at"]), i + 6, plain_nightly))
    leaves.append("\t".join([str(i + 6), "roc-lang/nightlies:" + t, ptag, "sha256:" + sha, "1767225640000"]))
write(case + "/expect/db.tsv", "@ SELECT CAST(nightly AS TEXT), target, tag, asset_name, sha256, size, published_at, log_index FROM toolchains ORDER BY log_index\n" + "\n".join(tw_rows) + "\n@ SELECT idx, grp, version, hash, time FROM log ORDER BY idx\n" + "\n".join(leaves) + "\n")
hdr = {"content-type": "application/json", "cache-control": "no-store"}
write(case + "/expect/responses.jsonl", jl([
    {"status": 201, "headers": hdr, "json_len": {"toolchains": 5}, "json_at": {"toolchains.0.tag": tag, "toolchains.0.target": "linux_arm64", "toolchains.0.asset_name": asset_name("linux_arm64", "2026-10-21", "5349569", True), "toolchains.0.published_at": ms(pub), "toolchains.0.log_index": 1, "toolchains.4.log_index": 5}},
    {"status": 200, "headers": hdr, "json_len": {"toolchains": 5}, "json_at": {"toolchains.0.tag": tag}},
    {"status": 201, "headers": hdr, "json_len": {"toolchains": 5}, "json_at": {"toolchains.0.tag": ptag, "toolchains.0.log_index": 6}},
    {"status": 200, "json_len": {"toolchains": 2}, "json_at": {"toolchains.0.tag": tag, "toolchains.1.tag": ptag}},
]))
write(case + "/expect/d1-calls", "2\n1\n2\n1\n")
write(case + "/expect/github.log", "GET https://token.actions.githubusercontent.com/.well-known/jwks\nGET https://api.github.com/repos/roc-lang/nightlies/releases/tags/%s\nGET https://api.github.com/repos/roc-lang/nightlies/releases/tags/%s\n" % (tag, ptag))
write(case + "/notes.txt", "1: PUT the twin tag: 5 rows of the twin id (plain + 2 << 59), 5 leaves in roc-lang/nightlies:<target> with the -safe tag\n2: the same PUT again: 200, no GitHub call\n3: PUT the plain tag of the same build: its own 5 rows and leaves (the twin does not take its id)\n4: the list with a target filter has both rows\n")

# ---- toolchains/sf-put-asset-rules ----
case = CASES + "/toolchains/sf-put-asset-rules"
common(case, "R-AP6 R-AP57 R-CV1 R-CV2 R-CV3 R-CV8 R-PU8 R-IK9 R-SG3")
cases = [
    ("nightly-2026-10-22-aaaaaaa-safe", "2026-10-22", "aaaaaaa", dict(plain=True, safe=False), None),
    ("nightly-2026-10-23-bbbbbbb", "2026-10-23", "bbbbbbb", dict(plain=False, safe=True), None),
    ("nightly-2026-10-24-ccccccc", "2026-10-24", "ccccccc", dict(plain=True, safe=True), None),
    ("nightly-2026-10-25-ddddddd-safe", "2026-10-25", "ddddddd", dict(plain=True, safe=True), "linux_arm64"),
]
reqs, exp, calls, rowsout, leavesout = [], [], [], [], []
logn = 0
for k, (t, d, sha, kw, dup) in enumerate(cases):
    asl = assets_of(d, sha, kw["plain"], kw["safe"], dup)
    pubt = "2026-10-2%dT10:00:00Z" % (2 + k)
    write(gh_release_path(case, t), release(t, pubt, asl))
    reqs.append({"method": "PUT", "path": "/v1/toolchains/" + t, "token": "bot", "now": 1767225630000 + k * 1000})
    calls.append("1" if k < 2 else "2")
    if k < 2:
        exp.append({"status": 422, "problem": {"type": "/errors/not-a-candidate"}})
        continue
    twin = t.endswith("-safe")
    want = [x for x in asl if x["name"].startswith("roc_nightly-") and (x["name"].endswith("-safe.tar.gz") or x["name"].endswith("-safe.zip")) == twin]
    picked = []
    for tg in TARGETS:
        m = [x for x in want if x["name"].startswith("roc_nightly-%s-" % tg)]
        if len(m) == 1:
            picked.append((tg, m[0]))
    exp.append({"status": 201, "headers": hdr, "json_len": {"toolchains": len(picked)}})
    for tg, x in picked:
        logn += 1
        rowsout.append((t, tg, x["name"], x["digest"][7:], x["size"], ms(pubt), logn, "SHA7:" + sha + ":" + d + (":T" if twin else "")))
        leavesout.append("\t".join([str(logn), "roc-lang/nightlies:" + tg, t, x["digest"], str(1767225630000 + k * 1000)]))
def nid(d, sha, twin):
    y, m, dd = map(int, d.split("-"))
    days = (datetime.date(y, m, dd) - datetime.date(1970, 1, 1)).days
    return days * 268435456 + int(sha, 16) + (TWIN if twin else 0)
lines = []
for (t, tg, n, sha, size, pubms, idx, tmp) in rowsout:
    _, s7, d, *tw = tmp.split(":")
    lines.append(row_cells(t, tg, n, sha, size, pubms, idx, nid(d, s7, bool(tw))))
write(case + "/requests.jsonl", jl(reqs))
write(case + "/expect/responses.jsonl", jl(exp))
write(case + "/expect/d1-calls", "\n".join(calls) + "\n")
write(case + "/expect/db.tsv", "@ SELECT CAST(nightly AS TEXT), target, tag, asset_name, sha256, size, published_at, log_index FROM toolchains ORDER BY log_index\n" + "\n".join(lines) + "\n@ SELECT idx, grp, version, hash, time FROM log ORDER BY idx\n" + "\n".join(leavesout) + "\n")
write(case + "/expect/github.log", "GET https://token.actions.githubusercontent.com/.well-known/jwks\n" + "".join("GET https://api.github.com/repos/roc-lang/nightlies/releases/tags/%s\n" % c[0] for c in cases))
write(case + "/notes.txt", "1: a twin tag, the release has only plain assets: 422\n2: a plain tag, the release has only -safe assets: 422\n3: a plain tag, plain and -safe assets: 5 rows, the plain assets only\n4: a twin tag, plain and -safe assets, 2 -safe assets for linux_arm64: 4 rows, -safe assets only, no row for linux_arm64\n")
print("ok")

# ---- publish/sf-twin-facts ----
case = CASES + "/publish/sf-twin-facts"
if os.path.exists(case):
    shutil.rmtree(case)
shutil.copytree(CASES + "/publish/pu1-publish-package", case)
for f in ["expect/db.tsv", "notes.txt"]:
    os.remove(case + "/" + f)
plain_id = 5572174540651  # nightly-2026-10-31-f7bef6b
ttag = "nightly-2026-10-31-f7bef6b-safe"
thash = digest("twin-leaf-f7bef6b")
write(case + "/seed.sql",
      "INSERT INTO log (idx, grp, version, hash, time) VALUES (1, 'roc-lang/nightlies:linux_x86_64', '%s', 'sha256:%s', 1790000000000);\n" % (ttag, thash)
      + "INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (%d, 'linux_x86_64', '%s', 'roc_nightly-linux_x86_64-2026-10-31-f7bef6b-safe.tar.gz', '%s', 1001, 1793275200000, 1);\n" % (plain_id + TWIN, ttag, thash))
url = "https://github.com/acme/roc-json/releases/download/1.2.0/GDEmHbkSpoRbt2HmNveu99RfF3CwmLgnGYn9vHFPsnk1.tar.zst"
facts = [
    {"nightly": "nightly-2026-10-31-f7bef6b", "target": "any", "result": "pass", "error_digest": None},
    {"nightly": ttag, "target": "any", "result": "fail", "error_digest": "boom: E0001"},
    {"nightly": "nightly-2026-10-14-38a3029-safe", "target": "any", "result": "crash", "error_digest": "x"},
    {"nightly": "0.1.0-rc1-safe", "target": "any", "result": "pass", "error_digest": None},
]
write(case + "/requests.jsonl", jl([{"method": "POST", "path": "/v1/releases", "json": {"url": url, "compat": facts}, "token": "pub", "now": 1767225630000}]))
write(case + "/expect/responses.jsonl", jl([{"status": 201, "headers": {"content-type": "application/json", "cache-control": "no-store", "location": "/v1/artifacts/GDEmHbkSpoRbt2HmNveu99RfF3CwmLgnGYn9vHFPsnk1"}, "json": {"release": {"log_index": 2, "hash": "GDEmHbkSpoRbt2HmNveu99RfF3CwmLgnGYn9vHFPsnk1", "tag": "1.2.0"}}}]))
write(case + "/expect/d1-calls", "2\n")
write(case + "/expect/logs.jsonl", jl([{"level": "info", "msg": "publish facts skipped", "count": 2}]))
write(case + "/expect/db.tsv", "@ SELECT CAST(artifact AS TEXT), CAST(nightly AS TEXT), target, source, result, error_digest, time, log_index FROM compat ORDER BY nightly, target, source\n"
      + "-4615891099891934445\t%d\t0\t1\t0\t\\N\t1767225630000\t2\n" % plain_id
      + "-4615891099891934445\t%d\t0\t1\t1\tboom: E0001\t1767225630000\t2\n" % (plain_id + TWIN)
      + "@ SELECT idx, grp, version FROM log ORDER BY idx\n1\troc-lang/nightlies:linux_x86_64\t%s\n2\tgithub.com/acme/roc-json/releases/download/{v}/\t1.2.0\n" % ttag)
write(case + "/rules", "R-AP8 R-AP71 R-AP75 R-PU5 R-RE13 R-MX5 R-IK9 R-IK4\n")
write(case + "/notes.txt", "1: a publish with 4 facts: the plain nightly (no toolchains row, as slice 115a), its twin (it has a toolchains row), a twin with no toolchains row, and a -safe tag with no id (0.1.0-rc1-safe). 201 (Q663 (1)). The twin with a row is an author row of its own id. The two others are skipped and counted: one log line, count 2. A plain row never stands for the twin.\n")

# ---- compat/sf-twin-bot-rows ----
for old in ["sf-twin-bot-refused", "sf-twin-bot-rows"]:
    if os.path.exists(CASES + "/compat/" + old):
        shutil.rmtree(CASES + "/compat/" + old)
case = CASES + "/compat/sf-twin-bot-rows"
os.makedirs(case)
src = CASES + "/compat/ap10-bot-rows-and-sweep"
for f in ["settings.json", "tokens.json"]:
    shutil.copy(src + "/" + f, case + "/" + f)
shutil.copytree(src + "/github", case + "/github")
tw = "nightly-2026-10-29-aaaaaaa-safe"
thash = digest("twin-leaf-bot-aaaaaaa")
write(case + "/seed.sql", open(src + "/seed.sql").read()
      + "INSERT INTO log (idx, grp, version, hash, time) VALUES (20, 'roc-lang/nightlies:linux_x86_64', '%s', 'sha256:%s', 1790000000000);\n" % (tw, thash)
      + "INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (%d, 'linux_x86_64', '%s', 'roc_nightly-linux_x86_64-safe.tar.gz', '%s', 1020, 1793275200000, 20);\n" % (5571556846250 + TWIN, tw, thash))
h = "29d2S7vB453rNYFdR5Ycwt7y9haRT5fwVwL9zTmBhfV2"
row = lambda n, r: {"hash": h, "nightly": n, "target": "any", "result": r, "error_digest": None}
ct = {"content-type": "application/json"}
write(case + "/requests.jsonl", jl([
    {"method": "POST", "path": "/v1/compat", "headers": ct, "body": json.dumps({"rows": [row("nightly-2026-10-29-aaaaaaa", "pass"), row(tw, "fail")]}, separators=(",", ":")), "token": "bot", "now": 1767225601000},
    {"method": "GET", "path": "/v1/sweeps/" + tw, "now": 1767225603000},
    {"method": "GET", "path": "/v1/sweeps/nightly-2026-10-30-bbbbbbb-safe", "now": 1767225604000},
    {"method": "POST", "path": "/v1/compat", "headers": ct, "body": json.dumps({"rows": [], "sweep": {"nightly": tw, "target": "any", "upto_log_index": 8}}, separators=(",", ":")), "token": "bot", "now": 1767225605000},
    {"method": "POST", "path": "/v1/compat", "headers": ct, "body": json.dumps({"rows": [row("nightly-2026-10-30-bbbbbbb-safe", "pass")]}, separators=(",", ":")), "token": "bot", "now": 1767225606000},
]))
write(case + "/expect/responses.jsonl", jl([
    {"status": 201, "json": {"written": 2}},
    {"status": 404, "problem": {"type": "/errors/not-found", "detail": "no sweep for a twin"}},
    {"status": 404, "problem": {"type": "/errors/not-found", "detail": "no sweep for a twin"}},
    {"status": 400, "problem": {"type": "/errors/bad-request", "detail": "the nightly %s of the sweep is a -safe twin: a twin has no sweep" % tw}},
    {"status": 201, "json": {"written": 1}},
]))
write(case + "/expect/d1-calls", "2\n-\n-\n0\n2\n")
write(case + "/expect/db.tsv", "@ SELECT CAST(artifact AS TEXT), CAST(nightly AS TEXT), target, source, result FROM compat ORDER BY nightly\n"
      + "-4418864005132459968\t5571556846250\t0\t0\t0\n-4418864005132459968\t%d\t0\t0\t1\n-4418864005132459968\t%d\t0\t0\t0\n" % (5571556846250 + TWIN, 5571843177403 + TWIN))
write(case + "/expect/github.log", "GET https://token.actions.githubusercontent.com/.well-known/jwks\n")
write(case + "/rules", "R-AP10 R-AP66 R-AP39 R-AP67 R-AP41 R-RE13 R-IK9 R-IK4 Q657 Q663\n")
write(case + "/notes.txt", "1: a bot row of a plain nightly and of its twin (the twin has a toolchains row): 201, 2 bot rows, each with its own id (Q663 (2))\n2: GET /v1/sweeps of a twin tag that has a toolchains row: 404 no sweep for a twin (the D1 call count is not fixed: Q663 does not say if D1 is read)\n3: the same for a twin tag with no row\n4: a sweep of a twin in POST /v1/compat: 400 (Q663 (4), Q278-7), static, no D1 call\n5: a bot row of a twin that has no toolchains row (the plain build has one): 201, written as a plain row is (Q278-8, corrected)\n")

# ---- hints/sf-twin-hints ----
case = CASES + "/hints/sf-twin-hints"
if os.path.exists(case):
    shutil.rmtree(case)
os.makedirs(case)
src = CASES + "/hints/ct4-hint-batch"
for f in ["settings.json", "tokens.json"]:
    shutil.copy(src + "/" + f, case + "/" + f)
shutil.copytree(src + "/github", case + "/github")
seed = open(src + "/seed.sql").read()
thash = digest("twin-leaf-aaaaaaa")
ttag = "nightly-2026-10-29-aaaaaaa-safe"
seed += "INSERT INTO log (idx, grp, version, hash, time) VALUES (20, 'roc-lang/nightlies:linux_x86_64', '%s', 'sha256:%s', 1790000000000);\n" % (ttag, thash)
seed += "INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (%d, 'linux_x86_64', '%s', 'roc_nightly-linux_x86_64-safe.tar.gz', '%s', 1020, 1793275200000, 20);\n" % (5571556846250 + TWIN, ttag, thash)
write(case + "/seed.sql", seed)
hrow = lambda n, r: {"hash": h, "nightly": n, "target": "any", "result": r}
hdrs = {"content-type": "application/json", "talon-contributor": "0123456789abcdef0123456789abcdef"}
body = {"talon_version": "0.4.1", "rows": [hrow(ttag, "pass"), hrow("nightly-2026-10-30-bbbbbbb-safe", "fail"), hrow("0.1.0-rc1-safe", "pass"), hrow("nightly-2026-02-30-f7bef6b-safe", "crash")]}
bad = {"talon_version": "0.4.1", "rows": [hrow(ttag, "pass"), hrow("nightly-2026", "pass")]}
write(case + "/requests.jsonl", jl([
    {"method": "POST", "path": "/v1/compat", "headers": hdrs, "body": json.dumps(body, separators=(",", ":")), "now": 1767225601000},
    {"method": "POST", "path": "/v1/compat", "headers": hdrs, "body": json.dumps(bad, separators=(",", ":")), "now": 1767225602000},
]))
write(case + "/expect/responses.jsonl", jl([{"status": 201, "headers": {"content-type": "application/json", "cache-control": "no-store"}, "body": json.dumps({"written": 1, "first": 1, "skipped": [{"row": 1, "reason": "unknown-nightly"}, {"row": 2, "reason": "unknown-nightly"}, {"row": 3, "reason": "unknown-nightly"}]}, separators=(",", ":"))},
    {"status": 400, "problem": {"type": "/errors/bad-request"}}]))
write(case + "/expect/d1-calls", "2\n0\n")
write(case + "/expect/db.tsv", "@ SELECT hex(substr(n.value, 1, 1)) AS h, CAST(x.nightly AS TEXT), x.target, x.pass_count, x.fail_count, x.crash_count FROM compat_hints x JOIN names n ON n.id = x.artifact ORDER BY n.value, x.nightly, x.target\n"
      + "11\t%d\t0\t1\t0\t0\n" % (5571556846250 + TWIN))
write(case + "/expect/github.log", "GET https://api.github.com/repos/roc-talon/talon/tags?per_page=100\n")
write(case + "/rules", "R-AP10 R-AP70 R-AP41 R-CT2 R-CT4 R-CT14 R-RE12 R-IK9 R-IK4 Q657\n")
write(case + "/notes.txt", "1: 2 hint rows of the artifact 11: a twin that has a toolchains row (written, a hint of its own id), a twin with no toolchains row while the plain build has one, `0.1.0-rc1-safe` and a twin of a bad date (all skipped as unknown-nightly with their row index, never a 400, Q663 (4)). Request 2: a plain bad tag is still a 400 for the whole request. A plain row of ct4 is not touched.\n")
print("ok2")
