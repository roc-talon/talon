#!/usr/bin/env python3
# The L2 cases of slice 313b (docs/slices/313-app-beside-platform.md section 9.3, J18 to J20): `tln publish` of a release with 2 bundles of one prefix.
#   python3 tests/tools/mk-a313-publish.py     writes tests/commands/cases/publish/a313-*/ (only these dirs) from the case pu2-no-facts and the fetch calls of add/pf1-named-prefixed
# The calls.log is the order of section 9.3 of the slice file: after the release read and before the facts and the token, one `Gather.get!` for each bundle, in asset order, one after the other.
import os, shutil, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'commands', 'cases', 'publish')
pu2 = os.path.join(root, 'pu2-no-facts')
TAG = '0.35.0'
H = {'plat': 'AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU', 'app': 'G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA', 'pkg1': 'AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU', 'pkg2': 'G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA'}
HEADERS = {
    'app': 'app [main!] {}\n\nmain! = |_args| Ok({})\n',
    'plat': 'platform ""\n\trequires {}\n\texposes []\n\tpackages {}\n\tprovides {}\n',
    'pkg1': 'package [Zeta] {}\n',
    'pkg2': 'package [Alpha] {}\n',
}
URL = lambda h: f'https://github.com/acme/joy/releases/download/{TAG}/{h}.tar.zst'
PK = '$HOME/.cache/roc/packages'
GROUP = 'github.com%2Facme%2Fjoy%2Freleases%2Fdownload%2F%7Bv%7D%2F'

def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)

def fetch(kind, first):
    h = H[kind]
    tmp = f'{PK}/{h}.0123456789abcdef.tmp'
    out = ['random', f'list_dirs {PK}', 'programs curl wget', f'make_dirs {tmp}', 'spawn_all limit=8',
           f'  job - curl --fail --location --silent --show-error --proto =https,http --proto-redir =https --retry 2 --connect-timeout 30 --output {tmp}/{h}.tar.zst {URL(h)}',
           'list_dirs $HOME/.cache/roc/toolchains', 'path_roc', 'read_files $HOME/.cache/roc/talon/path-roc.json']
    if first:
        out += ['spawn_all limit=1', '  job - /fake/bin/roc version', 'write_atomic $HOME/.cache/roc/talon/path-roc.json']
    out += ['spawn_all limit=8', f'  job {tmp} /fake/bin/roc unbundle {h}.tar.zst', f'rename {tmp}/{h} {PK}/{h}', f'delete {tmp}', f'read_files {PK}/{h}/main.roc']
    return out

def case(name, rules, order, kinds, ok):
    d = os.path.join(root, name)
    shutil.rmtree(d, ignore_errors=True)
    w(os.path.join(d, 'rules'), rules + '\n')
    w(os.path.join(d, 'entry'), 'commands\n')
    w(os.path.join(d, 'fx', 'commands'), 'publish\n')
    shutil.copytree(os.path.join(pu2, 'given'), os.path.join(d, 'given'))
    env = open(os.path.join(pu2, 'fx', 'env')).read().replace('acme/json', 'acme/joy').replace('refs/tags/2.1.0', f'refs/tags/{TAG}')
    w(os.path.join(d, 'fx', 'env'), env)
    w(os.path.join(d, 'fx', 'programs'), 'roc\ncurl\n')
    w(os.path.join(d, 'fx', 'path-roc'), '# slice 022b: a tln of 5000 bytes and a roc of 1000 bytes. The sizes differ, so no file is hashed.\nexe /fake/bin/tln 5000 1700000000\nfile /fake/bin/roc 1000 1700000000\n')
    w(os.path.join(d, 'fx', 'gitdirs'), '.\n')
    jobs = ['# R-FE2 R-FE3: each bundle is downloaded to <hash>.tar.zst and unpacked by roc unbundle; the header file is the one of fx/pkgs.',
            'version\t0\tRoc compiler version nightly-2026-10-14-38a3029\t-\t-']
    for k in order:
        h = H[k]
        w(os.path.join(d, 'fx', 'pkgs', f'{k}.roc'), HEADERS[k])
        jobs.append(f'unbundle {h}.tar.zst\t0\t-\t-\tdir:{{cwd}}/{h};copy:{{cwd}}/{h}/main.roc={{w}}/fx/pkgs/{k}.roc')
        jobs.append(f'{h}.0123456789abcdef.tmp/{h}.tar.zst\t0\t-\t-\tfile:{{out}}')
    w(os.path.join(d, 'fx', 'jobs'), '\n'.join(jobs) + '\n')
    # the GitHub release
    assets = ','.join(f'{{"name":"{H[k]}.tar.zst","size":1234,"browser_download_url":"{URL(H[k])}"}}' for k in order)
    gh = os.path.join(d, 'fx', 'http', 'api.github.com', 'repos', 'acme', 'joy', 'releases', 'tags', TAG)
    w(gh, f'{{"tag_name":"{TAG}","draft":false,"prerelease":false,"published_at":"2026-10-14T10:00:00Z","assets":[{assets}]}}')
    shutil.copy(os.path.join(pu2, 'fx', 'http', 'api.github.com', 'repos', 'acme', 'json', 'releases', 'tags', '2.1.0.meta'), gh + '.meta')
    calls = ['args', 'env_all', 'env_all', 'read_files $HOME/.config/talon/config.toml', f'http_get https://api.github.com/repos/acme/joy/releases/tags/{TAG}', '  User-Agent: tln/<tln-version>', '  Authorization: Bearer gh1']
    for i, k in enumerate(order):
        calls += fetch(k, i == 0)
    # tree.diff: the header file of each bundle, in the order of the path
    diff = []
    for k in sorted(order, key=lambda k: H[k]):
        diff += [f'--- home/.cache/roc/packages/{H[k]}/main.roc', f'+++ home/.cache/roc/packages/{H[k]}/main.roc', '@@ -0,0 +1 @@' if HEADERS[k].count('\n') == 1 else f'@@ -0,0 +1,{HEADERS[k].count(chr(10))} @@'] + ['+' + l for l in HEADERS[k].rstrip('\n').split('\n')]
    w(os.path.join(d, 'expect', 'tree.diff'), '\n'.join(diff) + '\n')
    if ok:
        chosen = ok
        h = H[chosen]
        calls += [f'db_query $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts_of={h}',
                  f'http_get http://127.0.0.1:9/v1/releases?group={GROUP}', '  User-Agent: tln/<tln-version>', '  Cache-Control: no-cache',
                  'http_send GET http://127.0.0.1:8/token?api-version=2.0&audience=http%3A%2F%2F127.0.0.1%3A9 timeout=20', '  Authorization: bearer req1',
                  'http_send POST http://127.0.0.1:9/v1/releases timeout=20', '  User-Agent: tln/<tln-version>', '  Content-Type: application/json', '  Authorization: Bearer jwt1',
                  f'  <body> {{"url":"{URL(h)}"}}']
        for rel in ['127.0.0.1%3A8/token', '127.0.0.1%3A8/token.meta', '127.0.0.1%3A9/v1/releases.POST.meta', '127.0.0.1%3A9/v1/releases%3Fgroup=github.com%252Facme%252Fjson%252Freleases%252Fdownload%252F%257Bv%257D%252F.meta']:
            dst = rel.replace('json', 'joy')
            os.makedirs(os.path.dirname(os.path.join(d, 'fx', 'http', dst)), exist_ok=True)
            shutil.copy(os.path.join(pu2, 'fx', 'http', rel), os.path.join(d, 'fx', 'http', dst))
        w(os.path.join(d, 'fx', 'http', f'127.0.0.1%3A9/v1/releases%3Fgroup={GROUP.replace("%", "%25")}'), '{"releases":[],"checked":null,"repos":[]}')
        post = open(os.path.join(pu2, 'fx', 'http', '127.0.0.1%3A9', 'v1', 'releases.POST')).read().replace('4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq', h).replace('acme/json', 'acme/joy').replace('"2.1.0"', f'"{TAG}"').replace('/2.1.0/', f'/{TAG}/').replace('"series":"2"', '"series":"0.35"').replace('json/releases', 'joy/releases')
        w(os.path.join(d, 'fx', 'http', '127.0.0.1%3A9', 'v1', 'releases.POST'), post)
        w(os.path.join(d, 'expect', 'stdout'), f'== publish\npublished acme/joy {TAG}: {h}, no facts sent\nexit 0\n')
        w(os.path.join(d, 'expect', 'stderr'), f'warning: no probe facts for {h}: run tln probe --range <bundle file> before tln publish\nnote: no earlier release of github.com/acme/joy/releases/download/{{v}}/ before {TAG}: roc bump did not run\n')
        w(os.path.join(d, 'expect', 'exit'), '0\n')
    else:
        w(os.path.join(d, 'expect', 'stdout'), '== publish\nexit 2\n')
        w(os.path.join(d, 'expect', 'stderr'), f'tln: error[usage]: the release {TAG} of acme/joy has 2 package assets with no prefix ({H[order[0]]}, {H[order[1]]}). A release has one for each prefix.\n')
        w(os.path.join(d, 'expect', 'exit'), '0\n')
    w(os.path.join(d, 'expect', 'calls.log'), '\n'.join(calls) + '\n')
    print('wrote', name)

case('a313-app-beside-platform',
     'Slice 313b (J18 to J20, R-PUB2, R-DI4, R-DI7): `tln publish` of the tag 0.35.0 of acme/joy (joy 0.35.0): 2 bundles with no prefix, in the asset order app, platform. Each bundle is downloaded and unpacked (Gather.get!) after the release read and before the facts and the token, in asset ORDER, one after the other (never in one call: the downloads do not run at the same time). The kind is the first keyword of main.roc. The platform is the candidate: ONE token request, ONE POST with the platform URL, one result line. The app is not published. The first fetch also finds the compiler on PATH (path_roc, the `roc version` job, path-roc.json), the second one finds it cached. Red now: Publish.assets stops with exit 2 (2 package assets). The order of the calls is the proposal of the test agent (section 9.3 of the slice file): the code agent disputes a different order.',
     ['app', 'plat'], {'app': 'app', 'plat': 'platform'}, 'plat')
case('a313-two-packages-stop',
     'Slice 313b (J18, J20, R-PUB2, R-DI4, R-PUB4): the tag 0.35.0 of acme/joy has 2 packages with no prefix. Both are downloaded and unpacked in asset order (their kinds are needed), both are packages: no candidate. Exit 2 (usage) with the text P9 of today, BEFORE the facts and the token: no db_query, no registry call, no token request, no POST. Red now: the stop is before any download (exit 2, the same text), so the calls differ.',
     ['pkg1', 'pkg2'], {'pkg1': 'package', 'pkg2': 'package'}, None)
