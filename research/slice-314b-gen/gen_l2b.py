#!/usr/bin/env python3
"""Slice 314b, test step 2: the L2 cases k14 to k18 (the binary name check runs after the choice, G1; `tln x` with 2 prefixes and with no app, G3).
Made from the cases k1, k9, k2 and k3 (same fx, other commands and other `given`). The expected files are baked by `UPDATE=1 tests/commands/run.sh registry/k14 ...` and READ by hand against the rules (never accepted unread).
Run once: python3 -I research/slice-314b-gen/gen_l2b.py <repo root>
"""
import os, shutil, sys
ROOT = sys.argv[1]
R = os.path.join(ROOT, 'tests/commands/cases/registry')

def w(p, s):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w').write(s)

def rd(p):
    return open(p).read()

def tools_json(key, name):
    return ('{"format":1,"tools":{"%s":{"name":"%s","source":{"kind":"release","version":"1.0.0","url":"https://github.com/%s/releases/download/1.0.0/HcHKNaCmhPzgBaoRSSYfdYcfh8TpyoYYRRvuTNZMDsJ8.tar.zst"},'
            '"build":{"hashes":[],"nightly":"nightly-2026-10-14-38a3029","target":"x64musl"},"sha256":"0000000000000000000000000000000000000000000000000000000000000000","libs":[],"installed_at":"2026-09-01T00:00:00Z"}}}\n') % (key, name, name)

def make(name, src, commands, rules, tools=None, rows_from=None):
    d = os.path.join(R, name)
    if os.path.exists(d):
        shutil.rmtree(d)
    shutil.copytree(os.path.join(R, src), d)
    shutil.rmtree(d + '/expect')
    os.makedirs(d + '/expect')
    w(d + '/fx/commands', commands)
    w(d + '/rules', rules.strip() + '\n')
    if tools:
        w(d + '/given/home/.local/share/talon/tools.json', tools_json(*tools))
    if rows_from:
        rel = 'fx/http/127.0.0.1%3A9/v1/packages/acme/qux/releases'
        shutil.copy(os.path.join(R, rows_from, rel), os.path.join(d, rel))

make('k14-key-of-bare-taken', 'k1-one-prefix', 'tool install acme/qux\n', """
Slice 314b (rules K9, K19, Design Q723, R-T28, finding G1 of the slice file). R-T28 R-NM11 R-T10 R-AP1 (rows and fx as k1): `tln tool install acme/qux`, and the home has the tool `other/qux` with the binary name (key) `qux`.
The key of the typed name `acme/qux` is `qux`: it is taken. But K9 chooses `acme/qux/engine`, and its key `engine` is free. The check of the binary name (R-T28) runs AFTER the choice, with the chosen name: the install goes on and ends well (the line of K9, the build, `installed engine 2.0.0 (acme/qux/engine)`), and the entry `qux` is not touched.
Red when the check runs before the choice: the stop `qux is the binary name of other/qux already` comes first and nothing is installed.
""", tools=('qux', 'other/qux'))

make('k15-second-install', 'k1-one-prefix', 'tool install acme/qux\ntool install acme/qux\n', """
Slice 314b (rules K9, K19, Design Q723, R-T26, finding G1 of the slice file). R-T26 R-T28 R-T10 R-AP1 (rows and fx as k1): `tln tool install acme/qux` twice.
Run 1 is the install of k1 (K9: `acme/qux/engine`, key `engine`). Run 2 chooses the same name again (the line of K9 again, on stderr), finds `engine 2.0.0` in `tools.json` and ends with `engine 2.0.0 is installed`: no download of a bundle, no build (R-T26). The check of the binary name runs with the chosen name, so the entry that run 1 wrote is not a clash with itself.
""")

make('k16-key-of-chosen-taken', 'k1-one-prefix', 'tool install acme/qux\n', """
Slice 314b (rules K9, Design Q723, R-T28, R-NM11, finding G1 of the slice file). R-T28 R-NM11 R-T10 R-AP1 (rows and fx as k1): `tln tool install acme/qux`, and the home has the tool `other/engine` with the binary name (key) `engine`.
K9 chooses `acme/qux/engine`. Its key `engine` is taken by another tool, so the check of the binary name (R-T28) stops: exit code 2 (kind usage), the text of `ToolInstall.clash_failure` with the chosen name, and NO download of a bundle and no build. The line of K9 is printed first (it says which app was chosen). The entry `engine` is not changed.
""", tools=('engine', 'other/engine'))

make('k17-x-two-prefixes', 'k9-x-one-prefix', 'x acme/qux -- a\n', """
Slice 314b (rules K10, K18, Design Q723 (2), finding G3 of the slice file). R-X1 R-AP1 R-E1 (fx as k9, rows as k2): `tln x acme/qux -- a` with a registry. The list has the bare platform and 2 prefixed apps (`engine-<E>`, `helper-<H>`), all with the member `kind`.
No bare app and 2 prefixes with apps: exit code 2 (kind usage) with the full names in byte order (the text of k2): `tln x` takes the same choice as `tool install` (K18). No download, no build, no exec.
""", rows_from='k2-two-prefixes')

make('k18-x-no-app', 'k9-x-one-prefix', 'x acme/qux -- a\n', """
Slice 314b (rules K11, K18, Design Q723, finding G3 of the slice file). R-X1 R-T10 R-AP1 R-E1 (fx as k9, rows as k3): `tln x acme/qux -- a` with a registry. The list has a bare package and a prefixed package, both with the kind `package`: the kinds are known and no row is an app.
The text of today (`has no release with an app bundle ...`, exit code 2), and NO download of a bundle (as k3): `tln x` takes the same choice as `tool install` (K18).
""", rows_from='k3-no-app-no-download')
