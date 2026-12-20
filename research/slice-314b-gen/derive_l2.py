#!/usr/bin/env python3
"""Slice 314b, second step of gen_l2.py: the red cases k7 (selector), k8 (--json) and k9 (x) from the baked runs of `.tmp/l2bake` (today's flow with a typed prefixed name) and from the case registry/pc15-x-prefixed.
Run it after `CASES=<root>/.tmp/l2bake UPDATE=1 tests/commands/run.sh b-`. Usage: python3 -I research/slice-314b-gen/derive_l2.py <repo root>
"""
import os, re, shutil, sys
sys.argv = [sys.argv[0], sys.argv[1]]
ROOT = sys.argv[1]
exec(open(os.path.join(ROOT, 'research/slice-314b-gen/gen_l2.py')).read().split('# ---- k1:')[0])
LINE = 'acme/qux: the app is acme/qux/engine\n'
BAKE = os.path.join(ROOT, '.tmp/l2bake/registry')
rows = [row(1, 'engine-', E, '2.0.0', MS, 'app'), row(2, '', P, '2.0.0', MS, 'platform')]

def derive(name, baked, commands, rules, frm, to):
    d = os.path.join(CASES, 'registry', name)
    if os.path.exists(d):
        shutil.rmtree(d)
    shutil.copytree(os.path.join(BAKE, baked), d)
    shutil.rmtree(d + '/given', ignore_errors=True)
    shutil.copytree(os.path.join(BAKE, baked, 'given'), d + '/given') if os.path.exists(os.path.join(BAKE, baked, 'given')) else None
    write(d + '/fx/commands', commands + '\n')
    write(d + '/rules', rules.strip() + '\n')
    for f in ('stdout', 'stderr'):
        t = read(d + '/expect/' + f).replace(frm, to)
        if f == 'stderr':
            t = LINE + t
        write(d + '/expect/' + f, t)
    return d

derive('k7-selector', 'b-sel', 'tool install acme/qux@2.0.0', """
Slice 314b (rule K15, Design Q723, section 3). R-T10 R-B2 R-SL3 R-AD35 R-AP1: `tln tool install acme/qux@2.0.0` with a registry (rows as k1: the bare platform and the prefixed app `engine-<E>`, both with `kind`).
The selector `@2.0.0` does not change the choice (K9): the one prefix with an app is `engine`, so the flow goes on as if the user typed `acme/qux/engine@2.0.0`, with the line first. The expected files are those of `tool install acme/qux/engine@2.0.0` (baked with UPDATE=1 on the code of master, then the typed name and the line changed by hand).
Red before 314b: the tie goes to the bare platform (its fetch fails the case). Which rows a selector keeps for the choice is Question Q-K4.
""", 'acme/qux/engine@2.0.0', 'acme/qux@2.0.0')
derive('k8-json', 'b-json', 'tool install acme/qux --json', """
Slice 314b (rule K15, proposal P2). R-J1 R-J2 R-OUT2 R-T10: `tln tool install acme/qux --json` with a registry (rows as k1). With `--json` the line `acme/qux: the app is acme/qux/engine` goes to stderr (the text of a command goes to stderr, R-J1), first. Stdout is the envelope of the install of `acme/qux/engine`: `data.name` is the full name `acme/qux/engine`, `data.tool` is `engine` (names stored in tools.json: K19, the tree.diff of k1).
The expected files are those of `tool install acme/qux/engine --json` (baked with UPDATE=1 on the code of master, then the line added by hand). Red before 314b: the fetch of the bare platform fails the case.
""", 'acme/qux/engine --json', 'acme/qux --json')

# k9: `tln x acme/qux -- a`, from pc15-x-prefixed (the x flow, a registry, a typed prefixed name).
src = os.path.join(CASES, 'registry/pc15-x-prefixed')
d = os.path.join(CASES, 'registry/k9-x-one-prefix')
if os.path.exists(d):
    shutil.rmtree(d)
shutil.copytree(src, d)
write(d + '/fx/commands', 'x acme/qux -- a\n')
write(d + '/rules', """
Slice 314b (rules K9, K18, Design Q723 (2)). R-X1 R-SC3 R-AD35 R-AP1 R-ID3 (template registry/pc15-x-prefixed): `tln x acme/qux -- a` with a registry. The rows are those of k1 (the bare platform and the prefixed app `engine-<E>`, both with `kind`).
No bare app and one prefix with an app: `x` goes on as if the user typed `acme/qux/engine`, with the line `acme/qux: the app is acme/qux/engine` first on stderr. The calls and the result (exit code 3 of the fake exec) are those of pc15.
Red before 314b: the tie goes to the bare platform (its fetch fails the case).
""".strip() + '\n')
write(d + '/fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases', body(rows))
write(d + '/expect/stdout', read(src + '/expect/stdout').replace('x acme/qux/engine', 'x acme/qux'))
write(d + '/expect/stderr', LINE + read(src + '/expect/stderr'))
tree = read(src + '/expect/tree.diff')
write(d + '/expect/tree.diff', re.sub(r'(?m)^\+\{"releases".*$', lambda m: '+' + body(rows), tree))

# ---- k11 (Q-K5): the selector names a version that the chosen name does not have ----
derive('k11-selector-no-version', 'b-kmiss', 'tool install acme/qux@1.0.0', """
Slice 314b (rule K15, Design Q723, answer Q-K5). R-T10 R-B2 R-AP1: `tln tool install acme/qux@1.0.0` with a registry. The list has the app `engine-<E>` 2.0.0 (kind app) and a bare platform 1.0.0 (kind platform).
The choice is by name and not by version: the one prefix with an app is `engine`, so the line `acme/qux: the app is acme/qux/engine` is printed, and the pick of the full name stops with `acme/qux/engine has no release 1.0.0` (exit code 2). No download.
The expected files are those of `tool install acme/qux/engine@1.0.0` (baked with UPDATE=1 on the code of master) with the typed name and the line changed by hand. Red before 314b: today the bare platform 1.0.0 is picked and its fetch fails the case.
""", 'acme/qux/engine@1.0.0', 'acme/qux@1.0.0')
# ---- k12 (Q-K7): after K9 the bundle is not an app: the `--git` text has the repository ----
derive('k12-kind-hint-wrong-prefixed', 'b-notapp', 'tool install acme/qux', """
Slice 314b (rule K16, Design Q723, answer Q-K7). R-T10: `tln tool install acme/qux` with a registry. The row of the prefixed bundle `engine-<E>` says `kind` app, but its header is `platform`. The bare row is a platform.
K9 chooses `engine` and prints the line. The flow fetches the bundle, reads the header (R-T10) and stops: `acme/qux has no release with an app bundle. ... Run: tln tool install --git acme/qux@2.0.0` (exit code 2). The `--git` text has the repository `acme/qux`, not the full name: `--git` takes a repository.
The expected files are those of `tool install acme/qux/engine` with the same rows (baked with UPDATE=1 on the code of master) with the name in the failure and the line changed by hand. Red before 314b: today the bare platform is fetched first (no rule: the case fails).
""", 'acme/qux/engine', 'acme/qux')
