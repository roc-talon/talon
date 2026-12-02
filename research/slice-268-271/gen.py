#!/usr/bin/env python3
# The W2 cases of slices 268 and 271 (docs/slices/268-release-rows.md, docs/slices/271-release-cron.md). Run from the repo root:
#   python3 -I research/slice-268-271/gen.py
# Each case dir is written again in full. The ids were made here with int arithmetic (R-IK9), not with the Roc code.
import datetime, hashlib, json, os, shutil

CASES = 'worker/tests/cases'
JWKS = 'worker/tests/cases/toolchains/sf-put-twin/github/token.actions.githubusercontent.com/.well-known/jwks'
BOT_SETTINGS = {"AUDIENCE": "https://registry.example", "BOT_REPOSITORY_ID": "900001", "BOT_WORKFLOW_REF": "roc-talon/talon/.github/workflows/compat-bot.yml@refs/heads/main"}
NOW = 1767225630000  # 2026-01-01T00:00:30Z, inside the window of the default bot token
TARGETS = ["linux_arm64", "linux_x86_64", "macos_apple_silicon", "macos_x86_64", "windows_arm64", "windows_x86_64"]


def ms(iso):
    return int(datetime.datetime.strptime(iso, '%Y-%m-%dT%H:%M:%SZ').replace(tzinfo=datetime.timezone.utc).timestamp() * 1000)


def release_id(tag):
    x, y, z = (int(v) for v in tag.split('.'))
    return (1 << 59) + (x << 47) + (y << 34) + (z << 9) + 511


def nightly_id(tag):
    _, y, m, d, sha = tag.split('-')[:5]
    days = (datetime.date(int(y), int(m), int(d)) - datetime.date(1970, 1, 1)).days
    return (days << 28) + int(sha, 16)


def cid(tag):
    if tag.endswith('-safe'):
        return cid(tag[:-5]) + (2 << 59)
    return nightly_id(tag) if tag.startswith('nightly-') else release_id(tag)


def sha(name, salt=''):
    return hashlib.sha256((name + salt).encode()).hexdigest()


def suffix(target):
    return '.zip' if target.startswith('windows_') else '.tar.gz'


def rel_asset(tag, target):
    return f'roc-{target}-{tag}{suffix(target)}'


def nightly_asset(tag, target):
    base = tag[len('nightly-'):]
    if base.endswith('-safe'):
        return f'roc_nightly-{target}-{base[:-5]}-safe{suffix(target)}'
    return f'roc_nightly-{target}-{base}{suffix(target)}'


def asset(name, size, salt=''):
    return {"name": name, "size": size, "digest": f"sha256:{sha(name, salt)}"}


def release(tag, published, assets, prerelease=False, draft=False, rid=1000):
    return {"id": rid, "tag_name": tag, "name": tag, "draft": draft, "prerelease": prerelease, "published_at": published, "assets": assets}


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)


def jl(items):
    return ''.join(json.dumps(i, separators=(',', ':')) + '\n' for i in items)


def case(area, name, rules, notes, requests, responses, settings=None, github=None, seed=None, d1=None, glog=None, db=None, logs=None, tokens=True):
    d = os.path.join(CASES, area, name)
    if os.path.isdir(d):
        shutil.rmtree(d)
    write(f'{d}/rules', rules + '\n')
    write(f'{d}/notes.txt', ''.join(f'{i + 1}: {n}\n' for i, n in enumerate(notes)))
    write(f'{d}/requests.jsonl', jl(requests))
    write(f'{d}/expect/responses.jsonl', jl(responses))
    if settings is not None:
        write(f'{d}/settings.json', json.dumps(settings) + '\n')
    if tokens:
        write(f'{d}/tokens.json', json.dumps({"bot": {"base": "bot"}}, indent=1) + '\n')
    for path, (body, meta) in (github or {}).items():
        write(f'{d}/github/{path}', body if isinstance(body, str) else json.dumps(body))
        if meta:
            write(f'{d}/github/{path}.meta.json', json.dumps(meta))
    if github and any('roc-lang' in p for p in github) and tokens:
        write(f'{d}/github/token.actions.githubusercontent.com/.well-known/jwks', open(JWKS).read())
    if seed:
        write(f'{d}/seed.sql', seed)
    if d1 is not None:
        write(f'{d}/expect/d1-calls', ''.join(f'{x}\n' for x in d1))
    if glog is not None:
        write(f'{d}/expect/github.log', ''.join(f'{x}\n' for x in glog))
    if db:
        write(f'{d}/expect/db.tsv', db)
    if logs is not None:
        write(f'{d}/expect/logs.jsonl', jl(logs))


def tsv(rows):
    return ''.join('\t'.join(str(c) for c in r) + '\n' for r in rows)


TC_Q = '@ SELECT CAST(nightly AS TEXT), target, tag, asset_name, sha256, size, published_at, log_index FROM toolchains ORDER BY log_index\n'
LOG_Q = '@ SELECT idx, grp, version, hash, time FROM log ORDER BY idx\n'
JWKS_GET = 'GET https://token.actions.githubusercontent.com/.well-known/jwks'
GH = 'https://api.github.com/repos'


def put(tag, now=None):
    r = {"method": "PUT", "path": f"/v1/toolchains/{tag}", "token": "bot"}
    if now is not None:
        r["now"] = now
    return r


def problem(detail):
    return {"status": 422, "problem": {"type": "/errors/not-a-candidate", "detail": detail}}


# ---------------- slice 268 ----------------

R010 = '0.1.0'
P010_ISO = '2025-12-31T21:00:00Z'  # 3 hours before the clock: old enough (D-DONE), inside the 7 days
P010 = ms(P010_ISO)
REAL_SIZES = {"linux_x86_64": 95016159, "linux_arm64": 91136016, "macos_apple_silicon": 92613033, "macos_x86_64": 98143815, "windows_x86_64": 92938776}
rel_assets = [asset(rel_asset(R010, t), REAL_SIZES[t]) for t in ["linux_x86_64", "linux_arm64", "macos_apple_silicon", "macos_x86_64", "windows_x86_64"]]
rel_assets += [asset('roc-source-0.1.0.tar.gz', 33158836), asset('roc-source-0.1.0.zip', 35934727), asset('echo.wasm.zst', 6636528), asset('playground.wasm.zst', 4954673), asset('repl.wasm.zst', 5515161)]
rel_body = release(R010, P010_ISO, rel_assets)
five = [t for t in TARGETS if t != 'windows_arm64']
rows010 = [(str(cid(R010)), t, R010, rel_asset(R010, t), sha(rel_asset(R010, t)), REAL_SIZES[t], P010, i + 1) for i, t in enumerate(five)]
leaves010 = [(i + 1, f'roc-lang/roc:{t}', R010, f'sha256:{sha(rel_asset(R010, t))}', NOW) for i, t in enumerate(five)]

case(
    'toolchains', 'rl-put-release',
    'R-AP6 R-AP57 R-AP5 R-AP80 R-AP49 R-SG3 R-SG8 R-RE4 R-IK9 R-PU8 R-PU9 R-CV2 R-MX16',
    [
        'PUT 0.1.0 with the release switch on (proposal Q268-1: RELEASE_LISTING=on): one read of roc-lang/roc, 201, 5 rows of the release id (R-IK9 code 1), 5 leaves in roc-lang/roc:<target> (R-SG3), the assets of D-ASSET only (no source, no wasm)',
        'the same PUT 10 s later: inside the 7 days a target (windows_arm64) has no row, so GitHub is read again (D-DONE, slice 267 section 7); nothing new: 200 with the 5 rows, nothing written',
        'GET /v1/toolchains?target=linux_x86_64: the release row on the wire (R-AP80): tag 0.1.0, asset_name, sha256, size, published_at, log_index',
    ],
    [put(R010, NOW), put(R010, NOW + 10000), {"method": "GET", "path": "/v1/toolchains?target=linux_x86_64"}],
    [
        {"status": 201, "headers": {"content-type": "application/json", "cache-control": "no-store"}, "json_len": {"toolchains": 5},
         "json_at": {"toolchains.0.tag": R010, "toolchains.0.target": "linux_arm64", "toolchains.0.asset_name": "roc-linux_arm64-0.1.0.tar.gz", "toolchains.0.size": 91136016,
                     "toolchains.0.published_at": P010, "toolchains.0.log_index": 1, "toolchains.4.asset_name": "roc-windows_x86_64-0.1.0.zip", "toolchains.4.log_index": 5}},
        {"status": 200, "headers": {"content-type": "application/json", "cache-control": "no-store"}, "json_len": {"toolchains": 5}, "json_at": {"toolchains.4.log_index": 5}},
        {"status": 200, "json_len": {"toolchains": 1},
         "json_at": {"toolchains.0.tag": R010, "toolchains.0.target": "linux_x86_64", "toolchains.0.asset_name": "roc-linux_x86_64-0.1.0.tar.gz",
                     "toolchains.0.sha256": sha("roc-linux_x86_64-0.1.0.tar.gz"), "toolchains.0.size": 95016159, "toolchains.0.published_at": P010, "toolchains.0.log_index": 2}},
    ],
    settings={**BOT_SETTINGS, "RELEASE_LISTING": "on"},
    github={f'api.github.com/repos/roc-lang/roc/releases/tags/{R010}': (rel_body, None), f'api.github.com/repos/roc-lang/roc/releases/tags/{R010}.2': (rel_body, None)},
    d1=[2, '-', 1],
    glog=[JWKS_GET, f'GET {GH}/roc-lang/roc/releases/tags/0.1.0', f'GET {GH}/roc-lang/roc/releases/tags/0.1.0'],
    db=TC_Q + tsv(rows010) + LOG_Q + tsv(leaves010),
)

case(
    'toolchains', 'rl-put-release-off',
    'R-AP6 R-AP57 R-IK9',
    [
        'release switch off (no RELEASE_LISTING setting, proposal Q268-1): PUT 0.1.0 is 422 with the text of today, no D1 call, no GitHub read (slice 267 section 5: no release is listed before the switch)',
        'the same for the release twin 0.1.0-safe',
    ],
    [put(R010, NOW), put('0.1.0-safe', NOW + 1000)],
    [problem('the tag 0.1.0 is not a nightly tag'), problem('the tag 0.1.0-safe is not a nightly tag')],
    settings=BOT_SETTINGS,
    github={},
    d1=[0, 0],
    glog=[JWKS_GET],
)
# The jwks file (the case has no roc-lang file, so `case` did not copy it).
write(f'{CASES}/toolchains/rl-put-release-off/github/token.actions.githubusercontent.com/.well-known/jwks', open(JWKS).read())

# rl-young: D-DONE age, both lines.
NA, NB, R011 = 'nightly-2025-12-31-aaaaaaa', 'nightly-2025-12-31-bbbbbbb', '0.1.1'
PA_ISO, PB_ISO, P011_ISO = '2025-12-31T22:00:31Z', '2025-12-31T22:00:30Z', '2025-12-31T23:00:00Z'
one = lambda tag: [asset(nightly_asset(tag, 'linux_x86_64'), 1001)]
case(
    'toolchains', 'rl-young',
    'R-AP6 R-AP57 R-SG8 R-RE4 R-IK9',
    [
        'a nightly published 119 min 59 s before the clock: 422 too young (D-DONE, Design Q651 (B): 120 minutes, both lines), nothing written. The text is a proposal (TW24)',
        'a nightly published exactly 120 min before the clock: 201 (D-DONE: "at least")',
        'a release published 60 min before the clock, switch on: 422 too young',
        'the first nightly again 1 s later (now 120 min 0 s): 201, its row comes after the row of request 2 (nothing was written by request 1)',
    ],
    [put(NA, NOW), put(NB, NOW), put(R011, NOW), put(NA, NOW + 1000)],
    [
        problem(f'the release {NA} was published less than 120 minutes ago'),
        {"status": 201, "json_len": {"toolchains": 1}, "json_at": {"toolchains.0.tag": NB, "toolchains.0.log_index": 1}},
        problem('the release 0.1.1 was published less than 120 minutes ago'),
        {"status": 201, "json_len": {"toolchains": 1}, "json_at": {"toolchains.0.tag": NA, "toolchains.0.log_index": 2}},
    ],
    settings={**BOT_SETTINGS, "RELEASE_LISTING": "on"},
    github={
        f'api.github.com/repos/roc-lang/nightlies/releases/tags/{NA}': (release(NA, PA_ISO, one(NA)), None),
        f'api.github.com/repos/roc-lang/nightlies/releases/tags/{NA}.2': (release(NA, PA_ISO, one(NA)), None),
        f'api.github.com/repos/roc-lang/nightlies/releases/tags/{NB}': (release(NB, PB_ISO, one(NB)), None),
        f'api.github.com/repos/roc-lang/roc/releases/tags/{R011}': (release(R011, P011_ISO, [asset(rel_asset(R011, 'linux_x86_64'), 7)]), None),
    },
    d1=[1, 2, 1, 2],
    glog=[JWKS_GET, f'GET {GH}/roc-lang/nightlies/releases/tags/{NA}', f'GET {GH}/roc-lang/nightlies/releases/tags/{NB}', f'GET {GH}/roc-lang/roc/releases/tags/{R011}', f'GET {GH}/roc-lang/nightlies/releases/tags/{NA}'],
    db=TC_Q + tsv([
        (str(cid(NB)), 'linux_x86_64', NB, nightly_asset(NB, 'linux_x86_64'), sha(nightly_asset(NB, 'linux_x86_64')), 1001, ms(PB_ISO), 1),
        (str(cid(NA)), 'linux_x86_64', NA, nightly_asset(NA, 'linux_x86_64'), sha(nightly_asset(NA, 'linux_x86_64')), 1001, ms(PA_ISO), 2),
    ]),
)

# rl-missing-targets: D-DONE 7 days of added rows; Q663 (3): a twin row is not a missing target of its plain tag.
NC = 'nightly-2025-12-30-ccccccc'
NCS = NC + '-safe'
PC_ISO = '2025-12-30T12:00:00Z'
twin_win = nightly_asset(NCS, 'windows_x86_64')
seed = (
    f"INSERT INTO log (idx, grp, version, hash, time) VALUES (1, 'roc-lang/nightlies:windows_x86_64', '{NCS}', 'sha256:{sha(twin_win)}', 1767100000000);\n"
    f"INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES ({cid(NCS)}, 'windows_x86_64', '{NCS}', '{twin_win}', '{sha(twin_win)}', 3003, {ms('2025-12-30T12:00:08Z')}, 1);\n"
)
c_first = [asset(nightly_asset(NC, 'linux_arm64'), 1001), asset(nightly_asset(NC, 'linux_x86_64'), 1002), asset(twin_win, 3003)]
c_second = [asset(nightly_asset(NC, 'linux_arm64'), 1999, salt='changed'), asset(nightly_asset(NC, 'linux_x86_64'), 1002), asset(nightly_asset(NC, 'windows_x86_64'), 1005)]
crow = lambda t, size, idx: (str(cid(NC)), t, NC, nightly_asset(NC, t), sha(nightly_asset(NC, t)), size, ms(PC_ISO), idx)
case(
    'toolchains', 'rl-missing-targets',
    'R-AP6 R-AP57 R-PU9 R-PU10 R-SG8 R-RE4 R-IK9 R-CV2',
    [
        f'PUT {NC} 36 h after its publish: GitHub has 2 plain assets and the -safe windows asset (not an asset of the plain tag, R-CV2): 201, 2 rows. The seeded twin row of windows_x86_64 (log 1) is not a row of the plain tag',
        'the same PUT: inside the 7 days the plain tag still lacks targets, so GitHub is read again (D-DONE). GitHub now has the plain windows asset and another digest for linux_arm64: 201, only the windows row is added; the linux_arm64 row keeps its digest (R-PU10). GitHub now shows published_at 13:00, one hour later: the added row keeps the stored value 12:00 (Q268-5 (a), Design Q670, R-MX16). Body: the 3 rows. Q663 (3): the twin row of windows_x86_64 did not count as the target of the plain tag',
        'the same PUT, and GitHub answers 502: proposal Q268-4, 200 with the 3 rows (the listed rows stay; a fault of the re-read hides nothing)',
    ],
    [put(NC, NOW), put(NC, NOW + 10000), put(NC, NOW + 20000)],
    [
        {"status": 201, "json_len": {"toolchains": 2}, "json_at": {"toolchains.0.target": "linux_arm64", "toolchains.0.log_index": 2, "toolchains.1.log_index": 3}},
        {"status": 201, "json_len": {"toolchains": 3}, "json_at": {"toolchains.0.sha256": sha(nightly_asset(NC, 'linux_arm64')), "toolchains.0.size": 1001, "toolchains.2.target": "windows_x86_64", "toolchains.2.log_index": 4}},
        {"status": 200, "json_len": {"toolchains": 3}},
    ],
    settings=BOT_SETTINGS,
    github={
        f'api.github.com/repos/roc-lang/nightlies/releases/tags/{NC}': (release(NC, PC_ISO, c_first), None),
        f'api.github.com/repos/roc-lang/nightlies/releases/tags/{NC}.2': (release(NC, '2025-12-30T13:00:00Z', c_second), None),
        f'api.github.com/repos/roc-lang/nightlies/releases/tags/{NC}.3': ('{"message":"Server Error"}', {"status": 502}),
    },
    seed=seed,
    d1=[2, 2, 1],
    glog=[JWKS_GET] + [f'GET {GH}/roc-lang/nightlies/releases/tags/{NC}'] * 3,
    db=TC_Q + tsv([
        (str(cid(NCS)), 'windows_x86_64', NCS, twin_win, sha(twin_win), 3003, ms('2025-12-30T12:00:08Z'), 1),
        crow('linux_arm64', 1001, 2), crow('linux_x86_64', 1002, 3), crow('windows_x86_64', 1005, 4),
    ]),
)

# rl-list-lines: GET of rows of both lines and the twins (guard: the read has no line rule).
N1, N1S = 'nightly-2025-12-01-1111111', 'nightly-2025-12-01-1111111-safe'
lines = [(N1, 'roc-lang/nightlies'), (R010, 'roc-lang/roc'), (N1S, 'roc-lang/nightlies'), (R011, 'roc-lang/roc')]
seed_l = ''
for i, (tag, grp) in enumerate(lines):
    name = rel_asset(tag, 'linux_x86_64') if not tag.startswith('nightly-') else nightly_asset(tag, 'linux_x86_64')
    seed_l += f"INSERT INTO log (idx, grp, version, hash, time) VALUES ({i + 1}, '{grp}:linux_x86_64', '{tag}', 'sha256:{sha(name)}', 1767000000000);\n"
    seed_l += f"INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES ({cid(tag)}, 'linux_x86_64', '{tag}', '{name}', '{sha(name)}', {100 + i}, {1765000000000 + i}, {i + 1});\n"
case(
    'toolchains', 'rl-list-lines',
    'R-AP5 R-AP47 R-AP80 R-RE4 R-IK9',
    [
        'GET /v1/toolchains: the rows of a nightly, a release, a twin and a release in one list, in log index order (R-AP5); a release row has the members of R-AP80 (guard: passes now; the wire of tln 0.0.2, slice 269d)',
        'GET /v1/toolchains?after=2: the 2 rows after log index 2',
    ],
    [{"method": "GET", "path": "/v1/toolchains"}, {"method": "GET", "path": "/v1/toolchains?after=2"}],
    [
        {"status": 200, "json_len": {"toolchains": 4}, "json_at": {"toolchains.0.tag": N1, "toolchains.1.tag": R010, "toolchains.1.asset_name": "roc-linux_x86_64-0.1.0.tar.gz", "toolchains.1.log_index": 2, "toolchains.2.tag": N1S, "toolchains.3.tag": R011, "more": False}},
        {"status": 200, "json_len": {"toolchains": 2}, "json_at": {"toolchains.0.tag": N1S, "toolchains.1.tag": R011}},
    ],
    seed=seed_l,
    tokens=False,
    d1=[1, 1],
)

# ---------------- slice 271 ----------------

# publish/rl-release-facts: copy of publish/sf-twin-facts with release facts (RQ16 (b), proposal Q271-5).
src = f'{CASES}/publish/sf-twin-facts'
dst = f'{CASES}/publish/rl-release-facts'
if os.path.isdir(dst):
    shutil.rmtree(dst)
shutil.copytree(src, dst)
rel_leaf = rel_asset(R010, 'linux_x86_64')
write(f'{dst}/seed.sql',
      f"INSERT INTO log (idx, grp, version, hash, time) VALUES (1, 'roc-lang/roc:linux_x86_64', '0.1.0', 'sha256:{sha(rel_leaf)}', 1790000000000);\n"
      f"INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES ({cid(R010)}, 'linux_x86_64', '0.1.0', '{rel_leaf}', '{sha(rel_leaf)}', 1001, {P010}, 1);\n")
req = json.loads(open(f'{src}/requests.jsonl').read())
req['json']['compat'] = [
    {"nightly": "nightly-2026-10-31-f7bef6b", "target": "any", "result": "pass", "error_digest": None},
    {"nightly": "0.1.0", "target": "any", "result": "fail", "error_digest": "boom: E0001"},
    {"nightly": "0.1.1", "target": "any", "result": "crash", "error_digest": "x"},
    {"nightly": "0.1.0-safe", "target": "any", "result": "pass", "error_digest": None},
    {"nightly": "4096.0.0", "target": "any", "result": "pass", "error_digest": None},
]
write(f'{dst}/requests.jsonl', jl([req]))
write(f'{dst}/notes.txt', '1: a publish with 4 facts: a plain nightly (no toolchains row, written as slice 115a), 0.1.0 (it has a toolchains row: an author row of the release id, R-IK9 code 1), 0.1.1 (a release with no row) 0.1.0-safe (a release twin with no row) and 4096.0.0 (an X.Y.Z text with no id, Q271-6 (a), Design Q670). CLI RQ16 (b): tln sends release facts by the tag X.Y.Z with no list check, so the Worker never gives 400 for them. 201; the 3 facts are skipped and counted as twin facts are (Q663 (1); Q271-5 (a), Design Q670): one log line, count 3\n')
write(f'{dst}/rules', 'R-AP8 R-AP71 R-AP75 R-PU5 R-RE13 R-IK9\n')
db = open(f'{src}/expect/db.tsv').read()
db = db.replace('-4615891099891934445\t1152927076781387627\t0\t1\t1\tboom: E0001', f'-4615891099891934445\t{cid(R010)}\t0\t1\t1\tboom: E0001')
db = db.replace("1\troc-lang/nightlies:linux_x86_64\tnightly-2026-10-31-f7bef6b-safe", "1\troc-lang/roc:linux_x86_64\t0.1.0")
write(f'{dst}/expect/db.tsv', db)
write(f'{dst}/expect/logs.jsonl', jl([{"level": "info", "msg": "publish facts skipped", "count": 3}]))

# The cron cases (proposals Q271-1 to Q271-4: the cron expression, the settings, the list reads).
CRON = '1-59/5 * * * *'
cron_line = lambda now: {"cron": CRON, "time": now, "now": now}
ok = {"status": 200, "json": {"outcome": "ok"}}
case(
    'cron', 'rc1-switches-off',
    'R-PU35 R-PU36',
    ['the listing cron with both switches off (no NIGHTLY_LISTING, no RELEASE_LISTING; slice 267 section 7: deploy with both off): the run is ok, no GitHub read, no row'],
    [cron_line(1767225600000)],
    [ok],
    tokens=False,
    db=TC_Q,
)

N2 = 'nightly-2025-12-31-2222222'
N2S = N2 + '-safe'
NY = 'nightly-2026-01-01-3333333'
NP = 'nightly-2025-12-30-4444444'
two = lambda tag: [asset(nightly_asset(tag, 'linux_x86_64'), 2001), asset(nightly_asset(tag, 'macos_x86_64'), 2002)]
nlist = [
    release(NY, '2025-12-31T23:30:00Z', two(NY), rid=4),
    release(N2S, '2025-12-31T20:00:08Z', two(N2S), rid=3),
    release(N2, '2025-12-31T20:00:00Z', two(N2), rid=2),
    release('0.1.0', '2025-12-31T19:00:00Z', [asset(rel_asset('0.1.0', 'linux_x86_64'), 5)], rid=6),
    release(NP, '2025-12-30T20:00:00Z', two(NP), prerelease=True, rid=1),
]
nrow = lambda tag, t, size, idx, iso: (str(cid(tag)), t, tag, nightly_asset(tag, t), sha(nightly_asset(tag, t)), size, ms(iso), idx)
case(
    'cron', 'rc2-nightly-listing',
    'R-AP57 R-SG3 R-SG8 R-RE4 R-IK9 R-PU35 R-PU36 R-CV2',
    [
        'NIGHTLY_LISTING=on: one read of the list of roc-lang/nightlies; the nightly and its twin (old enough) get their rows, oldest first (the nightly, then the twin); a young nightly (30 min), a prerelease and a release tag in the list get none; no read of roc-lang/roc (its switch is off)',
        '5 min later: the list again; nothing new (the young nightly is still under 120 min, the rows of a listed tag never change)',
    ],
    [cron_line(1767225600000), cron_line(1767225900000)],
    [ok, ok],
    settings={"NIGHTLY_LISTING": "on"},
    github={'api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=30': (nlist, None)},
    tokens=False,
    glog=[f'GET {GH}/roc-lang/nightlies/releases?per_page=30'] * 2,
    db=TC_Q + tsv([
        nrow(N2, 'linux_x86_64', 2001, 1, '2025-12-31T20:00:00Z'), nrow(N2, 'macos_x86_64', 2002, 2, '2025-12-31T20:00:00Z'),
        nrow(N2S, 'linux_x86_64', 2001, 3, '2025-12-31T20:00:08Z'), nrow(N2S, 'macos_x86_64', 2002, 4, '2025-12-31T20:00:08Z'),
    ]) + '@ SELECT idx, grp, version FROM log ORDER BY idx\n' + tsv([
        (1, 'roc-lang/nightlies:linux_x86_64', N2), (2, 'roc-lang/nightlies:macos_x86_64', N2),
        (3, 'roc-lang/nightlies:linux_x86_64', N2S), (4, 'roc-lang/nightlies:macos_x86_64', N2S),
    ]),
)

rlist = [
    rel_body,
    release('0.1.0-RC2', '2025-12-20T10:00:00Z', [asset(rel_asset('0.1.0-RC2', 'linux_x86_64'), 9)], prerelease=True, rid=11),
    release('0.1.0_RC1', '2025-12-10T10:00:00Z', [asset(rel_asset('0.1.0_RC1', 'linux_x86_64'), 9)], prerelease=False, rid=10),
]
case(
    'cron', 'rc3-release-listing',
    'R-AP57 R-SG3 R-SG8 R-RE4 R-IK9 R-AP5 R-AP80 R-CV2',
    [
        'RELEASE_LISTING=on, NIGHTLY_LISTING off: one read of the list of roc-lang/roc; 0.1.0 gets 5 rows (D-ASSET) with leaves in roc-lang/roc:<target> (R-SG3); 0.1.0-RC2 (prerelease) and 0.1.0_RC1 (no id, Q650 D3) get none; no read of roc-lang/nightlies',
        'GET /v1/toolchains: the 5 rows of 0.1.0',
    ],
    [cron_line(1767225630000), {"method": "GET", "path": "/v1/toolchains"}],
    [ok, {"status": 200, "json_len": {"toolchains": 5}, "json_at": {"toolchains.0.tag": "0.1.0", "toolchains.1.asset_name": "roc-linux_x86_64-0.1.0.tar.gz"}}],
    settings={"RELEASE_LISTING": "on"},
    github={'api.github.com/repos/roc-lang/roc/releases%3Fper_page=30': (rlist, None)},
    tokens=False,
    glog=[f'GET {GH}/roc-lang/roc/releases?per_page=30'],
    db=TC_Q + tsv(rows010) + '@ SELECT idx, grp, version FROM log ORDER BY idx\n' + tsv([(i + 1, f'roc-lang/roc:{t}', R010) for i, t in enumerate(five)]),
)

# ---------------- Design Q670 (the answers of the user to Q268-1 to Q268-8 and Q271-1 to Q271-7) ----------------


def row_json(tag, target, asset_name, sha256, size, published_at, log_index):
    return json.dumps({"tag": tag, "target": target, "asset_name": asset_name, "sha256": sha256, "size": size, "published_at": published_at, "log_index": log_index}, separators=(',', ':'))


def page_json(rows, more, yanked):
    return '{"toolchains":[' + ','.join(rows) + '],"more":' + ('true' if more else 'false') + ',"yanked":' + json.dumps(yanked, separators=(',', ':')) + '}'


def etag(body):
    return '"' + hashlib.sha256(body.encode()).hexdigest()[:32] + '"'


# toolchains/yk-yanked-page: the yank set (Y2) on each page.
yk_rows = []
seed_y = ''
for i, (tag, grp) in enumerate([(N1, 'roc-lang/nightlies'), (R010, 'roc-lang/roc')]):
    name = rel_asset(tag, 'linux_x86_64') if not tag.startswith('nightly-') else nightly_asset(tag, 'linux_x86_64')
    seed_y += f"INSERT INTO log (idx, grp, version, hash, time) VALUES ({i + 1}, '{grp}:linux_x86_64', '{tag}', 'sha256:{sha(name)}', 1767000000000);\n"
    seed_y += f"INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES ({cid(tag)}, 'linux_x86_64', '{tag}', '{name}', '{sha(name)}', {100 + i}, {1765000000000 + i}, {i + 1});\n"
    yk_rows.append(row_json(tag, 'linux_x86_64', name, sha(name), 100 + i, 1765000000000 + i, i + 1))
# The yanks in the reverse of the byte order of the tags: the page sorts them.
seed_y += f"INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES ({cid(N1)}, '{N1}', 'miscompiles', 1767100000000);\n"
seed_y += f"INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES ({cid(R010)}, '{R010}', 'broken on macos', 1767100000001);\n"
b1 = page_json(yk_rows, False, [R010, N1])
b2 = page_json([], False, [R010, N1])
b4 = page_json(yk_rows, False, [R010])
b6 = page_json(yk_rows, False, [])
page_ok = lambda body: {"status": 200, "headers": {"content-type": "application/json", "cache-control": "max-age=300", "etag": etag(body)}, "body": body}
case(
    'toolchains', 'yk-yanked-page',
    'R-AP5 R-AP47 R-AP54 R-AP55 R-AP24 R-AP51 R-IK9',
    [
        'GET /v1/toolchains: the rows, `more`, and `yanked` (Design Q670, Y2): the whole set of yanked tags (a release and a nightly), sorted in the byte order of the text (proposal), after `more`',
        'GET ?after=2: a page with no rows has the whole set too',
        'the operator unyanks the nightly (runbook: a DELETE, seeded with the sql line), then GET with `cache-control: no-cache` and `if-none-match` of answer 1: 200 (not 304), `yanked` is [0.1.0] and the ETag is another one',
        'all unyanked: GET with `cache-control: no-cache`: `yanked` is [] (never null, never left out), another ETag',
        'GET with `if-none-match` of answer 4: 304 with that ETag',
        'The table compiler_yanks (nightly, tag, reason, at) is a proposal (sql/tests/cases/schema/s8-compiler-yanks). Until sql/0007 exists, the seed fails',
    ],
    [
        {"method": "GET", "path": "/v1/toolchains"},
        {"method": "GET", "path": "/v1/toolchains?after=2"},
        {"sql": [f"DELETE FROM compiler_yanks WHERE tag = '{N1}'"]},
        {"method": "GET", "path": "/v1/toolchains", "headers": {"cache-control": "no-cache", "if-none-match": etag(b1)}},
        {"sql": ["DELETE FROM compiler_yanks"]},
        {"method": "GET", "path": "/v1/toolchains", "headers": {"cache-control": "no-cache"}},
        {"method": "GET", "path": "/v1/toolchains", "headers": {"if-none-match": etag(b6)}},
    ],
    [
        page_ok(b1), page_ok(b2), page_ok(b4), page_ok(b6),
        {"status": 304, "headers": {"etag": etag(b6), "cache-control": "max-age=300", "content-type": None}, "body": ""},
    ],
    seed=seed_y,
    tokens=False,
    d1=[1, 1, 1, 1, '-'],
)

# toolchains/bp-bot-put-off: BOT_PUT=off (Q271-2 (a), Design Q670).
src = f'{CASES}/compat/sf-twin-bot-rows'
bot_post = json.loads(open(f'{src}/requests.jsonl').readline())
case(
    'toolchains', 'bp-bot-put-off',
    'R-AP6 R-PU7 R-TP7 R-AP10 R-AP66',
    [
        'BOT_PUT=off: PUT of a nightly with the bot token is 403 `forbidden` after the token check, with no D1 call and no GitHub release read (the text is a proposal, TW24)',
        'PUT with no token: 401 as before (the token check comes first)',
        'GET /v1/toolchains: not touched (200)',
        'the bot keeps its other right: POST /v1/compat with bot rows is 201 as before (request 1 of compat/sf-twin-bot-rows)',
    ],
    [put('nightly-2026-10-29-aaaaaaa', NOW), {"method": "PUT", "path": "/v1/toolchains/nightly-2026-10-29-aaaaaaa", "now": NOW}, {"method": "GET", "path": "/v1/toolchains"}, bot_post],
    [
        {"status": 403, "problem": {"type": "/errors/forbidden", "detail": "the PUT of toolchains is turned off: the registry lists the compilers by itself"}},
        {"status": 401, "problem": {"type": "/errors/unauthenticated"}},
        {"status": 200},
        {"status": 201, "json": {"written": 2}},
    ],
    settings={**BOT_SETTINGS, "BOT_PUT": "off"},
    seed=open(f'{src}/seed.sql').read(),
    d1=[0, 0, 1, '-'],
    glog=[JWKS_GET],
)
write(f'{CASES}/toolchains/bp-bot-put-off/github/token.actions.githubusercontent.com/.well-known/jwks', open(JWKS).read())

# cron/rc4-list-fails: Q271-4 (a), Design Q670.
case(
    'cron', 'rc4-list-fails',
    'R-PU35 R-PU36 R-PU37 R-AP57 R-SG3',
    [
        'both switches on; the list read of roc-lang/nightlies answers 502: one log line (proposal: level warn, msg `listing read failed`, repo, status), the release line goes on (0.1.0 gets its 5 rows), the run is ok (Q271-4 (a), Design Q670). The nightlies are read first (proposal)',
    ],
    [cron_line(1767225630000)],
    [ok],
    settings={"NIGHTLY_LISTING": "on", "RELEASE_LISTING": "on"},
    github={
        'api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=30': ('{"message":"Server Error"}', {"status": 502}),
        'api.github.com/repos/roc-lang/roc/releases%3Fper_page=30': (rlist, None),
    },
    tokens=False,
    glog=[f'GET {GH}/roc-lang/nightlies/releases?per_page=30', f'GET {GH}/roc-lang/roc/releases?per_page=30'],
    db=TC_Q + tsv(rows010),
    logs=[{"level": "warn", "msg": "listing read failed", "repo": "roc-lang/nightlies", "status": 502}],
)

# compat/rl-release-sweep: Q271-7 (a), Design Q670: GET /v1/sweeps/0.1.0 as for a nightly. The data of compat/ap39-sweeps with the first nightly made the release 0.1.0.
src = f'{CASES}/compat/ap39-sweeps'
NAA = 'nightly-2026-10-29-aaaaaaa'
seed_s = open(f'{src}/seed.sql').read()
seed_s = seed_s.replace(f"(1, 'roc-lang/nightlies:linux_x86_64', '{NAA}',", "(1, 'roc-lang/roc:linux_x86_64', '0.1.0',")
seed_s = seed_s.replace(f"VALUES (5571556846250, 'linux_x86_64', '{NAA}', 'roc_nightly-linux_x86_64.tar.gz',", f"VALUES ({cid(R010)}, 'linux_x86_64', '0.1.0', 'roc-linux_x86_64-0.1.0.tar.gz',")
assert '5571556846250' not in seed_s and NAA not in seed_s, 'the nightly is still in the seed'
first = open(f'{src}/expect/responses.jsonl').readline()
case(
    'compat', 'rl-release-sweep',
    'R-AP39 R-MX4 R-MX11 R-IK9',
    [
        'GET /v1/sweeps/0.1.0: the answer of a nightly with the same data (compat/ap39-sweeps request 1, where 0.1.0 was nightly-2026-10-29-aaaaaaa): Q271-7 (a), Design Q670. If the line of the release changes the member set by a rule of the design, the code agent writes a dispute',
        'GET /v1/sweeps/0.1.1 (a release with no toolchains row): 404 `no toolchain for the tag 0.1.1`, as a nightly with no row',
        'GET /v1/sweeps/0.1.0-safe: 404 `no sweep for a twin` (Q663 (4))',
    ],
    [{"method": "GET", "path": "/v1/sweeps/0.1.0", "now": 1767225600000}, {"method": "GET", "path": "/v1/sweeps/0.1.1", "now": 1767225600000}, {"method": "GET", "path": "/v1/sweeps/0.1.0-safe", "now": 1767225600000}],
    [json.loads(first), {"status": 404, "problem": {"type": "/errors/not-found", "detail": "no toolchain for the tag 0.1.1"}}, {"status": 404, "problem": {"type": "/errors/not-found", "detail": "no sweep for a twin"}}],
    seed=seed_s,
    tokens=False,
)
print('ok')
