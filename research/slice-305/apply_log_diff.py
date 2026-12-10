#!/usr/bin/env python3
"""Slice 305: print the unified diff of one section ("Fx calls", "stdout", ...) of one case from an L2 or L3 log (tests/commands/run.sh, tests/run.sh), with the indent removed, for `patch`.
Usage: apply_log_diff.py <l2.log> <case> <section word>   (only for a diff that was checked by hand)"""
import sys
log, case, sec = sys.argv[1:4]
lines = open(log).read().split('\n')
i = lines.index('FAIL ' + case)
out, on = [], False
for l in lines[i+1:]:
    if l.startswith(('FAIL ', 'PASS ', 'SKIP ', 'commands:', 'scenarios:')): break
    if l.startswith('    ') and not l.startswith('      '):
        on = l.strip().startswith(sec)
        continue
    if on: out.append(l[6:])
print('\n'.join(out))
