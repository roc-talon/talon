#!/usr/bin/env python3
"""Slice 319: the W2 cases rc1 to rc7 (docs/slices/319-closure-spelling.md section 7).
Usage: research/slice-319/gen_w2.py   (writes worker/tests/cases/closure/rc*/)
The expected answers are made here from the rules RC1 to RC7 and the rows of WORLD, not read from a run. Each 200 line has the exact body text."""
import datetime, hashlib, json, os, shutil

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
CASES = os.path.join(ROOT, 'worker/tests/cases/closure')
B58 = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz'
NOW, CHECKED = 1767225600000, 1767222000000   # the default clock of the runner, and one hour before it
TAG = 'nightly-2026-01-01-0000001'
NIGHTLY = (datetime.date(2026, 1, 1) - datetime.date(1970, 1, 1)).days * (1 << 28) + 1   # R-IK4

def digest(label): return hashlib.sha256(label.encode()).digest()
def b58(b):
    n, s = int.from_bytes(b, 'big'), ''
    while n: n, r = divmod(n, 58); s = B58[r] + s
    return s
def name_id(kind, raw): return int.from_bytes(hashlib.sha256(bytes([kind]) + raw).digest()[:8], 'big', signed=True)   # R-IK2
def version_col(v):   # R-IK5, an exact X.Y.Z
    a, b, c = map(int, v.split('.'))
    return ((a << 48) | (b << 32) | (c << 16) | 0xFFFF) - (1 << 63)
def series(v):
    a, b, _ = v.split('.')
    return a if a != '0' else f'0.{b}'
def form(name, rest='{v}/', host='github.com'): return f'{host}/{name}/releases/download/{rest}'

# (label, name, rest of the group, version, more). The log index is the place in the list, from 1. `bare`: the url has no file prefix (a derived app, N9). `host`: another host, with no repository.
WORLD = [
    ('json-100', 'Acme/Json', '{v}/', '1.0.0', {'yanked': 'parse bug'}),
    ('json-110', 'Acme/Json', '{v}/', '1.1.0', {'dep': 'lib-100'}),
    ('json-200', 'Acme/Json', '{v}/', '2.0.0', {}),
    ('json-v150', 'Acme/Json', 'v{v}/', '1.5.0', {}),
    ('json-engine', 'Acme/Json', '{v}/Engine-', '1.6.0', {}),
    ('json-app', 'Acme/Json', '{v}/json-', '1.7.0', {'bare': True, 'kind': 'app'}),
    ('evil-json', 'Evil/Json', '{v}/', '9.0.0', {}),
    ('jsonx', 'Acme/Jsonx', '{v}/', '9.1.0', {}),
    ('lib-100', 'old/lib', '{v}/', '1.0.0', {}),
    ('two-a', 'Two/Dup', '{v}/', '1.0.0', {}),
    ('two-b', 'two/dup', '{v}/', '1.1.0', {}),
    ('two-c', 'two/dup', '{v}/', '1.2.0', {}),
    ('deep', 'Deep/Json', 'x/releases/download/{v}/', '9.4.0', {}),
    ('hosted', 'Acme/Json', '{v}/', '9.3.0', {'host': 'example.com'}),
]
KINDS = ['app', 'package', 'platform']
H = {w[0]: b58(digest(w[0])) for w in WORLD}

def row(i):
    label, name, rest, v, m = WORLD[i]
    host, tag = m.get('host', 'github.com'), rest.rsplit('/', 1)[0].replace('{v}', v)
    pre = '' if m.get('bare') else rest.rsplit('/', 1)[1]
    return {'label': label, 'form': form(name, rest, host), 'v': v, 'tag': tag, 'url': f'https://{host}/{name}/releases/download/{tag}/{pre}{H[label]}.tar.zst',
            'repo': None if 'host' in m else name.lower(), 'kind': m.get('kind', 'package'), 'm': m, 'idx': i + 1}
ROWS = [row(i) for i in range(len(WORLD))]
BY = {r['label']: r for r in ROWS}

def q(s): return 'NULL' if s is None else "'" + s.replace("'", "''") + "'"
def seed():
    out, names, repos = ['-- Made by research/slice-319/gen_w2.py (slice 319). Do not edit by hand.'], {}, {}
    for r in ROWS:
        art, f = name_id(1, digest(r['label'])), name_id(2, r['form'].encode())
        names[art] = f"({art}, 1, X'{digest(r['label']).hex()}')"
        names[f] = f"({f}, 2, {q(r['form'])})"
        rid = 'NULL'
        if r['repo']:
            rid = name_id(3, r['repo'].encode())
            names[rid], repos[rid] = f"({rid}, 3, {q(r['repo'])})", r['repo']
        out += [f"INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES ({art}, {KINDS.index(r['kind'])}, '[]', NULL, NULL, {100 + r['idx']});",
                f"INSERT INTO log (idx, grp, version, hash, time) VALUES ({r['idx']}, {q(r['form'])}, '{r['v']}', '{H[r['label']]}', 1767000000000);",
                f"INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES ({r['idx']}, {f}, {version_col(r['v'])}, '', {art}, {rid}, {q(r['url'])}, '{r['tag']}', NULL, {1760000000000 + r['idx']}, {int('yanked' in r['m'])}, NULL, NULL);",
                f"INSERT INTO provenance (release, via, claims, time) VALUES ({r['idx']}, 3, NULL, 1767000000000);"]
        if 'yanked' in r['m']: out.append(f"INSERT INTO yanks (release, seq, action, by, claims, reason, time) VALUES ({r['idx']}, 1, 0, 1, NULL, {q(r['m']['yanked'])}, 1767000000000);")
        if 'dep' in r['m']:
            d = BY[r['m']['dep']]
            out.append(f"INSERT INTO deps (artifact, alias, dep, form, version, version_text, url, platform) VALUES ({art}, 'lib', {name_id(1, digest(d['label']))}, {name_id(2, d['form'].encode())}, {version_col(d['v'])}, '', {q(d['url'])}, 0);")
    for n, (rid, _) in enumerate(repos.items()):
        out += [f"INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES ({rid}, {500 + n}, {900 + n}, 0, NULL, 1000, 1000);",
                f"INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES ({rid}, NULL, {CHECKED}, {NOW + 3600000}, 0, 0);"]
    a = name_id(1, digest('json-110'))
    t = len(WORLD) + 1
    out += [f"INSERT INTO log (idx, grp, version, hash, time) VALUES ({t}, 'roc-lang/nightlies:linux_x86_64', '{TAG}', 'sha256:{"ab" * 32}', 1767000000000);",
            f"INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES ({NIGHTLY}, 'linux_x86_64', '{TAG}', 'a', '{"ab" * 32}', 1, 1, {t});",
            f"INSERT INTO compat (artifact, nightly, target, source, result, error_digest, time, log_index) VALUES ({a}, {NIGHTLY}, 0, 0, 0, NULL, 1, NULL);",
            f"INSERT INTO compat_hints (artifact, nightly, target, talon_version, pass_count, fail_count, crash_count, first_time, last_time) VALUES ({a}, {NIGHTLY}, 0, 1, 3, 1, 0, 1, 1);"]
    out.insert(1, 'INSERT INTO names (id, kind, value) VALUES\n  ' + ',\n  '.join(names.values()) + ';')
    return '\n'.join(out) + '\n'

def release(label):
    r = BY[label]
    return {'log_index': r['idx'], 'provenance': ['ingest'], 'hash': H[label], 'group': r['form'], 'series': series(r['v']), 'version': r['v'], 'url': r['url'], 'tag': r['tag'],
            'roc_version': None, 'repo': r['repo'], 'published_at': 1760000000000 + r['idx'], 'yanked': 'yanked' in r['m'], 'yank_reason': r['m'].get('yanked'), 'withdrawn': None}
def artifact(label):
    r, deps = BY[label], []
    if 'dep' in r['m']:
        d = BY[r['m']['dep']]
        deps = [{'alias': 'lib', 'group': d['form'], 'hash': H[d['label']], 'is_platform': False, 'series': series(d['v']), 'url': d['url'], 'version': d['v']}]
    return {'hash': H[label], 'kind': r['kind'], 'exposed': [], 'platform_hash': None, 'roc_pin': None, 'size': 100 + r['idx'], 'deps': deps, 'target_names': []}

def answer(found, releases=None, apps=(), checked=(), unknown=()):
    """`found`: the labels of the closure (the candidates, the hashes and their deps). `releases`: the labels that the filter keeps (default: all of `found` that are no derived app)."""
    derived = [l for l in found if BY[l]['m'].get('bare')]
    if releases is None: releases = [l for l in found if l not in derived]
    idx = lambda l: BY[l]['idx']
    a = {'artifacts': [artifact(l) for l in sorted(found, key=digest)], 'releases': [release(l) for l in sorted(releases, key=idx)]}
    if apps: a['apps'] = [release(l) for l in sorted(apps, key=idx)]
    fact = 'json-110' in found
    a |= {'epochs': [], 'runs': [{'hash': H['json-110'], 'target': 'any', 'source': 'bot', 'result': 'pass', 'error_digest': None, 'from': TAG, 'to': TAG}] if fact else [], 'nearest': [],
          'hints': [{'hash': H['json-110'], 'nightly': TAG, 'target': 'any', 'pass_count': 3, 'fail_count': 1, 'crash_count': 0}] if fact else [],
          'log_size': len(WORLD) + 1, 'unknown': list(unknown), 'checked': [{'name': n, 'checked_at': CHECKED, 'stale': False} for n in sorted(checked)],
          'repos': [{'name': n, 'state': 'active', 'successor': None, 'state_at': 1000, 'owner_changed': None} for n in sorted({BY[l]['repo'] for l in found if BY[l]['repo']})]}
    return a

def ask(*groups, hashes=()):
    return {'groups': [{'group': g} if isinstance(g, str) else {'group': g[0], **g[1]} for g in groups], 'hashes': list(hashes)}

def case(name, rules, notes, lines, with_seed=True):
    """lines: (note, body, answer or a whole expected line, D1 calls)."""
    d = f'{CASES}/{name}'
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(f'{d}/expect')
    js = lambda x: json.dumps(x, separators=(',', ':'), ensure_ascii=False)
    def expected(a): return a if 'status' in a else {'status': 200, 'headers': {'content-type': 'application/json', 'cache-control': 'no-store'}, 'body': json.dumps(a, separators=(',', ':'), ensure_ascii=False, sort_keys=True)}
    def put(f, text):
        with open(f'{d}/{f}', 'w') as out: out.write(text)
    put('rules', rules + '\n')
    put('notes.txt', notes + '\n' + ''.join(f'{i}: {l[0]}\n' for i, l in enumerate(lines, 1)))
    if with_seed: put('seed.sql', seed())
    put('requests.jsonl', ''.join(js({'method': 'POST', 'path': '/v1/closure', 'json': l[1]}) + '\n' for l in lines))
    put('expect/responses.jsonl', ''.join(js(expected(l[2])) + '\n' for l in lines))
    put('expect/d1-calls', ''.join(f'{l[3] if len(l) > 3 else 1}\n' for l in lines))

MAIN = ['json-100', 'json-110', 'json-200']
full = answer(MAIN + ['lib-100'], checked=['acme/json'])
UNKNOWN = b58(digest('not indexed'))
held = answer(MAIN + ['lib-100'], checked=['acme/json'], unknown=[UNKNOWN])

case('rc1-other-case-same-answer', 'RC1 RC2 RC6 Q726 R-AP16 R-AP17 R-AP41 R-AP56 (slice 319)',
     'The index has Acme/Json and old/lib. Each body is exact: the answer to another spelling has the same bytes as the answer to the stored one (RC2). One D1 call for each request (RC6).', [
    ('the stored spelling (guard: the answer of today)', ask(form('Acme/Json')), full),
    ('acme/json', ask(form('acme/json')), full),
    ('ACME/JSON', ask(form('ACME/JSON')), full),
    ('aCME/json, the hash of json 1.0.0 and a hash that is not indexed: unknown has only that hash', ask(form('aCME/json'), hashes=[H['json-100'], UNKNOWN]), held),
    ('the same hashes with the stored spelling (guard)', ask(form('Acme/Json'), hashes=[H['json-100'], UNKNOWN]), held),
    ('the index has lower case, the request has Old/Lib', ask(form('Old/Lib')), answer(['lib-100'], checked=['old/lib'])),
    ('two repositories in another case, and one group that is not indexed', ask(form('acme/JSON'), form('none/none'), form('OLD/LIB')), answer(MAIN + ['lib-100'], checked=['acme/json', 'old/lib'])),
])

f, lo = form('Acme/Json'), form('acme/json')
case('rc2-filters', 'RC2 RC3 Q726 R-AP16 R-AP63 R-AP64 R-AP41 (slice 319)',
     'The filter of series and range works on the stored group. Two spellings of one group in one request are two asks: a release stays when it fits the filters of one of them (RC3). The bounds of a range with <2.0.0 have the key of 2.0.0 too (R-AP16): its artifact is in the answer, its release is not.', [
    ('acme/json, series 1', ask((lo, {'series': '1'})), answer(['json-100', 'json-110', 'lib-100'], checked=['acme/json'])),
    ('acme/json, range >=1.1.0, <2.0.0', ask((lo, {'range': '>=1.1.0, <2.0.0'})), answer(['json-110', 'json-200', 'lib-100'], releases=['json-110', 'lib-100'], checked=['acme/json'])),
    ('acme/json, a range that no release fits: checked has the repository (R-AP64)', ask((lo, {'range': '^7.0.0'})), answer([], checked=['acme/json'])),
    ('acme/json, series 2, and the hash of 1.0.0: the hash stays (R-AP63)', ask((lo, {'series': '2'}), hashes=[H['json-100']]), answer(['json-100', 'json-200'], checked=['acme/json'])),
    ('Acme/Json series 1 and acme/json series 2: the releases of both', ask((f, {'series': '1'}), (lo, {'series': '2'})), answer(MAIN + ['lib-100'], checked=['acme/json'])),
    ('acme/json series 1 and ACME/JSON series 2: the releases of both, each one time', ask((lo, {'series': '1'}), (form('ACME/JSON'), {'series': '2'})), answer(MAIN + ['lib-100'], checked=['acme/json'])),
    ('one text two times, with series 1 and the range ^1.1.0: a release fits both (guard: as today)', ask((f, {'series': '1'}), (f, {'range': '^1.1.0'})), answer(MAIN + ['lib-100'], releases=['json-110', 'lib-100'], checked=['acme/json'])),
    ('the same with acme/json', ask((lo, {'series': '1'}), (lo, {'range': '^1.1.0'})), answer(MAIN + ['lib-100'], releases=['json-110', 'lib-100'], checked=['acme/json'])),
])

nothing = answer([])
case('rc3-refuses-other-groups', 'RC4 R-AP15 R-AP56 (slice 319, guard)',
     'Security: only the ASCII letter case of owner/repo can differ. Each request gets nothing. Green before the slice.', [
    (n, ask(g), nothing) for n, g in [
        ('another owner', form('evi1/json')), ('another repository', form('acme/jso')), ('a longer repository', form('acme/jsonxx')), ('owner and repository swapped', form('json/acme')),
        ('the tag form V{v} (the index has v{v})', form('acme/json', 'V{v}/')), ('the prefix engine- (the index has Engine-)', form('acme/json', '{v}/engine-')),
        ('a longer prefix', form('acme/json', '{v}/Engine-x-')), ('a tail of a stored prefix', form('acme/json', '{v}/ngine-')),
        ('a tag form with slashes (the index has Deep/Json with the tag form x/releases/download/{v}): the text after owner/repo is compared, not only the end', form('deep/json')),
        ('the path in upper case', 'github.com/acme/json/RELEASES/download/{v}/'), ('the host GitHub.com', form('Acme/Json', host='GitHub.com')),
        ('the host www.github.com', form('acme/json', host='www.github.com')), ('another host keeps its case (the index has example.com/Acme/Json)', form('acme/json', host='example.com')),
        ('LIKE and GLOB signs are text', form('acme/js%n')), ('LIKE and GLOB signs are text', form('ac_e/json')), ('LIKE and GLOB signs are text', form('acme/*')),
        ('letters that are not ASCII: the Kelvin sign and the long s', form('acme/j\u017fon')), ('a quote in the group', form("acme/json' OR '1'='1")),
        ('a quote and a JSON member in the group', form('acme/json', '{v}/","tail":"/releases/download/{v}/')), ('no repository', 'github.com/acme'), ('no path', 'github.com/acme/json'), ('empty', '')]])

case('rc4-other-parts-exact', 'RC4 RC5 Q724 Q726 R-AP15 R-AP17 (slice 319)',
     'The tag form and the file prefix select one group of the repository. A derived app (Design Q724) is never in releases, and in apps only when the request has its hash (RC5).', [
    ('acme/json with the tag form v{v}', ask(form('acme/json', 'v{v}/')), answer(['json-v150'], checked=['acme/json'])),
    ('acme/json with the prefix Engine-', ask(form('acme/json', '{v}/Engine-')), answer(['json-engine'], checked=['acme/json'])),
    ('the group of the derived app, in the stored spelling (guard)', ask(form('Acme/Json', '{v}/json-')), answer(['json-app'], checked=['acme/json'])),
    ('the group of the derived app in another case: the artifact, no release, no apps', ask(form('acme/json', '{v}/json-')), answer(['json-app'], checked=['acme/json'])),
    ('the same with the hash of the app: apps has it', ask(form('acme/json', '{v}/json-'), hashes=[H['json-app']]), answer(['json-app'], apps=['json-app'], checked=['acme/json'])),
    ('the plain group in another case: the app is in no list', ask(lo), full),
])

case('rc5-two-stored-spellings', 'RC1 RC6 Q726 (slice 319)',
     'An index with two spellings of one repository (made before slice 316; the live index has none). An exact text gets only its own group, as today. Another text gets the group of the oldest release.', [
    ('Two/Dup: its release (guard)', ask(form('Two/Dup')), answer(['two-a'], checked=['two/dup'])),
    ('two/dup: its releases (guard)', ask(form('two/dup')), answer(['two-b', 'two-c'], checked=['two/dup'])),
    ('TWO/DUP: the group with the smallest log index', ask(form('TWO/DUP')), answer(['two-a'], checked=['two/dup'])),
    ('both stored spellings (guard)', ask(form('Two/Dup'), form('two/dup')), answer(['two-a', 'two-b', 'two-c'], checked=['two/dup'])),
])

def spelled(n):  # n different spellings of acme/json: the bits of n choose the upper-case letters
    s, k, out = 'acmejson', n, ''
    for c in s: out += c.upper() if k & 1 else c; k >>= 1
    return form(f'{out[:4]}/{out[4:]}')
ok = [spelled(n) for n in range(256) if n != 17] + [form(f'own{n}/none{n}') for n in range(45)]   # 17 is the stored spelling
case('rc6-limits', 'RC2 RC6 R-AP41 R-AP46 (slice 319)',
     'The limit of 300 groups counts the groups of the request. 255 other spellings of one group and 45 groups that are not indexed: one answer, each release one time, one D1 call.', [
    ('300 groups', ask(*ok), full),
    ('301 groups: 413 with no D1 call', ask(*ok, form('own99/none99')), {'status': 413, 'problem': {'type': '/errors/too-large', 'field': 'groups', 'limit': 300}}, 0),
])

# rc7 has its own rows: the column `repo` of one release is another name than its group. No way in writes such a row (slice file 3.3). The functions above read WORLD, ROWS and BY, so the other cases keep their seed.
WORLD = [('new-lib', 'Old/Lib', '{v}/', '1.0.0', {}), ('old-lib', 'Old/Lib', '{v}/', '1.1.0', {}), ('json-110', 'Acme/Json', '{v}/', '1.1.0', {})]   # json-110: seed() has its compat row
H = {w[0]: b58(digest(w[0])) for w in WORLD}
ROWS = [row(i) for i in range(len(WORLD))]
ROWS[0]['repo'] = 'new/lib'
BY = {r['label']: r for r in ROWS}
both = answer(['new-lib', 'old-lib'], checked=['new/lib', 'old/lib'])
case('rc7-form-of-another-name', 'RC1 RC4 R-AP15 (slice 319, guard)',
     'Release 1.0.0 has the group github.com/Old/Lib and the repository column new/lib. The group decides, not the column: a request for new/lib gets nothing (RC4). Release 1.1.0 of the same group has the column old/lib.', [
    ('new/lib: nothing', ask(form('new/lib')), answer([])),
    ('NEW/LIB: nothing', ask(form('NEW/LIB')), answer([])),
    ('OLD/lib: the group Old/Lib, so both releases (RC1)', ask(form('OLD/lib')), both),
    ('Old/Lib: the same bytes, as before the slice (guard)', ask(form('Old/Lib')), both),
])
