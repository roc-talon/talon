#!/usr/bin/env python3
"""Slice 305 (ruling of TalonRegistry on Design Q712, CLI R-CH12): without --tag-prefix, the checks of `tln roc channel add` on the tag-prefix run after the list read.
In expect/calls.log of an L2 case, move the `list_dirs <cache>/toolchains` line (and the `.talon.json` reads after it) of each run with no --tag-prefix to the line after the
`write_atomic .../1.json` line when the run writes the table; drop them when the run stops before a prefix is known. Usage: move_toolchain_list.py [--write] <case dir> ..."""
import sys, os
TC = 'list_dirs $HOME/.cache/roc/toolchains'
def runs(lines):
    out, cur = [], None
    for l in lines:
        if l == 'args':
            if cur is not None: out.append(cur)
            cur = [l]
        else:
            cur.append(l)
    if cur is not None: out.append(cur)
    return out
write = '--write' in sys.argv
for case in [a for a in sys.argv[1:] if a != '--write']:
    cmds = [l for l in open(os.path.join(case, 'fx/commands')).read().split('\n') if l.strip() and not l.startswith('#')]
    p = os.path.join(case, 'expect/calls.log')
    text = open(p).read()
    lines = text.rstrip('\n').split('\n')
    blocks = runs(lines)
    # a run can have more than one `args` line (the tty probe of R-NR1 reads args again): join by the commands count
    if len(blocks) != len(cmds):
        print(f'{case}: {len(blocks)} blocks, {len(cmds)} commands: by hand'); continue
    new = []
    for cmd, b in zip(cmds, blocks):
        if TC in b and '--tag-prefix' not in cmd and 'channel add' in cmd:
            i = b.index(TC); j = i + 1
            while j < len(b) and b[j].startswith('read_files $HOME/.cache/roc/toolchains/'): j += 1
            moved, rest = b[i:j], b[:i] + b[j:]
            if any(l.startswith('lock $HOME/.config/talon/config.toml') for l in rest):
                k = next(n for n, l in enumerate(rest) if l.startswith('write_atomic ') and '/1.json' in l)
                rest = rest[:k+1] + moved + rest[k+1:]
                print(f'{case}: {cmd}: moved after the list read')
            else:
                print(f'{case}: {cmd}: dropped (no prefix is known)')
            b = rest
        new.extend(b)
    if write: open(p, 'w').write('\n'.join(new) + '\n')
