#!/usr/bin/env python3
"""Slice 314b: makes the L2 case dirs `tests/commands/cases/registry/k*` from the case registry/pc14-tool-prefixed (the template).
Not an mk-* generator of tests/tools: it is run once by the test agent, and the output is kept in the repo. The expected files of a RED case are derived by hand from the template
(the registry path of `tool install acme/qux/engine`): same calls, the names changed. The expected files of a GREEN case (today's flow) are baked by `UPDATE=1` and read by hand.
Usage: python3 -I research/slice-314b-gen/gen_l2.py <repo root>
"""
import os, re, shutil, sys, json

ROOT = sys.argv[1]
CASES = os.path.join(ROOT, 'tests/commands/cases')
TPL = os.path.join(CASES, 'registry/pc14-tool-prefixed')
E = 'AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU'   # engine app (src qux-2.0.0.src)
P = 'BS1t7F2NzCnftJYorVoADdyAoJcBpffWnLwdPWbWDZiy'   # bare platform / package
H = 'G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA'   # helper app
B = '7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y'   # bare app (src qux-1.0.0.src)
LIB = '2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp' # prefixed package `lib-`
PF = 'CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA'  # basic-cli platform (the app header names it)
MS = 1785585600000  # 2026-08-01T12:00:00Z
DAY = 86400000

def row(i, prefix, h, version, ms, kind):
    k = '' if kind is None else ',"kind":"%s"' % kind
    # The member order of the template: R-AP49 order of the Worker is not the order of this fake body (a reader does not care). `kind` is last.
    return ('{"log_index":%d,"hash":"%s","group":"github.com/acme/qux/releases/download/{v}/%s","series":"%s","version":"%s",'
            '"url":"https://github.com/acme/qux/releases/download/%s/%s%s.tar.zst","tag":"%s","roc_version":null,"repo":"acme/qux","published_at":%d,'
            '"yanked":false,"yank_reason":null,"withdrawn":null,"provenance":["ingest"]%s}') % (i, h, prefix, version.split('.')[0], version, version, prefix, h, version, ms, k)

def body(rows):
    return '{"releases":[' + ','.join(rows) + '],"checked":null,"repos":[]}'

def read(p):
    return open(p).read()

def write(p, s):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w').write(s)

def case(name, commands, rules, rows, src_extra=None, jobs_extra=(), area='registry'):
    d = os.path.join(CASES, area, name)
    if os.path.exists(d):
        shutil.rmtree(d)
    shutil.copytree(TPL, d)
    write(d + '/fx/commands', commands + '\n')
    write(d + '/rules', rules.strip() + '\n')
    b = body(rows)
    write(d + '/fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases', b)
    # the unbundle rules: the template has E (app) and PF (platform). More rules for the other hashes.
    jobs = read(d + '/fx/jobs').split('\n')
    rules_j = [l for l in jobs if l.startswith('unbundle')]
    head = jobs[0]
    out = [head]
    for h, src in jobs_extra:
        out.append('unbundle %s.tar.zst\t0\t-\t-\tdir:{cwd}/%s;copy:{cwd}/%s/main.roc={w}/fx/src/%s' % (h, h, h, src))
    out += rules_j + ['curl --fail\t0\t-\t-\tfile:{out}', '']
    write(d + '/fx/jobs', '\n'.join(out))
    for fn, text in (src_extra or {}).items():
        write(d + '/fx/src/' + fn, text)
    return d, b


def blocks(tree):
    parts = re.split(r'(?m)^(?=--- )', tree)
    return [x for x in parts if x]

def keep_blocks(tree, needles):
    return ''.join(b for b in blocks(tree) if any(n in b.split('\n')[0] for n in needles))

def replace_cache_body(tree, newbody):
    # the cached body of the registry answer is one `+{"releases"...` line (no trailing newline: the next line is `\ No newline at end of file`)
    return re.sub(r'(?m)^\+\{"releases".*$', lambda m: '+' + newbody, tree)

def calls_upto_registry(calls):
    lines = calls.split('\n')
    out = []
    for l in lines:
        out.append(l)
        if l.startswith('write_atomic') and '/index/registry/' in l:
            break
    return '\n'.join(out) + '\n'

T = {n: read(TPL + '/expect/' + n) for n in ('stdout', 'stderr', 'exit', 'calls.log', 'tree.diff')}
SRC_APP = read(TPL + '/fx/src/qux-2.0.0.src')
LINE = 'acme/qux: the app is acme/qux/engine\n'

# ---- k1: no bare app (a bare platform), one prefix with an app: the app of that prefix (K9) ----
d, b = case('k1-one-prefix', 'tool install acme/qux', """
Slice 314b (docs/slices/314b-tool-kind.md rule K9, Design Q723 (2), Q314-2). R-T10 R-SC3 R-AD35 R-AP1 R-ID3 R-X1 (template registry/pc14-tool-prefixed): `tln tool install acme/qux` with a registry.
The R-AP1 list has 2 rows of the release 2.0.0 and each has the member `kind`: the prefixed package `engine-<E>` (kind app) and the bare package `BS1t7...` (kind platform, no unbundle rule: a fetch of it fails the case).
The release has no bare app and one prefix with an app, so the flow goes on as if the user typed `acme/qux/engine`: the same calls and the same result as pc14, and one line on stderr first: `acme/qux: the app is acme/qux/engine` (proposal P2).
Red before 314b: today `pick` takes the bare form (the tie goes to the bare package) and the fetch of the platform bundle fails the case.
""", [row(1, 'engine-', E, '2.0.0', MS, 'app'), row(2, '', P, '2.0.0', MS, 'platform')])
write(d + '/expect/stdout', T['stdout'].replace('tool install acme/qux/engine', 'tool install acme/qux'))
write(d + '/expect/stderr', LINE + T['stderr'])
write(d + '/expect/calls.log', T['calls.log'])
write(d + '/expect/tree.diff', replace_cache_body(T['tree.diff'], b))

# ---- k2: no bare app, apps with 2 prefixes: exit code 2, the full names (K10) ----
d, b = case('k2-two-prefixes', 'tool install acme/qux', """
Slice 314b (rule K10, Design Q723 (2), Q314-2). R-T10 R-SC3 R-AD35 R-AP1 R-E1: `tln tool install acme/qux` with a registry. The list has the bare platform and 2 prefixed apps (`engine-<E>`, `helper-<H>`), all with the member `kind`.
No bare app and 2 prefixes with apps: exit code 2 (kind usage) with the full names, in byte order (proposal P3). The guard and R-AP1 only: no download, no build, no write (the cache of the read only).
Red before 314b: today the tie goes to the bare platform: its bundle is fetched and the failure is `has no release with an app bundle`.
""", [row(1, 'engine-', E, '2.0.0', MS, 'app'), row(2, 'helper-', H, '2.0.0', MS, 'app'), row(3, '', P, '2.0.0', MS, 'platform')])
write(d + '/expect/stdout', '== tool install acme/qux\nexit 2\n'.replace('\\n', '\n'))
write(d + '/expect/stderr', 'tln: error[usage]: acme/qux has apps with 2 names: acme/qux/engine, acme/qux/helper. Name one of them.\n')
write(d + '/expect/calls.log', calls_upto_registry(T['calls.log']))
write(d + '/expect/tree.diff', replace_cache_body(keep_blocks(T['tree.diff'], ['index/github/acme/qux/repo.json', 'index/registry']), b))

# ---- k3: the kinds are known and no row is an app: the text of today, no bundle download (K11) ----
d, b = case('k3-no-app-no-download', 'tool install acme/qux', """
Slice 314b (rule K11, Design Q723, section 3 row "No app"). R-T10 R-AP1 R-E1: `tln tool install acme/qux` with a registry. The list has a bare package and a prefixed package (`lib-<L>`), both with the kind `package`.
The kinds are known and no row is an app: the same text as today (`ToolInstall.no_candidate` with the newest tag 2.0.0), exit code 2, and NO download of a bundle (no `spawn_all`, no `unbundle`): the guard and R-AP1 only.
Today the flow fetches the bare bundle first (the case has its unbundle rule) and then gives the same text after a note line: red because of the download and the note (stderr, calls.log).
""", [row(1, '', P, '2.0.0', MS, 'package'), row(2, 'lib-', LIB, '2.0.0', MS, 'package')], jobs_extra=[(P, 'platform-basic-cli.src')])
write(d + '/expect/stdout', '== tool install acme/qux\nexit 2\n')
write(d + '/expect/stderr', 'tln: error[usage]: acme/qux has no release with an app bundle. tln does not build from source by itself. Run: tln tool install --git acme/qux@2.0.0\n')
write(d + '/expect/calls.log', calls_upto_registry(T['calls.log']))
write(d + '/expect/tree.diff', replace_cache_body(keep_blocks(T['tree.diff'], ['index/github/acme/qux/repo.json', 'index/registry']), b))

# ---- k4: a bare app always wins, also when an app with a prefix is newer (K8) ----
d, b = case('k4-bare-app-wins', 'tool install acme/qux', """
Slice 314b (rule K8, Design Q723, section 3 row "An app with no prefix"). R-T10 R-X1 R-AP1 R-DI6: `tln tool install acme/qux` with a registry. The list has a bare app (1.0.0, kind app, bundle `BARE`) and a NEWER prefixed app (`engine-<E>` 2.0.0, kind app).
The bare app always wins for the name `acme/qux`: `qux 1.0.0` is installed under the name `acme/qux` and no line is printed. Today `pick` takes the URL form of the newest release, so the prefixed app `engine` 2.0.0 is installed under the name `acme/qux`: red.
""", [row(1, '', B, '1.0.0', MS - DAY, 'app'), row(2, 'engine-', E, '2.0.0', MS, 'app')], src_extra={'qux-1.0.0.src': SRC_APP}, jobs_extra=[(B, 'qux-1.0.0.src')])
def tobare(t):
    t = t.replace('engine-' + E, B).replace(E, B).replace('releases/download/2.0.0', 'releases/download/1.0.0')
    t = t.replace('0123456789abcdef/engine', '0123456789abcdef/qux').replace('bin/engine', 'bin/qux').replace('building acme/qux/engine 2.0.0', 'building acme/qux 1.0.0').replace('acme/qux/engine', 'acme/qux').replace('engine 2.0.0', 'qux 1.0.0').replace('"engine"', '"qux"').replace('"version":"2.0.0"', '"version":"1.0.0"')
    return t
write(d + '/expect/stdout', tobare(T['stdout']).replace('tool install acme/qux/engine', 'tool install acme/qux'))
write(d + '/expect/stderr', tobare(T['stderr']))
write(d + '/expect/calls.log', tobare(T['calls.log']))
write(d + '/expect/tree.diff', replace_cache_body(tobare(T['tree.diff']), b))
tree = read(d + '/expect/tree.diff')
assert 'engine' not in re.sub(r'(?m)^\+\{"releases".*$', '', tree) and 'engine' not in read(d + '/expect/calls.log') and 'engine' not in read(d + '/expect/stderr'), 'k4: a name of engine is left'


# ---- the cases that are baked by UPDATE=1 (today's flow) or derived from a baked run: only the dir and the inputs are made here ----
# k5: kind not known (an older registry): the flow of today.
d, b = case('k5-kind-unknown-today', 'tool install acme/qux', """
Slice 314b (rule K12, Design Q723, section 5 "kind not known"). R-T10 R-AP44 R-AP1: `tln tool install acme/qux` with a registry that gives no member `kind` (an older or other registry). The rows are those of registry/pc14-tool-prefixed: the prefixed app `engine-<E>` and a bare PLATFORM with the same time.
The flow of today: the tie goes to the bare form, `tln` fetches its bundle, reads the header (a platform: not an app), and stops with `has no release with an app bundle` (exit code 2). This case is green before and after 314b (a guard for the old registry). The expected files were baked with UPDATE=1 on the code of master and read by hand.
""", [row(1, 'engine-', E, '2.0.0', MS, None), row(2, '', P, '2.0.0', MS, None)], jobs_extra=[(P, 'platform-basic-cli.src')])
# k6: the kind says app, the bundle is a platform: the kind is only a hint (K16).
d, b = case('k6-kind-hint-wrong', 'tool install acme/qux', """
Slice 314b (rule K16, Design Q723, section 5 "The kind is a hint to select with"). R-T10: `tln tool install acme/qux` with a registry whose row says `kind` app for the bare bundle `BS1t7...`, but the header of the bundle is `platform`.
The bare app wins the choice (K8), `tln` fetches the bundle, reads the header (R-T10), drops it (not an app) and stops with `has no release with an app bundle` (exit code 2). A wrong kind never makes a package run as a tool.
Green before and after 314b. The expected files were baked with UPDATE=1 on the code of master and read by hand.
""", [row(1, '', P, '2.0.0', MS, 'app')], jobs_extra=[(P, 'platform-basic-cli.src')])

# ---- the bake sources: today's flow with a TYPED prefixed name. They are made in `<root>/.tmp/l2bake` (CASES=...), baked with UPDATE=1, and the red cases k7 to k10 are derived from the baked files by `derive_l2.py` ----
BAKE = os.path.join(ROOT, '.tmp/l2bake')
def bake_case(area, name, src, edits):
    d = os.path.join(BAKE, area, name)
    if os.path.exists(d):
        shutil.rmtree(d)
    shutil.copytree(src, d)
    edits(d)
    return d

def rows_kind():
    return [row(1, 'engine-', E, '2.0.0', MS, 'app'), row(2, '', P, '2.0.0', MS, 'platform')]

def e_sel(d):
    write(d + '/fx/commands', 'tool install acme/qux/engine@2.0.0\n')
    write(d + '/fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases', body(rows_kind()))
def e_json(d):
    write(d + '/fx/commands', 'tool install acme/qux/engine --json\n')
    write(d + '/fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases', body(rows_kind()))
bake_case('registry', 'b-sel', TPL, e_sel)
bake_case('registry', 'b-json', TPL, e_json)


def e_kmiss(d):
    write(d + '/fx/commands', 'tool install acme/qux/engine@1.0.0\n')
    write(d + '/fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases', body([row(1, 'engine-', E, '2.0.0', MS, 'app'), row(2, '', P, '1.0.0', MS - DAY, 'platform')]))
def e_notapp(d):
    write(d + '/fx/commands', 'tool install acme/qux/engine\n')
    write(d + '/fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases', body(rows_kind()))
    j = read(d + '/fx/jobs').replace('copy:{cwd}/%s/main.roc={w}/fx/src/qux-2.0.0.src' % E, 'copy:{cwd}/%s/main.roc={w}/fx/src/platform-basic-cli.src' % E)
    write(d + '/fx/jobs', j)
bake_case('registry', 'b-kmiss', TPL, e_kmiss)
bake_case('registry', 'b-notapp', TPL, e_notapp)

# `tln add --tool` and the `[tools]` step read the GitHub list only (`ToolsStep` -> `ToolFlow.release_pages_for!`), so they have no kind: no case here (Question Q-K5 of the slice file).

# ---- k10 (direct, tool/): `direct` does not change (K17). Baked with UPDATE=1 on the code of master. ----
src = os.path.join(CASES, 'tool/pc11-tool-prefixed')
d = os.path.join(CASES, 'tool/k10-direct-unchanged')
if os.path.exists(d):
    shutil.rmtree(d)
shutil.copytree(src, d)
write(d + '/fx/commands', 'tool install acme/qux\n')
write(d + '/rules', """
Slice 314b (rule K17, Design Q723, section 5 "direct mode: no change"). R-DI4 R-DI6 R-DI7 R-T10 R-T28 (template tool/pc11-tool-prefixed): `tln tool install acme/qux` with `TALON_REGISTRY=direct`.
The GitHub list of acme/qux has one release 2.0.0 with one package asset, `engine-<E>.tar.zst` (an app). The list has no kind, so `direct` does not choose by kind: the candidate is the one prefixed asset, and `tln` installs it under the name the user typed (`installed qux 2.0.0 (acme/qux)`), as today. No line `the app is ...`.
Green before and after 314b: the expected files were baked with UPDATE=1 on the code of master and read by hand.
""".strip() + '\n')

# ---- k13 (ptool/): a guard for Q-K2: `add --tool owner/repo` reads the GitHub list only, also when a registry is set. Baked with UPDATE=1 on the code of master. ----
PT = os.path.join(CASES, 'ptool/pt1-add')
d = os.path.join(CASES, 'ptool/k13-add-tool-github-only')
if os.path.exists(d):
    shutil.rmtree(d)
shutil.copytree(PT, d)
write(d + '/fx/commands', 'add --tool acme/qux --file p1/main.roc\n')
shutil.rmtree(d + '/fx/http')
write(d + '/fx/http/api.github.com/repos/acme/qux/releases%3Fper_page=100', read(os.path.join(CASES, 'tool/pc11-tool-prefixed/fx/http/api.github.com/repos/acme/qux/releases%3Fper_page=100')))
shutil.copy(TPL + '/fx/src/qux-2.0.0.src', d + '/fx/src/qux-2.0.0.src')
write(d + '/given/home/.config/talon/config.toml', 'registry = "http://127.0.0.1:9"\ndefault-roc = "nightly-2026-10-14-38a3029"\n')
j = [l for l in read(d + '/fx/jobs').split('\n') if not l.startswith('unbundle') or PF in l]
j.insert(2, 'unbundle %s.tar.zst\t0\t-\t-\tdir:{cwd}/%s;copy:{cwd}/%s/main.roc={w}/fx/src/qux-2.0.0.src' % (E, E, E))
write(d + '/fx/jobs', '\n'.join(j))
write(d + '/fx/probes', '0\t../fixtures/check/out/build-pass.stdout\t-\tfile:{out}\n')
write(d + '/rules', """
Slice 314b (Design Q723, answer Q-K2, Q-K3). R-PT1 R-PT4 R-DI4: `tln add --tool acme/qux` with a registry in `config.toml`. `add --tool` reads the GitHub list only (`ToolsStep` -> `release_pages_for!`): the calls have no request to the registry (the case has no registry route, so one would fail it). The list has one asset, `engine-<E>.tar.zst`.
A guard (green before and after 314b): this slice does not change `add --tool`, the `[tools]` step or `tool update`. The expected files were baked with UPDATE=1 on the code of master and read by hand.
""".strip() + '\n')
