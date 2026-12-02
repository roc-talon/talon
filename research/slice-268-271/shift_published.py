#!/usr/bin/env python3
# Slice 268 (D-DONE, docs/slices/268-release-rows.md section 6): the W2 cases that PUT a toolchain tag had a GitHub `published_at` AFTER the clock of the case
# (2026-01-01). With the age rule of D-DONE (120 minutes) such a PUT is 422, and with the 7 days of added rows a second PUT reads GitHub again.
# This script moves each `published_at` of such a case 365 days back (the GitHub release files, the seeded `toolchains` rows, and every expected file that has the
# value as ms or as text). Relative order and the tag ids do not change. Run from the repo root: python3 -I research/slice-268-271/shift_published.py [--dry]
import datetime, os, re, sys

ROOT = 'worker/tests/cases'
SHIFT_MS = 365 * 86400000
ISO = re.compile(r'"published_at":\s*"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z)"')
SEED_ROW = re.compile(r'INSERT INTO toolchains[^;]*?VALUES\s*(.*?);', re.S | re.I)
dry = '--dry' in sys.argv


def ms_of(iso):
    return int(datetime.datetime.strptime(iso, '%Y-%m-%dT%H:%M:%SZ').replace(tzinfo=datetime.timezone.utc).timestamp() * 1000)


def iso_of(ms):
    return datetime.datetime.fromtimestamp(ms / 1000, datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')


def files_of(d):
    for base, _, names in os.walk(d):
        for n in names:
            yield os.path.join(base, n)


def put_cases():
    for area in sorted(os.listdir(ROOT)):
        for c in sorted(os.listdir(os.path.join(ROOT, area))):
            d = os.path.join(ROOT, area, c)
            req = os.path.join(d, 'requests.jsonl')
            # The new cases of slices 268 and 271 (rl-*) have the right times already.
            if not c.startswith('rl-') and os.path.isfile(req) and '"PUT","path":"/v1/toolchains/' in open(req).read():
                yield d


NOW = 1767225600000
for d in put_cases():
    values = {}
    for f in files_of(d):
        if '/github/' in f and '/roc-lang/' in f:
            for iso in ISO.findall(open(f, encoding='utf8', errors='replace').read()):
                values[ms_of(iso)] = None
    seed = os.path.join(d, 'seed.sql')
    if os.path.isfile(seed):
        for vals in SEED_ROW.findall(open(seed).read()):
            for tup in re.findall(r'\(([^()]*)\)', vals):
                cells = [x.strip() for x in tup.split(',')]
                if len(cells) == 8 and cells[6].isdigit():
                    values[int(cells[6])] = None
    # Only a time that is not at least 8 days before the clock of the case needs to move.
    moved = {v: v - SHIFT_MS for v in values if v > NOW - 8 * 86400000}
    if not moved:
        continue
    print(d, ', '.join(f'{iso_of(a)} -> {iso_of(b)}' for a, b in sorted(moved.items())))
    if dry:
        continue
    for f in files_of(d):
        try:
            text = open(f, encoding='utf8').read()
        except UnicodeDecodeError:
            continue
        new = text
        for a, b in moved.items():
            new = re.sub(rf'(?<!\d){a}(?!\d)', str(b), new)
            new = new.replace(f'"{iso_of(a)}"', f'"{iso_of(b)}"')
        if new != text:
            open(f, 'w', encoding='utf8').write(new)
