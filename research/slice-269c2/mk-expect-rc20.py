# Slice 269c2 (test agent): the expected files of upgrade/rc20-upgrade-release-stays. The code gives none of them today (it downloads a nightly), so they are made from a baked run of the case `rc20v`, a worktree variant (the header pin is the newest allowed nightly, N = H,
# so the command ends with `nothing to change`), with the 5 calls of the release list read (as in roc/rc1) and the 2 release rows added. Run from the repo root with V = the expect dir of the baked variant.
import os, sys
V = sys.argv[1]
D = 'tests/commands/cases/upgrade/rc20-upgrade-release-stays/'
os.makedirs(D + 'expect', exist_ok=True)
open(D + 'expect/exit', 'w').write('0\n')
open(D + 'expect/stdout', 'w').write('== upgrade roc --file p1/main.roc\nnothing to change\nexit 0\n')
cl = open(V + 'calls.log').read()
ins = """list_dirs $HOME/.cache/roc/talon/index/github/roc-lang/roc
programs gh
http_get https://api.github.com/repos/roc-lang/roc/releases?per_page=100
  User-Agent: tln/0.0.2
write_atomic $HOME/.cache/roc/talon/index/github/roc-lang/roc/1.json $HOME/.cache/roc/talon/index/github/roc-lang/roc/1.meta
"""
a = "write_atomic $HOME/.cache/roc/talon/index/github/roc-lang/nightlies/1.json $HOME/.cache/roc/talon/index/github/roc-lang/nightlies/1.meta\n"
assert a in cl
open(D + 'expect/calls.log', 'w').write(cl.replace(a, a + ins).replace('pinned=6', 'pinned=8'))
t = open(V + 'tree.diff').read()
sha = 'b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78'
i = t.index('--- home/.cache/roc/talon/compat.tsv'); j = t.index('--- home/.cache/roc/talon/index/github/roc-lang/nightlies/1.json')
rows = [l for l in t[i:j].split('\n') if l.startswith('+pinned')]
rows = ['+pinned\t0.1.0\tlinux_x86_64\t%s\tgithub-digest' % sha, '+pinned\t0.1.1\tlinux_x86_64\t%s\tgithub-digest' % sha] + rows
comp = '--- home/.cache/roc/talon/compat.tsv\n+++ home/.cache/roc/talon/compat.tsv\n@@ -0,0 +1,%d @@\n+format\t1\n' % (len(rows) + 1) + '\n'.join(rows) + '\n'
k = t.index('--- home/.cache/roc/talon/projects.json')
rel = open(D + 'fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100').read().rstrip('\n').split('\n')
blk = '--- home/.cache/roc/talon/index/github/roc-lang/roc/1.json\n+++ home/.cache/roc/talon/index/github/roc-lang/roc/1.json\n@@ -0,0 +1,%d @@\n' % len(rel) + '\n'.join('+' + l for l in rel) + '\n'
open(D + 'expect/tree.diff', 'w').write(comp + t[j:k] + blk + t[k:])
