# Writes site/tests/unit/RealRows.roc: a few real rows of the registry (.tmp/rel.json from GET /v1/releases, .tmp/site-data/art from GET /v1/artifacts/{hash}), cut down.
# Run once from the talon root: python3 -I site/tests/tools/gen_fixtures.py. Reads only local files.
import json, glob
d = json.load(open('.tmp/rel.json'))
arts = {}
for f in glob.glob('.tmp/site-data/art/*.json'):
    a = json.load(open(f)); a = a.get('artifact', a); arts[a['hash']] = a
# (repo, group tail after "download/", version)
want = [
 ('karakatiza666/roc-semver', '{v}/', ['0.1.0', '0.2.0', '0.2.1']),
 ('roc-lang/path', None, ['1.0.0', '2.0.0', '3.0.0', '3.0.0-rc1', '4.0.0']),
 ('lukewilliamboswell/roc-blueprint', 'ir-{v}/', ['0.2.0']),
 ('lukewilliamboswell/roc-blueprint', '{v}/', ['0.2.0', '0.14.1', '0.15.0']),
 ('lukewilliamboswell/roc-blueprint', 'core-{v}/', ['0.4.0']),
 ('lukewilliamboswell/roc-blueprint', '{v}/roc-blueprint-core-', ['0.14.1', '0.15.0']),
 ('lukewilliamboswell/roc-blueprint', '{v}/roc-blueprint-sbom-', ['0.14.1', '0.15.0']),
 ('lukewilliamboswell/roc-signals', '{v}/', ['0.10.1']),
 ('lukewilliamboswell/roc-signals', '{v}/engine-', ['0.10.0', '0.10.1']),
 ('lukewilliamboswell/roc-signals', '{v}/signals-', ['0.10.1']),
 ('lukewilliamboswell/roc-fuzz', '{v}/', ['0.5.0', '0.7.0']),
 ('lukewilliamboswell/roc-star', '{v}/', ['0.9.0', '0.10.0']),
 ('roc-lang/basic-cli', '{v}/', ['0.28.0', '0.28.1', '0.29.0']),
]
def q(s): return json.dumps(s)
rows = []; used = []
for repo, tail, vs in want:
    for r in d['releases']:
        if r['repo'] != repo or r['version'] not in vs: continue
        t = r['group'].split('/releases/download/')[1]
        if tail is None:
            # roc-lang/path: both URL forms
            pass
        elif t != tail: continue
        if r['hash'] not in used: used.append(r['hash'])
        gh = r['group']
        rows.append('\trow(%d, %s, %s, %s, %s, %s, %d, %s, %s)' % (r['log_index'], q(gh), q(r['series']), q(r['version']), q(r['hash']), q(r['repo']), r['published_at'], 'Ok(%s)' % q(r['withdrawn']) if r['withdrawn'] else 'Err(None)', q(r['url'])))
out = ['import records.Release', 'import records.Artifact', 'import records.Code', '',
 '## Real rows of the registry, cut down (tools/gen_fixtures.py). Generated: do not edit by hand.',
 'RealRows :: [].{', '',
 '\trow : U64, Str, Str, Str, Str, Str, U64, Try(Str, [None]), Str -> Release.Row',
 '\trow = |log_index, group, series, version, hash, repo, published_at, withdrawn, url| {',
 '\t\tlog_index,', '\t\thash,', '\t\tgroup,', '\t\tseries,', '\t\tversion,',
 '\t\turl,',
 '\t\ttag: Err(None),', '\t\tkind: Err(None),', '\t\troc_version: Err(None),', '\t\trepo: Ok(repo),', '\t\tpublished_at,', '\t\tyanked: Bool.False,',
 '\t\tyank_reason: Err(None),', '\t\twithdrawn,', '\t\tprovenance: ["poll"],', '\t}', '',
 '\tdep : Str, Str, Str, Str, Str, Bool -> Artifact.Dep',
 '\tdep = |alias, hash, group, version, url, is_platform| { alias, hash, group, series: Err(None), version: Ok(version), url, is_platform }', '',
 '\tart : Str, Code.Kind, List(Str), List(Str), U64, List(Artifact.Dep) -> Artifact.Row',
 '\tart = |hash, kind, exposed, target_names, size, deps| { hash, kind, exposed, platform_hash: Err(None), roc_pin: Err(None), size, deps, target_names }', '',
 '\treleases : List(Release.Row)', '\treleases = [']
out += [r + ',' for r in rows] + ['\t]', '', '\tartifacts : List(Artifact.Row)', '\tartifacts = [']
kmap = {'app': 'App', 'package': 'Package', 'platform': 'Platform'}
for h in used:
    a = arts.get(h)
    if not a: continue
    deps = ', '.join('dep(%s, %s, %s, %s, %s, %s)' % (q(x['alias']), q(x['hash']), q(x['group']), q(x['version'] or ''), q(x['url']), 'Bool.True' if x['is_platform'] else 'Bool.False') for x in a['deps'])
    out.append('\tart(%s, %s, [%s], [%s], %d, [%s]),' % (q(h), kmap[a['kind']], ', '.join(q(x) for x in a['exposed'][:4]), ', '.join(q(x) for x in a['target_names']), a['size'], deps))
out += ['\t]', '}', '']
open('site/tests/unit/RealRows.roc', 'w').write('\n'.join(out))
print(len(rows), 'rows')
