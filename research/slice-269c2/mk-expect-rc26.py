# Slice 269c2 (test agent): the expected files of upgrade/rc26-upgrade-switch-config, from the baked run of rc26v (the same world with the switch on: N is H, `nothing to change`). Proposal (TW24): with the switch off in config.toml and a nightly pin, the command stays
# before any list read: the calls are the prefix of rc26v up to the read of the members, then the tail of rc26v (the closure of the packages). The tree has the project list only. Usage: python3 -I mk-expect-rc26.py <expect dir of the baked rc26v>
import sys
V = sys.argv[1]
D = 'tests/commands/cases/upgrade/rc26-upgrade-switch-config/expect/'
note = 'note: nightly is false (set by nightly in config.toml), so the roc pin nightly-2026-10-12-2a2a2a2 stays. To use a release, run: tln roc use <release>'
open(D + 'exit', 'w').write('0\n')
open(D + 'stdout', 'w').write('== upgrade roc --file p1/main.roc\n' + note + '\nnothing to change\nexit 0\n')
open(D + 'stderr', 'w').write('')
cl = open(V + 'calls.log').read().split('\n')
i = [k for k, l in enumerate(cl) if l.startswith('read_files $PROJECT/p1/main.roc $PROJECT/p1/talon.toml')][0]
j = [k for k, l in enumerate(cl) if l.startswith('list_dirs $HOME/.cache/roc/toolchains')][0]
open(D + 'calls.log', 'w').write('\n'.join(cl[:i + 1] + cl[j:]))
t = open(V + 'tree.diff').read()
k = t.index('--- home/.cache/roc/talon/projects.json')
open(D + 'tree.diff', 'w').write(t[k:])
