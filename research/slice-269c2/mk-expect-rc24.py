# Slice 269c2 (test agent): the expected files of probe/rc24-probe-range-release, made from the baked run of its mirror (a nightly pin, probe/rc25-probe-range-nightly-line, green today) by renaming: n09 -> 0.1.0, n10 -> 0.1.1, the nightly list -> the release list.
# Same world, so the same calls (the unit probe on the 2 compilers of D, newest first). The nightly list is not read for a release pin (D7: a list is read where it can be used): it is the proposal. Usage: python3 -I mk-expect-rc24.py <expect dir of the baked mirror>
import os, sys
V = sys.argv[1]
D = 'tests/commands/cases/probe/rc24-probe-range-release/'
os.makedirs(D + 'expect', exist_ok=True)
sha = 'b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78'
def ren(t):
    t = t.replace('nightly-2026-10-09-9d9d9d9', '0.1.0').replace('nightly-2026-10-10-0e0e0e0', '0.1.1').replace('roc-lang/nightlies', 'roc-lang/roc')
    return t
for f in ['exit', 'stdout', 'calls.log']:
    open(D + 'expect/' + f, 'w').write(ren(open(V + f).read()))
t = ren(open(V + 'tree.diff').read())
out = []
for line in t.split('\n'):
    if line.startswith('+pinned\t0.1.0\t'):
        line = '+pinned\t0.1.0\tlinux_x86_64\t%s\tgithub-digest' % sha
    elif line.startswith('+pinned\t0.1.1\t'):
        line = '+pinned\t0.1.1\tlinux_x86_64\t%s\tgithub-digest' % sha
    out.append(line)
t = '\n'.join(out)
# the index block: the rows of the release list
i = t.index('--- home/.cache/roc/talon/index/github/roc-lang/roc/1.json'); j = t.index('--- home/.cache/roc/talon/projects.json')
rel = open(D + 'fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100').read().rstrip('\n').split('\n')
blk = '--- home/.cache/roc/talon/index/github/roc-lang/roc/1.json\n+++ home/.cache/roc/talon/index/github/roc-lang/roc/1.json\n@@ -0,0 +1,%d @@\n' % len(rel) + '\n'.join('+' + l for l in rel) + '\n'
open(D + 'expect/tree.diff', 'w').write(t[:i] + blk + t[j:])
