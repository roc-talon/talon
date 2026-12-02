"""Question 6: count zero-byte hashes and prefixed bundle names. Read-only GETs, one at a time, with a pause.
Usage: python3 -I q6.py REGISTRY_DUMP.json OUTDIR
Sources: (a) the registry releases (dump of GET /v1/releases?after=0), (b) the deps of each indexed artifact
(GET /v1/artifacts/<hash>), (c) all .tar.zst assets of all releases of each indexed repository (gh api, read-only).
The name rule is roc's (src/base/url.zig parseUrlPath): the hash is the trailing run of base58 characters of the stem."""
import json, re, subprocess, sys, time, urllib.request

A = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz'
dump, out = sys.argv[1], sys.argv[2]
deadline = time.time() + 550
MAX_REQ = 700
nreq = 0

def get(url):
    global nreq
    nreq += 1
    if nreq > MAX_REQ or time.time() > deadline:
        raise SystemExit('request or time limit')
    time.sleep(0.4)
    req = urllib.request.Request(url, headers={'User-Agent': 'generic-client'})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)

def classify(file_name):
    stem = file_name[:-8] if file_name.endswith('.tar.zst') else file_name
    m = re.search('[' + A + ']*$', stem)
    h, prefix = m.group(0), stem[:m.start()]
    n = 0
    for ch in h:
        n = n * 58 + A.index(ch)
    return {'prefix': prefix, 'hash': h, 'len': len(h), 'lead1': len(h) - len(h.lstrip('1')),
            'fits': n < 2 ** 256, 'zero_bytes': (32 - (n.bit_length() + 7) // 8) if n < 2 ** 256 else None}

rels = json.load(open(dump))['releases']
rows = []
for r in rels:
    rows.append(('registry-release', r['repo'] + ' ' + r['tag'], r['url'].rsplit('/', 1)[1]))
for h in sorted({r['hash'] for r in rels}):
    a = get('https://registry.roc-talon.org/v1/artifacts/' + h)
    for d in a['artifact']['deps']:
        rows.append(('registry-dep', h + ' ' + d['alias'], d['url'].rsplit('/', 1)[1]))
for repo in sorted({r['repo'] for r in rels}):
    nreq += 1
    if nreq > MAX_REQ or time.time() > deadline:
        raise SystemExit('request or time limit')
    time.sleep(0.4)
    p = subprocess.run(['gh', 'api', '--paginate', f'repos/{repo}/releases?per_page=100', '--jq',
                        '.[] | . as $r | .assets[] | [$r.tag_name, ($r.prerelease|tostring), ($r.draft|tostring), .name] | @tsv'],
                       capture_output=True, text=True, timeout=120)
    for line in p.stdout.splitlines():
        tag, pre, draft, name = line.split('\t')
        if name.endswith('.tar.zst'):
            rows.append(('github-asset', f'{repo} {tag}' + (' pre' if pre == 'true' else '') + (' draft' if draft == 'true' else ''), name))
with open(out + '/q6-rows.tsv', 'w') as f:
    for src, where, name in rows:
        c = classify(name)
        f.write('\t'.join([src, where, name, c['prefix'], str(c['len']), str(c['lead1']), str(c['zero_bytes'])]) + '\n')
print('requests', nreq, 'rows', len(rows))
