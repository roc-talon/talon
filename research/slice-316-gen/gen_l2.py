#!/usr/bin/env python3
"""Slice 316: the `tln` guards (L2, entry `commands`) and the contract case. Run from the repo root.
It copies old cases and changes the stored spelling by hand rules. The expected files come from `UPDATE=1` on the new cases only, read by hand."""
import os, shutil, json
C = 'tests/commands/cases/registry'
def fresh(name, base):
    d = f'{C}/{name}'
    shutil.rmtree(d, ignore_errors=True); shutil.copytree(f'{C}/{base}', d); shutil.rmtree(f'{d}/expect')
    return d
def rd(p): return open(p).read()
def wr(p, t):
    os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'w').write(t)

# gs7: `add`, the stored spelling is Acme/Known. The typed names are known, acme/known and ACME/KNOWN.
d = fresh('gs7-add-other-case', 'rg2-example-add-short')
h = f'{d}/fx/http/registry.roc-talon.org'
up = lambda t: t.replace('github.com/acme/known/', 'github.com/Acme/Known/')
for p in (f'{h}/v1/closure.POST', f'{h}/v1/packages/acme/known/releases', f'{d}/mk-log.json'):
    n = up(rd(p)); assert 'Acme/Known' in n; wr(p, n)
gh = f'{d}/fx/http/api.github.com/repos'
body = rd(f'{gh}/acme/known').replace('acme/known', 'Acme/Known'); meta = rd(f'{gh}/acme/known.meta')
rel, relm = rd(f'{h}/v1/packages/acme/known/releases'), rd(f'{h}/v1/packages/acme/known/releases.meta')
for o in ('acme/known',):
    wr(f'{gh}/{o}', body); wr(f'{gh}/{o}.meta', meta)
    wr(f'{h}/v1/packages/{o}/releases', rel); wr(f'{h}/v1/packages/{o}/releases.meta', relm)
wr(f'{d}/fx/commands', ''.join(f'add {n}@1.1.0{x} --no-check --no-pin --file p1/main.roc\n' for n, x in (('known', ' --dry-run'), ('acme/known', ' --dry-run'), ('ACME/KNOWN', ' --as known'))))
wr(f'{d}/rules', '''G1 G3 Q726 R-AP17 R-LV1 R-LV8 R-RG4 R-AP1 (slice 316, guard, entry `commands`): the index has the spelling of GitHub, Acme/Known. The world is registry/rg2-example-add-short.
Run 1 types `known`, run 2 `acme/known`, run 3 `ACME/KNOWN --as known` (it writes the project; with no `--as` the default alias KNOWN is not a valid name, as today). `tln` sends the names in lower case. Each run finds 1.1.0, and the log check passes (exit 0, no exit 16): the group and the url of the leaf have the stored spelling.
The url that run 3 writes has Acme/Known, not the typed spelling. Green before the slice: `tln` writes the url of the row.
''')

# gs8: `tool install` with a typed name in another case.
d = fresh('gs8-tool-install-other-case', 'sc3-tool-install')
h = f'{d}/fx/http/127.0.0.1%3A9/v1/packages'
rel, relm = rd(f'{h}/acme/foo/releases').replace('github.com/acme/foo/', 'github.com/Acme/Foo/'), rd(f'{h}/acme/foo/releases.meta')
assert 'Acme/Foo' in rel
for o in ('acme/foo',):
    wr(f'{h}/{o}/releases', rel); wr(f'{h}/{o}/releases.meta', relm)
g = f'{d}/fx/http/api.github.com/repos'
wr(f'{g}/acme/foo/@', rd(f'{g}/acme/foo/@').replace('acme/foo', 'Acme/Foo'))
wr(f'{d}/fx/commands', 'tool install ACME/foo\n')
wr(f'{d}/rules', '''G3 Q726 R-T10 R-SC3 R-AP1 R-RG4 (slice 316, guard, entry `commands`): the world of registry/sc3-tool-install, the index has the spelling of GitHub, Acme/Foo, and the user types ACME/foo.
The same release, the same build and the same exit code as sc3. Green before the slice.
''')

# gs9: a project header in another case than the index.
d = fresh('gs9-header-other-case', 'yf1-update-yanked')
p = f'{d}/fx/http/127.0.0.1%3A9/v1/closure.POST'
t = rd(p); n = t.replace('github.com/acme/json/', 'github.com/Acme/Json/'); assert n != t; wr(p, n)
wr(f'{d}/fx/commands', 'update --file u2/main.roc --no-check --dry-run\nupdate json --file u2/main.roc --no-check --dry-run\ninstall --no-check --dry-run --file u2/main.roc\noutdated --file u2/main.roc\n')
wr(f'{d}/rules', '''G1 Q726 Q159 R-UP1 R-PR2 R-AP16 R-LV1 (slice 316, guard, entry `commands`): the header of the project has acme/json, the index has the spelling of GitHub, Acme/Json. The world is registry/yf1-update-yanked.
No command fails, no wrong bundle is chosen and no run has exit 16. json does not move and `outdated` has no line for it: the groups are compared by exact text (the open question on a header in another spelling, docs/slices/316-github-spelling.md 7).
Green before the slice: tln v0.0.5 has the same code for the header, the closure and the log check.
''')

# gs16: `x` with a typed name in another case.
d = fresh('gs16-x-other-case', 'sc4-x-registry')
h = f'{d}/fx/http/127.0.0.1%3A9/v1/packages/acme/foo/releases'
n = rd(h).replace('github.com/acme/foo/', 'github.com/Acme/Foo/'); assert 'Acme/Foo' in n; wr(h, n)
g = f'{d}/fx/http/api.github.com/repos/acme/foo/@'
wr(g, rd(g).replace('acme/foo', 'Acme/Foo'))
wr(f'{d}/fx/commands', 'x ACME/foo -- a b\n')
wr(f'{d}/rules', '''G3 Q726 R-SC4 R-X1 R-AP1 R-RG4 (slice 316, guard, entry `commands`): the world of registry/sc4-x-registry, the index has the spelling of GitHub, Acme/Foo, and the user types ACME/foo.
The same release, the same build and the same exit code of the app (3) as sc4. Green before the slice.
''')

# gs17: `yank`. The job of GitHub has GITHUB_REPOSITORY in lower case or in the spelling of GitHub, the index has Acme/Json.
Y = 'tests/commands/cases/yank'
d = f'{Y}/gs17-yank-other-case'
shutil.rmtree(d, ignore_errors=True); shutil.copytree(f'{Y}/yk1-yank-undo', d); shutil.rmtree(f'{d}/expect')
for f in ('releases', 'releases.2'):
    q = f'{d}/fx/http/127.0.0.1%3A9/v1/packages/acme/json/{f}'
    n = rd(q).replace('github.com/acme/json/', 'github.com/Acme/Json/'); assert 'Acme/Json' in n; wr(q, n)
for f in ('yank.PUT', 'yank.PUT.2', 'yank.DELETE'):
    q = f'{d}/fx/http/127.0.0.1%3A9/v1/releases/41/{f}'
    wr(q, rd(q).replace('github.com/acme/json/', 'github.com/Acme/Json/'))
wr(f'{d}/fx/commands', 'yank 2.1.0 --reason parse-bug\nyank 2.1.0 --undo\nyank 2.1.0 --json env:GITHUB_REPOSITORY=ACME/Json\n')
wr(f'{d}/rules', '''G3 Q726 R-CM21 R-YK1 R-YK3 R-AP1 (slice 316, guard, entry `commands`): the world of yank/yk1-yank-undo, the index has the spelling of GitHub, Acme/Json. `tln yank` has no typed name: the name is GITHUB_REPOSITORY (R-YK3).
Runs 1 and 2 have acme/json, run 3 has ACME/Json. Each run finds the release 41 by its tag. Green before the slice.
''')

# cw11: the contract case. The user types acme/roc-thing, GitHub and the release list have Acme/Roc-Thing. Then ACME/ROC-THING.
S = 'tests/scenarios/registry'
d = f'{S}/cw11-add-other-case'
shutil.rmtree(d, ignore_errors=True); shutil.copytree(f'{S}/cw5-ingest-ok', d); shutil.rmtree(f'{d}/expect')
NAME = 'Acme/Roc-Thing'
for host in ('raw.githubusercontent.com', 'github.com', 'api.github.com/repos'):
    b = f'{d}/worker/github/{host}'
    shutil.copytree(f'{b}/acme/roc-thing', f'{b}/{NAME}')
# GitHub answers both spellings with the same body (its own spelling).
for n in ('acme/roc-thing', NAME):
  for p in (f'{d}/worker/github/api.github.com/repos/{n}/%2F', f'{d}/worker/github/api.github.com/repos/{n}/releases/tags/1.2.0'):
    wr(p, rd(p).replace('acme/roc-thing', NAME))
a = f'{d}/given/http/api/repos'
rel = rd(f'{a}/acme/roc-thing/releases%3Fper_page=100').replace('acme/roc-thing', NAME)
relm = rd(f'{a}/acme/roc-thing/releases%3Fper_page=100.meta')
body = rd('tests/fixtures/registry/repo-acme-roc-thing.json').replace('acme/roc-thing', NAME)
for o in ('acme/roc-thing',):
    wr('tests/fixtures/registry/repo-acme-roc-thing-cased.json', body); wr(f'{a}/{o}.meta', 'status 200\nheader Content-Type: application/json\nbody @registry/repo-acme-roc-thing-cased.json\n')
    wr(f'{a}/{o}/releases%3Fper_page=100', rel); wr(f'{a}/{o}/releases%3Fper_page=100.meta', relm)
wr(f'{d}/cmd', '''# G1 G3 Q726 R-AP9 R-AP17 R-PU4 R-RG4 (slice 316, the contract run, tag worker): cw5-ingest-ok with a repository that GitHub spells Acme/Roc-Thing. No L2 twin: the fake registry of L2 has no ingest with 201.
# Command 1 types acme/roc-thing: `tln` sends the url with the typed spelling (Index.roc makes it from the typed name), the Worker reads the repository and stores Acme/Roc-Thing. Command 2 types ACME/ROC-THING: the read route finds the release (no second ingest) and the project gets the stored spelling.
# Red before the slice: the Worker stores acme/roc-thing, and the project gets it.
st() { echo "== $*"; if tln "$@"; then echo "exit 0"; else echo "exit $?"; fi; }
st add acme/roc-thing --no-check --dry-run
st add ACME/ROC-THING --as thing --no-check
''')
print('written')
