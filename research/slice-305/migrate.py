#!/usr/bin/env python3
"""Slice 305 (Design Q712): rewrite the old user-channel id `<name>-<date>-<sha>` of a test case to the release tag `<tag-prefix><date>-<sha>`.
Usage: migrate.py [--write] <case dir> ...
The map of a case: each [channels.<name>] table of its files (one tag-prefix only), and each .talon.json whose url has /releases/download/<tag>/ (id -> tag).
Without --write it prints what it would change, and the ids that it cannot map."""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tables import tables

DATE = r'(20\d\d-\d\d-\d\d-[0-9a-f]{7,})'
TOKEN = re.compile(r'(?<![A-Za-z0-9_.\-])([a-z][a-z0-9-]*?)-' + DATE + r'(?![0-9a-zA-Z])')

def id_tags(case):
    out = {}
    for root, _, files in os.walk(case):
        if '.talon.json' in files:
            try:
                d = json.load(open(os.path.join(root, '.talon.json')))
            except Exception:
                continue
            m = re.search(r'/releases/download/([^/]+)/', d.get('url', ''))
            # only a GitHub URL whose tag ends with <date>-<sha>, for the dir of that id
            if m and 'id' in d and d['id'] != m.group(1) and os.path.basename(root) == d['id'] and re.search(DATE + '$', m.group(1)):
                out[d['id']] = m.group(1)
    return out

def plan(case, extra):
    names = {} if os.path.isfile(case) else {k: next(iter(v)) for k, v in tables(case).items() if len(v) == 1}
    names.update(extra)
    ids = id_tags(case)
    def sub(m):
        name, rest = m.group(1), m.group(2)
        whole = f'{name}-{rest}'
        if whole in ids:
            return ids[whole]
        if name in names:
            return names[name] + rest
        return whole
    return names, ids, sub

def unmapped(text, names, ids):
    return sorted({f'{m.group(1)}-{m.group(2)}' for m in TOKEN.finditer(text)
                   if m.group(1) not in ('nightly',) and f'{m.group(1)}-{m.group(2)}' not in ids and m.group(1) not in names
                   and not m.group(1).startswith('nightly')})

def main():
    write = '--write' in sys.argv
    extra = {}
    args = []
    for a in sys.argv[1:]:
        if a == '--write':
            continue
        if a.startswith('--map='):
            k, v = a[6:].split('=', 1); extra[k] = v; continue
        args.append(a)
    for case in args:
        names, ids, sub = plan(case, extra)
        changed, bad = [], set()
        walk = [(os.path.dirname(case), [], [os.path.basename(case)])] if os.path.isfile(case) else os.walk(case)
        for root, dirs, files in walk:
            for f in files:
                p = os.path.join(root, f)
                try:
                    text = open(p, encoding='utf-8').read()
                except Exception:
                    continue
                new = TOKEN.sub(sub, text)
                bad |= set(unmapped(new, names, ids))
                if new != text:
                    changed.append(p)
                    if write:
                        open(p, 'w', encoding='utf-8').write(new)
        # rename paths, deepest first
        renames = []
        for root, dirs, files in ([] if os.path.isfile(case) else os.walk(case, topdown=False)):
            for n in dirs + files:
                new = TOKEN.sub(sub, n)
                if new != n:
                    renames.append((os.path.join(root, n), os.path.join(root, new)))
        for a, b in renames:
            if write:
                os.rename(a, b)
        print(f'{case}: map={names} ids={ids} files={len(changed)} renames={len(renames)} unmapped={sorted(bad)}')

main()
