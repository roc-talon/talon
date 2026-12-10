#!/usr/bin/env python3
"""Slice 305: list the [channels.<name>] tables (name -> tag-prefix) of each test case dir."""
import os, re, sys
TABLE = re.compile(r'^\s*\[channels\.([a-z0-9-]+)\]\s*$')
PREFIX = re.compile(r'^\s*tag-prefix\s*=\s*"([^"]*)"')

def tables(case):
    found = {}
    for root, _, files in os.walk(case):
        for f in files:
            p = os.path.join(root, f)
            try:
                text = open(p, encoding='utf-8').read()
            except Exception:
                continue
            name = None
            for line in text.split('\n'):
                # a line of a calls.log or stdout can hold a table with a prefix ("+", "  ")
                core = re.sub(r'^[+\- |]*', '', line)
                m = TABLE.match(core)
                if m:
                    name = m.group(1); continue
                m = PREFIX.match(core)
                if m and name:
                    found.setdefault(name, set()).add(m.group(1)); name = None
    return found

if __name__ == '__main__':
    for case in sys.argv[1:]:
        print(case, {k: sorted(v) for k, v in tables(case).items()})
