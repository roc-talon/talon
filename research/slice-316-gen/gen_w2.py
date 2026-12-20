#!/usr/bin/env python3
"""Slice 316: the W2 cases gs1 to gs6 and gs10 to gs27 (docs/slices/316-github-spelling.md section 4).
Usage: research/slice-316-gen/gen_w2.py   (writes worker/tests/cases/{ingest,publish,webhook,reconcile,reads}/gs*/)
The bundles come from tracked cases (ingest/pu4-index-kinds, webhook/pu13-index-new, publish/pu1-publish-package).
The expected values are written here by hand from the rules G1 to G5, not read from a run."""
import hashlib, json, os, shutil

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
CASES = os.path.join(ROOT, 'worker/tests/cases')
B58 = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz'
NOW = 1767225630000
PUB = '2026-10-20T12:00:00Z'
PUB_MS = 1792497600000
H = '7XLjywmoYDZJNNrjftyqesb2Vy3sAmsUCi2K4fYH7C2J'      # the package of pu4-index-kinds
OTHER = 'GhNHMVJY6R442LVRqYF74FHPi7uW1AzN8WX36DuhYCuQ'  # a hash that no case reads
PKG = '7vPYjfhbZHSnJGojEnpq5C9TUs1BCEa3u3w6uTSRgdqi'    # a real package bundle (ingest/a313-ingest-app-url-beside-package)
APP = 'EHxNvEvSwTenWMhL3zWBqCjpWkGkemDzuwM9hWMVVCfq'    # a real app bundle (the same case)
APP2 = '3qSFKCr3HiDM61zZd8gMRNSoKf9zRH7zMQcb3UfZ2Rgf'   # another app (ingest/a314c1-ingest-another-app)
ROC = 'nightly-2026-10-31-f7bef6b'

def b58(s):
    n = 0
    for c in s: n = n * 58 + B58.index(c)
    return n.to_bytes(32, 'big')

def name_id(kind, raw):  # R-IK2
    return int.from_bytes(hashlib.sha256(bytes([kind]) + raw).digest()[:8], 'big', signed=True)

def version_col(v):  # R-IK5, an exact X.Y.Z
    a, b, c = map(int, v.split('.'))
    return ((a << 48) | (b << 32) | (c << 16) | 0xFFFF) - (1 << 63)

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb' if isinstance(text, bytes) else 'w') as f: f.write(text)

def url(name, tag, file): return f'https://github.com/{name}/releases/download/{tag}/{file}.tar.zst'
def post(u, **more): return {'method': 'POST', 'path': '/v1/releases', 'json': {'url': u}, 'now': NOW, **more}
def jl(rows): return ''.join(json.dumps(r, separators=(',', ':'), ensure_ascii=False) + '\n' for r in rows)

def wire(idx, name, tag, group_tag, file, prefix='', **more):
    r = {'log_index': idx, 'provenance': ['ingest'], 'hash': H, 'group': f'github.com/{name}/releases/download/{group_tag}/{prefix}', 'series': '1',
         'version': '1.2.0', 'url': url(name, tag, file), 'tag': tag, 'roc_version': ROC, 'repo': name.lower(), 'published_at': PUB_MS,
         'yanked': False, 'yank_reason': None, 'withdrawn': None}
    r.update(more)
    return r

def ok(status, release):
    return {'status': status, 'headers': {'location': f'/v1/artifacts/{H}' if status == 201 else None}, 'json': {'release': release}}

def conflict(name, tag='{v}', prefix='', sent=OTHER, stored=H, v='1.2.0'):
    return {'status': 409, 'problem': {'type': '/errors/label-conflict',
            'detail': f'the label github.com/{name}/releases/download/{tag}/{prefix} {v} has the hash {stored} in the index, not {sent}: release a new version'}}

def github(case, asked, full, tag, file, rid=501, oid=9001):
    """The repository read has the spelling of the request. Each later read has the spelling of GitHub (G1, proposal P2 of the slice file).
    GitHub answers each spelling, so the fixture has the routes of both: a wrong spelling then shows in github.log and in the DB, not as a missing route. The 2 trees have the same bytes."""
    if asked != full: github(case, full, full, tag, file, rid, oid); served(case, asked, full, tag, file, rid, oid); return reads(asked, full, tag, file)
    served(case, full, full, tag, file, rid, oid)
    return reads(asked, full, tag, file)

def served(case, at, full, tag, file, rid, oid):
    g = os.path.join(case, 'github')
    owner, repo = full.split('/')
    write(f'{g}/api.github.com/repos/{at}/%2F', json.dumps({'id': rid, 'name': repo, 'full_name': full, 'private': False,
          'owner': {'login': owner, 'id': oid, 'type': 'Organization'}, 'description': None, 'visibility': 'public', 'default_branch': 'main'}))
    write(f'{g}/api.github.com/repos/{at}/releases/tags/{tag}', json.dumps({'id': 1, 'tag_name': tag, 'name': None, 'draft': False, 'prerelease': False,
          'created_at': PUB, 'published_at': PUB, 'body': None, 'assets': [{'id': 1, 'name': f'{file}.tar.zst', 'label': None,
          'content_type': 'application/octet-stream', 'state': 'uploaded', 'size': 10, 'digest': None}]}))
    src = f'{CASES}/ingest/pu4-index-kinds/github/github.com/acme/roc-thing/releases/download/1.2.0/{H}.tar.zst'
    write(f'{g}/github.com/{at}/releases/download/{tag}/{file}.tar.zst', open(src, 'rb').read())
    write(f'{g}/raw.githubusercontent.com/{at}/{tag}/.roc-version', ROC + '\n')

def bundle(h):
    case = {PKG: 'a313-ingest-app-url-beside-package', APP: 'a313-ingest-app-url-beside-package', APP2: 'a314c1-ingest-another-app'}[h]
    return open(f'{CASES}/ingest/{case}/github/github.com/acme/joy/releases/download/1.0.0/{h}.tar.zst', 'rb').read()

def release_json(tag, hashes, id=9001):
    return {'id': id, 'tag_name': tag, 'name': None, 'draft': False, 'prerelease': False, 'created_at': PUB, 'published_at': PUB, 'body': None,
            'assets': [{'id': i + 1, 'name': f'{h}.tar.zst', 'label': None, 'content_type': 'application/octet-stream', 'state': 'uploaded', 'size': 10, 'digest': None} for i, h in enumerate(hashes)]}

def swapped(case, name, tag, h, nth=''):
    """The release of `name` has only the bundle `h`, from the read number `nth` of the release (slice 314c1, N6: a 409 of a URL with no file prefix needs the release and the bundle). Returns the reads."""
    g = os.path.join(case, 'github')
    write(f'{g}/api.github.com/repos/{name}/releases/tags/{tag}{nth}', json.dumps(release_json(tag, [h])))
    write(f'{g}/github.com/{name}/releases/download/{tag}/{h}.tar.zst', bundle(h))
    return reads(name, name, tag, h)[:3]

def reads(asked, full, tag, file):
    return [f'GET https://api.github.com/repos/{asked}', f'GET https://api.github.com/repos/{full}/releases/tags/{tag}',
            f'GET {url(full, tag, file)}', f'GET https://raw.githubusercontent.com/{full}/{tag}/.roc-version']

DB = '''@ SELECT value FROM names WHERE kind = 2 AND value LIKE '%roc-thing%' ORDER BY value
{names}@ SELECT idx, grp, version, hash FROM log ORDER BY idx
{log}@ SELECT r.log_index, f.value, n.value, r.url, r.tag FROM releases r JOIN names f ON f.id = r.form JOIN names n ON n.id = r.repo ORDER BY r.log_index
{rel}@ SELECT release, via FROM provenance ORDER BY release, via
{prov}@ SELECT n.value, r.repository_id FROM repos r JOIN names n ON n.id = r.repo ORDER BY n.value
{repos}'''

def db(group, u, tag, vias=(3,), rid=501, name='acme/roc-thing'):
    t = '\t'.join
    return DB.format(names=group + '\n', log=t(['1', group, '1.2.0', H]) + '\n', rel=t(['1', group, name, u, tag]) + '\n',
                     prov=''.join(f'1\t{v}\n' for v in vias), repos=f'{name}\t{rid}\n')

def case(area, name, rules, notes, reqs, resps, calls, log, dbtext):
    d = f'{CASES}/{area}/{name}'
    write(f'{d}/rules', rules + '\n')
    write(f'{d}/notes.txt', notes + '\n')
    write(f'{d}/requests.jsonl', jl(reqs))
    write(f'{d}/expect/responses.jsonl', jl(resps))
    write(f'{d}/expect/d1-calls', ''.join(str(c) + '\n' for c in calls))
    if log: write(f'{d}/expect/github.log', '\n'.join(log) + '\n')
    write(f'{d}/expect/db.tsv', dbtext)

def rows_sql(name, v, h, rid=501, oid=9001, via=3, kind=1, exposes='["Zeta","Alpha"]'):
    """The rows that an ingest of `name` (in this spelling) writes: one release of the log index 1."""
    g = f'github.com/{name}/releases/download/{{v}}/'
    art, form, repo = name_id(1, b58(h)), name_id(2, g.encode()), name_id(3, name.lower().encode())
    return f'''INSERT INTO names (id, kind, value) VALUES ({art}, 1, X'{b58(h).hex().upper()}'), ({form}, 2, '{g}'), ({repo}, 3, '{name.lower()}');
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES ({art}, {kind}, '{exposes}', NULL, NULL, 372);
INSERT INTO log (idx, grp, version, hash, time) VALUES (1, '{g}', '{v}', '{h}', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (1, {form}, {version_col(v)}, '', {art}, {repo}, '{url(name, v, h)}', '{v}', '{ROC}', {PUB_MS}, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (1, {via}, NULL, 1767000000000);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES ({repo}, {rid}, {oid}, 0, NULL, 1767000000000, 1767000000000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES ({repo}, NULL, NULL, 1767003600000, 0, 0);
'''

def db2(like, group, old, new, vias, rid, name):
    """The DB after a rename: one group with 2 leaves. `old` and `new` are (version, hash, url)."""
    t = '\t'.join
    return DB.replace('%roc-thing%', like).format(names=group + '\n', log=''.join(t([str(i), group, v, h]) + '\n' for i, (v, h, u) in ((1, old), (2, new))),
        rel=''.join(t([str(i), group, name, u, v]) + '\n' for i, (v, h, u) in ((1, old), (2, new))), prov=''.join(f'{r}\t{v}\n' for r, v in vias), repos=f'{name}\t{rid}\n')

def fresh(area, name):
    d = f'{CASES}/{area}/{name}'
    shutil.rmtree(d, ignore_errors=True)
    return d

GH = 'Acme/Roc-Thing'
GROUP = f'github.com/{GH}/releases/download/{{v}}/'
REL = wire(1, GH, '1.2.0', '{v}', H)

# gs1: another case first, then the spelling of GitHub.
d = fresh('ingest', 'gs1-other-case-first')
log = github(d, 'acme/roc-thing', GH, '1.2.0', H) + swapped(d, GH, '1.2.0', PKG, '.2')
case('ingest', 'gs1-other-case-first', 'G1 G3 G5 Q726 R-AP1 R-AP9 R-PU14 R-PU19 R-AP56 (slice 316)',
     '''GitHub spells the repository Acme/Roc-Thing (full_name).
1: POST acme/roc-thing: 201. The stored url and the group have Acme/Roc-Thing (G1). One repository read, as before
2: POST Acme/Roc-Thing, the same file: 200, the release of line 1. No GitHub read, no write, one D1 call (G5)
3: POST ACME/ROC-THING, the same file: 200, the same (G5)
4: POST acme/ROC-thing, another hash: 409 label-conflict, the group as stored (G5, R-PU19). The release now has the other package. A URL with no file prefix needs its kind, so the repository, the release and the bundle are read first, in the stored spelling (slice 314c1, N6). No .roc-version, no write
5: GET the package in a fourth spelling: the one release (G3)
db: one group, one leaf, one release, one provenance row. Red before the slice: 1 stores acme/roc-thing, 2 and 3 make new groups.''',
     [post(url('acme/roc-thing', '1.2.0', H)), post(url(GH, '1.2.0', H)), post(url('ACME/ROC-THING', '1.2.0', H)), post(url('acme/ROC-thing', '1.2.0', PKG)),
      {'method': 'GET', 'path': '/v1/packages/ACME/roc-Thing/releases', 'now': NOW}],
     [ok(201, REL), ok(200, REL), ok(200, REL), conflict(GH, sent=PKG), {'status': 200, 'json': {'releases': [REL]}, 'json_len': {'releases': 1}}],
     [2, 1, 1, 1, '-'], log, db(GROUP, url(GH, '1.2.0', H), '1.2.0'))

# gs2: the spelling of GitHub first, then another case, also when the release is yanked.
d = fresh('ingest', 'gs2-github-case-first')
log = github(d, GH, GH, '1.2.0', H)
served(d, 'acme/roc-thing', GH, '1.2.0', H, 501, 9001)
log += swapped(d, GH, '1.2.0', PKG, '.2')
case('ingest', 'gs2-github-case-first', 'G1 G5 Q726 R-AP9 R-PU14 R-PU19 R-AP49 R-RE10 (slice 316)',
     '''1: POST Acme/Roc-Thing: 201 (as before the slice)
2: POST acme/roc-thing, the same file: 200, the release of line 1, no GitHub read (G5)
3: POST acme/roc-thing, another hash: 409, the group as stored (G5, R-PU19), after the reads of the repository, the release (it now has the other package) and the bundle (slice 314c1, N6)
(sql) the release 1 is yanked, with a reason
4: POST acme/roc-thing again: 200 with yanked true and the reason. The read of the reasons must find the same release as the read of the label, else the answer is 500 (R-RE10)
Red before the slice: 2 and 3 read GitHub and make a second group.''',
     [post(url(GH, '1.2.0', H)), post(url('acme/roc-thing', '1.2.0', H)), post(url('acme/roc-thing', '1.2.0', PKG)),
      {'sql': ['UPDATE releases SET yanked = 1 WHERE log_index = 1',
               "INSERT INTO yanks (release, seq, action, by, claims, reason, time) VALUES (1, 1, 0, 1, NULL, 'broken build', 1767225630001)"]},
      post(url('acme/roc-thing', '1.2.0', H))],
     [ok(201, REL), ok(200, REL), conflict(GH, sent=PKG), ok(200, {**REL, 'yanked': True, 'yank_reason': 'broken build'})],
     [2, 1, 1, 1], log, db(GROUP, url(GH, '1.2.0', H), '1.2.0'))

# gs3: the tag and the file prefix keep their case.
d = fresh('ingest', 'gs3-tag-prefix-case')
F = f'Engine-{H}'
G3 = f'github.com/{GH}/releases/download/V{{v}}/Engine-'
R3 = wire(1, GH, 'V1.2.0', 'V{v}', F, prefix='Engine-')
log = github(d, 'ACME/roc-thing', GH, 'V1.2.0', F)
case('ingest', 'gs3-tag-prefix-case', 'G1 G4 G5 Q726 R-DI5 R-PU6 R-AP49 (slice 316)',
     '''1: POST ACME/roc-thing, the tag V1.2.0, the file Engine-<hash>: 201. Only the owner and the repository change: the tag, the file prefix and the hash keep their case (G4)
2: POST acme/Roc-Thing, the same tag and file: 200, the same release (G5)
3: POST acme/roc-THING, the same tag and prefix, another hash: 409 with the stored group and NO GitHub read. A URL with a file prefix has one label, so its kind is not necessary (slice 314c1, N6)
The compare of the tag and of the prefix is by exact text: W0 SpellingTest.''',
     [post(url('ACME/roc-thing', 'V1.2.0', F)), post(url('acme/Roc-Thing', 'V1.2.0', F)), post(url('acme/roc-THING', 'V1.2.0', f'Engine-{OTHER}'))],
     [ok(201, R3), ok(200, R3), conflict(GH, 'V{v}', 'Engine-')], [2, 1, 1], log, db(G3, url(GH, 'V1.2.0', F), 'V1.2.0'))

# gs4: the index has an old spelling (written before the slice).
d = fresh('ingest', 'gs4-index-other-case')
OLD = 'acme/roc-thing'
OG = f'github.com/{OLD}/releases/download/{{v}}/'
write(f'{d}/seed.sql', rows_sql(OLD, '1.2.0', H))
served(d, GH, GH, '1.2.0', H, 501, 9001)
served(d, OLD, GH, '1.2.0', H, 501, 9001)
log = swapped(d, OLD, '1.2.0', PKG)
case('ingest', 'gs4-index-other-case', 'G5 Q726 R-AP9 R-PU14 R-PU19 (slice 316)',
     '''The index has the release under acme/roc-thing (written before the slice, or before a rename of the letter case on GitHub).
1: POST Acme/Roc-Thing, the same file: 200 with the INDEXED release, in its stored spelling. No GitHub read, no write (G5)
2: POST Acme/Roc-Thing, another hash: 409 with the stored group, after the reads of the repository, the release (it has the other package) and the bundle, in the stored spelling (slice 314c1, N6)
A NEW version of this repository (G2): ingest/gs11-rename-new-version.''',
     [post(url(GH, '1.2.0', H)), post(url(GH, '1.2.0', PKG))],
     [ok(200, wire(1, OLD, '1.2.0', '{v}', H)), conflict(OLD, sent=PKG)], [1, 1], log, db(OG, url(OLD, '1.2.0', H), '1.2.0'))

# gs5: an ingest in another case, then the webhook job and the poll job of the same release.
d = fresh('webhook', 'gs5-job-after-ingest')
src = f'{CASES}/webhook/pu13-index-new'
shutil.copytree(f'{src}/github', f'{d}/github')
shutil.copy(f'{src}/settings.json', f'{d}/settings.json')
JH = '3wSiK7wXpyfyGaYsSrd3Wp5aP2Wq6dUdBnmX9xUJBmq4'
repo_json = json.load(open(f'{src}/github/api.github.com/repositories/500'))
for host in ('api.github.com/repos', 'github.com', 'raw.githubusercontent.com'):
    shutil.copytree(f'{src}/github/{host}/Acme/Lib', f'{d}/github/{host}/acme/lib')
write(f'{d}/github/api.github.com/repos/acme/lib/%2F', json.dumps(repo_json, separators=(',', ':')))
JG = 'github.com/Acme/Lib/releases/download/{v}/'
job = lambda i, ev, inst: {'queue': 'talon-index', 'messages': [{'id': i, 'attempts': 1, 'body': {'event': ev, 'action': 'published', 'installation_id': inst, 'repository_id': 500, 'release_id': 9001, 'repository_ids': []}}]}
acked = lambda i: {'outcome': 'ok', 'acked': [i], 'retried': []}
rel = {'log_index': 1, 'hash': JH, 'group': JG, 'version': '1.0.0', 'url': url('Acme/Lib', '1.0.0', JH), 'tag': '1.0.0', 'repo': 'acme/lib', 'provenance': ['ingest']}
jdb = db(JG, url('Acme/Lib', '1.0.0', JH), '1.0.0', (1, 2, 3), 500, 'acme/lib').replace('1.2.0', '1.0.0').replace(H, JH).replace('%roc-thing%', '%Acme%').replace("'%Acme%'", "'github.com/acme/%'")
case('webhook', 'gs5-job-after-ingest', 'G1 G2 Q726 R-PU13 R-PU14 R-PU15 R-PU21 (slice 316)',
     '''GitHub spells the repository Acme/Lib.
1: POST acme/lib 1.0.0: 201, stored as Acme/Lib (G1)
2: the webhook job of the same release (full name Acme/Lib from GET /repositories/500): only the provenance row webhook (via 1). Acked
3: the poll job of the reconcile for the same release: only the provenance row poll (via 2). Acked
db: one group, one leaf, one release with 3 provenance rows. Red before the slice: the job makes a second group and a second leaf.''',
     [post(url('acme/lib', '1.0.0', JH)), job('m1', 'release', 55), job('m2', 'poll', 0)],
     [{'status': 201, 'json': {'release': rel}}, acked('m1'), acked('m2')], [2, '-', '-'],
     ['GET https://api.github.com/repos/acme/lib', 'GET https://api.github.com/repos/Acme/Lib/releases/tags/1.0.0', f'GET {url("Acme/Lib", "1.0.0", JH)}',
      'GET https://raw.githubusercontent.com/Acme/Lib/1.0.0/.roc-version', 'GET https://api.github.com/repositories/500', 'GET https://api.github.com/repos/Acme/Lib/releases/9001',
      'GET https://api.github.com/repositories/500', 'GET https://api.github.com/repos/Acme/Lib/releases/9001'], jdb)

# gs6: a publish. The token names the repository as GitHub spells it, the url of the body has another case.
d = fresh('publish', 'gs6-publish-other-case')
src = f'{CASES}/publish/pu1-publish-package'
PH = 'GDEmHbkSpoRbt2HmNveu99RfF3CwmLgnGYn9vHFPsnk1'
PN, PG = 'Acme/Roc-Json', 'github.com/Acme/Roc-Json/releases/download/{v}/'
shutil.copytree(f'{src}/github', f'{d}/github')
for host in ('api.github.com/repos', 'github.com', 'raw.githubusercontent.com'):
    shutil.copytree(f'{src}/github/{host}/acme/roc-json', f'{d}/github/{host}/{PN}')
shutil.copy(f'{src}/settings.json', f'{d}/settings.json')
write(f'{d}/tokens.json', json.dumps({'pub': {'base': 'publish', 'claims': {'repository': PN}}}, indent=1) + '\n')
pub = lambda u: {**post(u), 'token': 'pub'}
prel = {'log_index': 1, 'provenance': ['oidc'], 'hash': PH, 'group': PG, 'version': '1.2.0', 'url': url(PN, '1.2.0', PH), 'tag': '1.2.0', 'repo': 'acme/roc-json'}
pdb = db(PG, url(PN, '1.2.0', PH), '1.2.0', (0,), 812345, 'acme/roc-json').replace(H, PH).replace("'%roc-thing%'", "'github.com/acme/roc-json/%'")
other = swapped(d, PN, '1.2.0', PKG, '.2')[1:]  # a publish does not read the repository (R-PU31)
case('publish', 'gs6-publish-other-case', 'G1 G5 Q726 R-AP8 R-PU14 R-PU15 R-PU19 R-TP3 (slice 316)',
     '''The claim `repository` is Acme/Roc-Json: the spelling of GitHub, with no GitHub read of the repository (R-PU31).
1: publish with the url acme/roc-json: 201 (R-TP3 row 4: the compare has no letter case). The stored url and the group have Acme/Roc-Json (G1)
2: publish with the url Acme/Roc-Json, the same file: 200, the same release, nothing is written (G5)
3: publish with the url ACME/roc-json, another hash: 409 with the stored group (G5, R-PU19), after the reads of the release (it now has the other package) and the bundle (slice 314c1, N6)
Red before the slice: 1 stores acme/roc-json, 2 makes a second group.''',
     [pub(url('acme/roc-json', '1.2.0', PH)), pub(url(PN, '1.2.0', PH)), pub(url('ACME/roc-json', '1.2.0', PKG))],
     [{'status': 201, 'json': {'release': prel}}, {'status': 200, 'headers': {'location': None}, 'json': {'release': prel}},
      {'status': 409, 'problem': {'type': '/errors/label-conflict', 'detail': f'the label {PG} 1.2.0 has the hash {PH} in the index, not {PKG}: release a new version'}}],
     [2, 1, 1],
     ['GET https://token.actions.githubusercontent.com/.well-known/jwks', f'GET https://api.github.com/repos/{PN}/releases/tags/1.2.0', f'GET {url(PN, "1.2.0", PH)}',
      f'GET https://raw.githubusercontent.com/{PN}/1.2.0/.roc-version'] + other, pdb)

# gs10: each read route with a name in another case. Green before the slice.
d = fresh('reads', 'gs10-read-any-case')
log = github(d, GH, GH, '1.2.0', H)
get = lambda path: {'method': 'GET', 'path': path, 'now': NOW}
one = {'status': 200, 'json': {'releases': [REL]}, 'json_len': {'releases': 1}}
short = lambda text: {'status': 200, 'json': {'matches': [{'short': text, 'matches': [{'name': 'acme/roc-thing', 'state': 'active', 'first_log_index': 1}]}]}}
found = lambda: {'status': 200, 'json': {'packages': [{'name': 'acme/roc-thing'}]}, 'json_len': {'packages': 1}}
case('reads', 'gs10-read-any-case', 'G3 Q726 R-AP1 R-AP7 R-AP56 R-SN1 R-SN5 (slice 316, guard)',
     '''The stored spelling is Acme/Roc-Thing. Each read finds it with each letter case (G3). Green before the slice.
1: POST Acme/Roc-Thing: 201
2, 3, 4: R-AP1 with acme/roc-thing, Acme/Roc-Thing and ACME/ROC-THING: the release, with the stored spelling
5, 6: ?short=roc-thing and ?short=Thing (the answer repeats the text as sent)
7, 8: ?q=roc-thing and ?q=Acme/ROC''',
     [post(url(GH, '1.2.0', H)), get('/v1/packages/acme/roc-thing/releases'), get('/v1/packages/Acme/Roc-Thing/releases'), get('/v1/packages/ACME/ROC-THING/releases'),
      get('/v1/packages?short=roc-thing'), get('/v1/packages?short=Thing'), get('/v1/packages?q=roc-thing'), get('/v1/packages?q=Acme%2FROC')],
     [ok(201, REL), one, one, one, short('roc-thing'), short('Thing'), found(), found()],
     [2] + ['-'] * 7, log, db(GROUP, url(GH, '1.2.0', H), '1.2.0'))

# gs11: a rename of the letter case, then an ingest of a new version.
d = fresh('ingest', 'gs11-rename-new-version')
write(f'{d}/seed.sql', rows_sql(OLD, '1.2.0', OTHER))
served(d, OLD, GH, '1.3.0', H, 501, 9001)
served(d, GH, GH, '1.3.0', H, 501, 9001)
R11 = {**wire(2, OLD, '1.3.0', '{v}', H), 'version': '1.3.0'}
case('ingest', 'gs11-rename-new-version', 'G2 G5 Q726 R-AP9 R-PU14 R-AP41 (slice 316)',
     '''The index has 1.2.0 of acme/roc-thing. GitHub has the new spelling Acme/Roc-Thing (a rename of the letter case).
1: POST Acme/Roc-Thing 1.3.0: 201 in the group of the index, acme/roc-thing (G2). 2 D1 calls (R-AP41)
2: POST ACME/roc-thing 1.3.0, the same file: 200, the release of line 1 (G5)
db: one group with 2 leaves. Red before the slice: 1 makes a second group.''',
     [post(url(GH, '1.3.0', H)), post(url('ACME/roc-thing', '1.3.0', H))], [ok(201, R11), ok(200, R11)], [2, 1], reads(OLD, OLD, '1.3.0', H),
     db2('%roc-thing%', OG, ('1.2.0', OTHER, url(OLD, '1.2.0', OTHER)), ('1.3.0', H, url(OLD, '1.3.0', H)), [(1, 3), (2, 3)], 501, OLD))

# gs12: the same with a publish.
d = fresh('publish', 'gs12-rename-publish')
src = f'{CASES}/publish/pu1-publish-package'
PO, POG = 'acme/roc-json', 'github.com/acme/roc-json/releases/download/{v}/'
shutil.copytree(f'{src}/github', f'{d}/github')
for host in ('api.github.com/repos', 'github.com', 'raw.githubusercontent.com'):
    shutil.copytree(f'{src}/github/{host}/acme/roc-json', f'{d}/github/{host}/{PN}')
shutil.copy(f'{src}/settings.json', f'{d}/settings.json')
write(f'{d}/tokens.json', json.dumps({'pub': {'base': 'publish', 'claims': {'repository': PN}}}, indent=1) + '\n')
write(f'{d}/seed.sql', rows_sql(PO, '1.1.0', OTHER, 812345, 612345, 0))
prel = {'log_index': 2, 'provenance': ['oidc'], 'hash': PH, 'group': POG, 'version': '1.2.0', 'url': url(PO, '1.2.0', PH), 'tag': '1.2.0', 'repo': PO}
case('publish', 'gs12-rename-publish', 'G2 G5 Q726 R-AP8 R-PU15 R-AP41 (slice 316)',
     '''The index has 1.1.0 of acme/roc-json. The claim `repository` has the new spelling Acme/Roc-Json.
1: publish Acme/Roc-Json 1.2.0: 201 in the group of the index, acme/roc-json (G2). 2 D1 calls (R-AP41)
2: the same publish again: 200, nothing is written (G5)
db: one group with 2 leaves. Red before the slice: 1 makes a second group.''',
     [pub(url(PN, '1.2.0', PH)), pub(url(PN, '1.2.0', PH))],
     [{'status': 201, 'json': {'release': prel}}, {'status': 200, 'headers': {'location': None}, 'json': {'release': prel}}], [2, 1],
     ['GET https://token.actions.githubusercontent.com/.well-known/jwks', f'GET https://api.github.com/repos/{PO}/releases/tags/1.2.0', f'GET {url(PO, "1.2.0", PH)}',
      f'GET https://raw.githubusercontent.com/{PO}/1.2.0/.roc-version'],
     db2('github.com/acme/roc-json/%', POG, ('1.1.0', OTHER, url(PO, '1.1.0', OTHER)), ('1.2.0', PH, url(PO, '1.2.0', PH)), [(1, 0), (2, 0)], 812345, PO))

# gs13: the same with a webhook job and a poll job of the reconcile.
d = fresh('webhook', 'gs13-rename-job')
src = f'{CASES}/webhook/pu13-index-new'
shutil.copytree(f'{src}/github', f'{d}/github')
shutil.copy(f'{src}/settings.json', f'{d}/settings.json')
for host in ('api.github.com/repos', 'github.com', 'raw.githubusercontent.com'):
    shutil.copytree(f'{src}/github/{host}/Acme/Lib', f'{d}/github/{host}/acme/lib')
write(f'{d}/seed.sql', rows_sql('acme/lib', '0.9.0', OTHER, 500, 10))
LG = 'github.com/acme/lib/releases/download/{v}/'
by_id = ['GET https://api.github.com/repositories/500', 'GET https://api.github.com/repos/Acme/Lib/releases/9001']
case('webhook', 'gs13-rename-job', 'G2 Q726 R-PU13 R-PU15 R-PU21 (slice 316)',
     '''The index has 0.9.0 of acme/lib. GitHub has the new spelling Acme/Lib (GET /repositories/500).
1: the webhook job of the release 1.0.0: it is stored in the group of the index, acme/lib (G2). Acked
2: the poll job of the reconcile for the same release: only the provenance row poll (via 2). Acked
db: one group with 2 leaves. Red before the slice: 1 makes a second group.''',
     [job('m1', 'release', 55), job('m2', 'poll', 0)], [acked('m1'), acked('m2')], ['-', '-'],
     by_id + ['GET https://api.github.com/repos/acme/lib/releases/tags/1.0.0', f'GET {url("acme/lib", "1.0.0", JH)}', 'GET https://raw.githubusercontent.com/acme/lib/1.0.0/.roc-version'] + by_id,
     db2('github.com/acme/lib/%', LG, ('0.9.0', OTHER, url('acme/lib', '0.9.0', OTHER)), ('1.0.0', JH, url('acme/lib', '1.0.0', JH)), [(1, 3), (2, 1), (2, 2)], 500, 'acme/lib'))

# gs14, gs15: 2 ingests of a new repository at the same time. The rows of the other request appear between the pre-read and the write (github/<file>.sql).
def race(name, winner, resp, notes):
    d = fresh('ingest', name)
    log = github(d, OLD, GH, '1.2.0', H)
    write(f'{d}/github/api.github.com/repos/{OLD}/%2F.sql', rows_sql(GH, '1.2.0', winner))
    case('ingest', name, 'G1 G2 G5 Q726 R-SG8 R-PU14 R-PU19 (slice 316)', notes, [post(url(OLD, '1.2.0', H))], [resp], [2], log,
         db(GROUP, url(GH, '1.2.0', winner), '1.2.0').replace(H, winner))
race('gs14-race-same-hash', H, ok(200, REL), '''Two ingests of a new repository at the same time, one with Acme/Roc-Thing, one with acme/roc-thing. The other one writes its rows after the pre-read of this one (the SQL runs just before the answer of GET /repos/acme/roc-thing).
1: POST acme/roc-thing 1.2.0: both requests use `full_name`, so the label is the same. The batch writes no second leaf: 200 with the release of the other request
db: one group, one leaf, one provenance row. Red before the slice: 201 and a second leaf.''')
race('gs15-race-other-hash', OTHER, {'status': 409, 'problem': {'type': '/errors/label-conflict',
     'detail': f'the label {GROUP} 1.2.0 has another hash in the index, not {H}: release a new version'}}, '''As gs14, but the other request has another hash for the version.
1: POST acme/roc-thing 1.2.0: the trigger `label-conflict` stops the batch: 409, with the stored group
db: only the rows of the other request. Red before the slice: 201 and a second leaf.''')

# ---- slice 316 with slice 314c1: an app with no file prefix (docs/slices/316-github-spelling.md 12.3) ----
# The derived prefix: the repository name in lower case, with no `roc-` at the start, then `-` (314c1, N1). The group: the spelling of the index, else of GitHub (G1, G2), then the prefix.
JOY = 'Acme/Joy'
jgroup = lambda name, prefix='': f'github.com/{name}/releases/download/{{v}}/{prefix}'
JWKS = 'GET https://token.actions.githubusercontent.com/.well-known/jwks'

def joy_repo(full): return json.dumps({'id': 500, 'name': full.split('/')[1], 'full_name': full, 'private': False, 'owner': {'login': full.split('/')[0], 'id': 50, 'type': 'Organization'},
                                       'description': None, 'visibility': 'public', 'default_branch': 'main'})

def joy(case, names, full, releases, nth=''):
    """GitHub has the repository `full`. Each spelling of `names` is served. `releases`: tag -> the bundles. `nth` is for the repository only."""
    g = os.path.join(case, 'github')
    write(f'{g}/api.github.com/repositories/500', joy_repo(full))
    for name in names:
        write(f'{g}/api.github.com/repos/{name}/%2F{nth}', joy_repo(full))
        for tag, hashes in releases.items():
            write(f'{g}/api.github.com/repos/{name}/releases/tags/{tag}', json.dumps(release_json(tag, hashes)))
            write(f'{g}/raw.githubusercontent.com/{name}/{tag}/.roc-version', ROC + '\n')
            for h in hashes: write(f'{g}/github.com/{name}/releases/download/{tag}/{h}.tar.zst', bundle(h))

def joy_reads(asked, name, tag, h, *others):
    """An ingest that writes: the repository, the release, the bundle of the URL, the other bundle of a pair, .roc-version."""
    r = reads(asked, name, tag, h)
    return r[:3] + [f'GET {url(name, tag, o)}' for o in others] + r[3:]

def jrow(idx, name, v, h, prefix='', **more):
    return {'log_index': idx, 'provenance': ['ingest'], 'hash': h, 'group': jgroup(name, prefix), 'version': v, 'url': url(name, v, h), 'tag': v, 'repo': name.lower(),
            'yanked': False, 'yank_reason': None, 'withdrawn': None, **more}

def jok(status, release): return {'status': status, 'headers': {'location': f"/v1/artifacts/{release['hash']}" if status == 201 else None}, 'json': {'release': release}}

def jdb(rows, vias, repo, forms=None):
    """All groups of the DB, the log, the releases, the provenance, the repository. `rows`: (name, version, hash, prefix)."""
    t = '\t'.join
    forms = forms or sorted({jgroup(n, p) for n, v, h, p in rows})
    return DB.replace('%roc-thing%', 'github.com/acme/%').format(names=''.join(f + '\n' for f in forms), log=''.join(t([str(i + 1), jgroup(n, p), v, h]) + '\n' for i, (n, v, h, p) in enumerate(rows)),
        rel=''.join(t([str(i + 1), jgroup(n, p), repo, url(n, v, h), v]) + '\n' for i, (n, v, h, p) in enumerate(rows)), prov=''.join(f'{r}\t{v}\n' for r, v in vias), repos=f'{repo}\t500\n')

RULES_J = 'R-PU6 R-PU14 R-PU19 R-ID2 N1 N2 N6 Q726'

# gs18, gs19: the ingest of an app alone, in 3 spellings, and another app.
def app_ingest(name, full, asked, prefix, notes):
    d = fresh('ingest', name)
    a, b, c = asked
    joy(d, {full, *asked}, full, {'1.0.0': [APP]})
    log = joy_reads(a, full, '1.0.0', APP) + swapped(d, full, '1.0.0', APP2, '.2')
    row = jrow(1, full, '1.0.0', APP, prefix)
    case('ingest', name, f'{RULES_J} G1 G5 (slice 316)', notes, [post(url(a, '1.0.0', APP)), post(url(b, '1.0.0', APP)), post(url(c, '1.0.0', APP2))],
         [jok(201, row), jok(200, row), conflict(full, prefix=prefix, sent=APP2, stored=APP, v='1.0.0')], [2, 1, 1], log, jdb([(full, '1.0.0', APP, prefix)], [(1, 3)], full.lower()))
TEXT_A = """GitHub spells the repository {full}. The release 1.0.0 has one app with no file prefix.
1: POST {a}: 201 in the group {g}: the spelling of GitHub (G1), then the derived prefix in lower case (N1, N2)
2: POST {b}, the same file: 200, the release of line 1. No GitHub read (G5)
3: POST {c}, another app: 409, and the text has the stored group. The kind decides the label, so the reads of the repository, the release (it now has the other app) and the bundle come first, in the stored spelling (N6)
db: one group and one leaf."""
for name, full, asked in (('gs18-app-other-case', JOY, ('acme/joy', 'ACME/JOY', 'acme/JOY')), ('gs19-app-roc-prefix-name', 'Acme/Roc-Joy', ('acme/roc-joy', 'ACME/ROC-JOY', 'acme/ROC-joy'))):
    app_ingest(name, full, asked, 'joy-', TEXT_A.format(full=full, a=asked[0], b=asked[1], c=asked[2], g=jgroup(full, 'joy-')))

# gs20, gs21: a publish of the app with one fact. The index has the old spelling acme/joy, the claim and GitHub have Acme/Joy.
def joy_publish(d):
    shutil.copy(f'{CASES}/publish/a314c1-publish-after-ingest/settings.json', mk(d) + '/settings.json')
    write(f'{d}/tokens.json', json.dumps({'pub': {'base': 'publish', 'claims': {'repository': JOY, 'repository_id': '500', 'repository_owner_id': '50'}}}, indent=1) + '\n')
    write(f'{d}/github/token.actions.githubusercontent.com/.well-known/jwks', open(f'{CASES}/publish/a314c1-publish-after-ingest/github/token.actions.githubusercontent.com/.well-known/jwks').read())
def mk(d): os.makedirs(d, exist_ok=True); return d
def fact(u): return {'method': 'POST', 'path': '/v1/releases', 'json': {'url': u, 'compat': [{'nightly': ROC, 'target': 'any', 'result': 'pass', 'error_digest': None}]}, 'now': NOW, 'token': 'pub'}
FACTS = '@ SELECT log_index, source, result FROM compat ORDER BY log_index\n'
OJ = 'acme/joy'
group_get = {'method': 'GET', 'path': '/v1/releases?group=github.com%2Facme%2Fjoy%2Freleases%2Fdownload%2F%7Bv%7D%2Fjoy-', 'now': NOW + 1000}
only_app = lambda row: {'status': 200, 'json': {'releases': [], 'apps': [row]}, 'json_len': {'releases': 0, 'apps': 1}}
pair = [(OJ, '1.2.0', PKG, ''), (OJ, '1.2.0', APP, 'joy-')]

d = fresh('publish', 'gs20-app-facts-other-case')
joy_publish(d)
joy(d, {OJ, JOY, 'ACME/joy'}, OJ, {'1.2.0': [PKG, APP]})
row = lambda prov: jrow(2, OJ, '1.2.0', APP, 'joy-', provenance=prov)
case('publish', 'gs20-app-facts-other-case', f'{RULES_J} G2 G5 N9 R-PU15 R-PU16 R-RE13 R-AP69 (slice 316)',
     """The index has the package and the app of 1.2.0 under acme/joy (rows 1 and 2). Then the repository has the spelling Acme/Joy (the claim).
1, 2: POST the package and the app of acme/joy: 201, the plain group and the group joy-
3: GET the stored group joy-: the answer goes into the cache
4: publish ACME/joy, the app, with one fact: 200. The provenance oidc and the fact go to the row 2, with the stored group (G5)
5: GET the stored group joy- again: both provenance texts, so the drop of the cache used the stored group (R-AP69)
db: 2 groups, 2 leaves, the fact on the row 2.""",
     [post(url(OJ, '1.2.0', PKG)), post(url(OJ, '1.2.0', APP)), group_get, fact(url('ACME/joy', '1.2.0', APP)), {'wait_ms': 300}, group_get],
     [jok(201, jrow(1, OJ, '1.2.0', PKG)), jok(201, row(['ingest'])), only_app(row(['ingest'])), jok(200, row(['oidc', 'ingest'])), only_app(row(['oidc', 'ingest']))],
     [2, 2, '-', 2, '-'], joy_reads(OJ, OJ, '1.2.0', PKG, APP) + joy_reads(OJ, OJ, '1.2.0', APP, PKG) + [JWKS], jdb(pair, [(1, 3), (2, 0), (2, 3)], OJ) + FACTS + '2\t1\t0\n')

d = fresh('publish', 'gs21-app-new-row-other-case')
joy_publish(d)
joy(d, {OJ, JOY, 'ACME/joy'}, OJ, {'1.2.0': [PKG, APP]})
case('publish', 'gs21-app-new-row-other-case', f'{RULES_J} G2 N3 R-PU15 R-PU16 R-AP41 (slice 316)',
     """The index has the package of 1.2.0 under acme/joy (row 1). The claim has the new spelling Acme/Joy.
1: POST the package of acme/joy: 201
2: publish ACME/joy, the app, with one fact: 201 in the group joy- of acme/joy: the spelling of the index (G2), not of the claim and not of the URL. All reads have the stored spelling
db: one spelling, the fact and the provenance oidc on the row 2.""",
     [post(url(OJ, '1.2.0', PKG)), fact(url('ACME/joy', '1.2.0', APP))],
     [jok(201, jrow(1, OJ, '1.2.0', PKG)), jok(201, row(['oidc']))], [2, 2],
     joy_reads(OJ, OJ, '1.2.0', PKG, APP) + [JWKS] + joy_reads(OJ, OJ, '1.2.0', APP, PKG)[1:], jdb(pair, [(1, 3), (2, 0)], OJ) + FACTS + '2\t1\t0\n')

# gs22: the job of a release after a rename of the letter case: the app was replaced.
d = fresh('webhook', 'gs22-job-app-after-rename')
joy(d, {OJ, JOY}, JOY, {'1.0.0': [APP]})
for n in (OJ, JOY): swapped(d, n, '1.0.0', APP2, '.2' if n == OJ else '')
write(f'{d}/github/api.github.com/repos/{OJ}/%2F', joy_repo(OJ))
write(f'{d}/github/api.github.com/repos/{JOY}/releases/9001', json.dumps(release_json('1.0.0', [APP2])))
case('webhook', 'gs22-job-app-after-rename', f'{RULES_J} G2 N7 R-PU11 R-PU12 R-PU13 (slice 316)',
     """The app of 1.0.0 is indexed under acme/joy. Then the repository has the spelling Acme/Joy, and the file is replaced by another app.
1: POST acme/joy: 201 in the group joy-
2: the webhook job (GET /repositories/500 gives Acme/Joy): the row 1 becomes asset-replaced. The new app has the same label in the index and another hash: one warn line with the STORED group of acme/joy, no write, acked
db: one group and one leaf, no group of Acme/Joy.""",
     [post(url(OJ, '1.0.0', APP)), job('m1', 'release', 0)], [jok(201, jrow(1, OJ, '1.0.0', APP, 'joy-')), acked('m1')], [2, '-'],
     joy_reads(OJ, OJ, '1.0.0', APP) + ['GET https://api.github.com/repositories/500', f'GET https://api.github.com/repos/{JOY}/releases/9001', f'GET https://api.github.com/repos/{OJ}/releases/tags/1.0.0', f'GET {url(OJ, "1.0.0", APP2)}'],
     jdb([(OJ, '1.0.0', APP, 'joy-')], [(1, 3)], OJ) + '@ SELECT log_index, withdrawn FROM releases ORDER BY log_index\n1\tasset-replaced\n')
write(f'{d}/expect/logs.jsonl', jl([{'level': 'warn', 'msg': 'index label conflict', 'repository_id': 500, 'release_id': 9001, 'group': jgroup(OJ, 'joy-'), 'version': '1.0.0'}]))

# gs23: 2 runs of the reconcile after a rename of the letter case. The second name has `roc-`.
for name, old, new in (('gs23-reconcile-rename', OJ, JOY), ('gs24-reconcile-rename-roc-name', 'Acme/Roc-Joy', 'acme/roc-joy')):
    d = fresh('reconcile', name)
    joy(d, {old, new}, old, {'1.0.0': [PKG, APP]})
    write(f'{d}/github/api.github.com/repositories/500', joy_repo(new))
    for n in (old, new):  # the list of both spellings: the log shows which one is read
        p = f'{d}/github/api.github.com/repos/{n}/releases%3Fper_page=100'
        for nth, etag, want in (('', 'W/"e-joy"', None), ('.2', 'W/"e-joy2"', 'W/"e-joy"')):
            write(p + nth, json.dumps([release_json('1.0.0', [PKG, APP])]))
            write(f'{p}{nth}.meta.json', json.dumps({'headers': {'etag': etag, 'x-ratelimit-limit': '5000', 'x-ratelimit-remaining': '4900', 'x-ratelimit-reset': '1767229200', 'x-ratelimit-used': '100', 'x-ratelimit-resource': 'core'}, 'require': {'if-none-match': want}}))
    at = NOW + 3601000
    cron = lambda t: {'cron': '*/5 * * * *', 'time': t, 'now': t}
    quiet = {'status': 200, 'json': {'outcome': 'ok'}, 'queue_sent': []}
    rows = [(old, '1.0.0', PKG, ''), (old, '1.0.0', APP, 'joy-')]
    case('reconcile', name, 'G2 Q726 N7 N8 R-PU21 R-PU23 R-PU24 R-TP18 (slice 316)',
         f"""The index has the package and the app of 1.0.0 under {old}. Then the repository has the spelling {new}.
1, 2: POST the package and the app: 201
3: the first run of the reconcile reads the list (200): no message, no change of a row
4: one interval later, a list with another etag (200, the same release): the same
db: 2 groups and 2 leaves in the stored spelling, no row is withdrawn, one repository row (state 0, no successor).""",
         [post(url(old, '1.0.0', PKG)), post(url(old, '1.0.0', APP)), cron(at), cron(at + 3600001)],
         [jok(201, jrow(1, old, '1.0.0', PKG)), jok(201, jrow(2, old, '1.0.0', APP, 'joy-')), quiet, quiet], [2, 2, '-', '-'],
         joy_reads(old, old, '1.0.0', PKG, APP) + joy_reads(old, old, '1.0.0', APP, PKG) + ['GET https://api.github.com/repositories/500', f'GET https://api.github.com/repos/{new}/releases?per_page=100'] * 2,
         jdb(rows, [(1, 3), (2, 3)], old.lower()) + '@ SELECT log_index, withdrawn FROM releases ORDER BY log_index\n1\t\\N\n2\t\\N\n@ SELECT state, successor FROM repos\n0\t\\N\n')

# gs25: a yanked app in another case.
d = fresh('ingest', 'gs25-yanked-app-other-case')
joy(d, {JOY, 'acme/joy'}, JOY, {'1.0.0': [PKG, APP]})
row = jrow(2, JOY, '1.0.0', APP, 'joy-')
case('ingest', 'gs25-yanked-app-other-case', f'{RULES_J} G5 R-AP49 R-RE10 (slice 316)',
     """The index has the package and the app of 1.0.0 under Acme/Joy. The app (row 2) is yanked, the package is not.
3: POST acme/joy, the app: 200 with yanked true and the reason. The read of the reason finds the row of the derived label in the stored spelling (else 500, R-RE10). No GitHub read
4: POST acme/joy, the package: 200, not yanked, no reason""",
     [post(url(JOY, '1.0.0', PKG)), post(url(JOY, '1.0.0', APP)),
      {'sql': ['UPDATE releases SET yanked = 1 WHERE log_index = 2', "INSERT INTO yanks (release, seq, action, by, claims, reason, time) VALUES (2, 1, 0, 1, NULL, 'broken app', 1767225630001)"]},
      post(url(OJ, '1.0.0', APP)), post(url(OJ, '1.0.0', PKG))],
     [jok(201, jrow(1, JOY, '1.0.0', PKG)), jok(201, row), jok(200, {**row, 'yanked': True, 'yank_reason': 'broken app'}), jok(200, jrow(1, JOY, '1.0.0', PKG))], [2, 2, 1, 1],
     joy_reads(JOY, JOY, '1.0.0', PKG, APP) + joy_reads(JOY, JOY, '1.0.0', APP, PKG), jdb([(JOY, '1.0.0', PKG, ''), (JOY, '1.0.0', APP, 'joy-')], [(1, 3), (2, 3)], OJ))

# gs26: a new version of an app after a rename of the letter case, with both names.
for name, old, new in (('gs26-app-rename-new-version', OJ, JOY), ('gs27-app-rename-roc-name', 'Acme/Roc-Joy', 'acme/roc-joy')):
    d = fresh('ingest', name)
    joy(d, {old, new}, new, {'1.0.0': [APP], '1.1.0': [APP2]}, '.2')
    for n in (old, new): write(f'{d}/github/api.github.com/repos/{n}/%2F', joy_repo(old))
    case('ingest', name, f'{RULES_J} G2 R-AP41 (slice 316)',
         f"""1: POST {old} 1.0.0, an app with no file prefix: 201. Then the repository has the spelling {new}
2: POST {new} 1.1.0, another app: 201 in the group of line 1, {jgroup(old, 'joy-')} (G2). The reads have the stored spelling
db: one group with 2 leaves.""",
         [post(url(old, '1.0.0', APP)), post(url(new, '1.1.0', APP2))], [jok(201, jrow(1, old, '1.0.0', APP, 'joy-')), jok(201, jrow(2, old, '1.1.0', APP2, 'joy-'))], [2, 2],
         joy_reads(old, old, '1.0.0', APP) + joy_reads(old, old, '1.1.0', APP2), jdb([(old, '1.0.0', APP, 'joy-'), (old, '1.1.0', APP2, 'joy-')], [(1, 3), (2, 3)], old.lower()))
print('written')
