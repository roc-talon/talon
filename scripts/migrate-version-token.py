#!/usr/bin/env python3
"""Change the tln version in the case files to the token `<tln-version>` (tests/lib.sh), so that a version bump changes no case file.

Usage: scripts/migrate-version-token.py [--write] [dir ...]
  The default dirs are tests/commands/cases, tests/scenarios and tests/selftest (text files only; tests/unit is not changed).
  With no --write it changes nothing: it prints the counts and the refused files (a dry run).

The version V is `Help.version` of cli/lib/Help.roc. Only a V in a known context changes (CONTEXTS). A file is refused (nothing is written to it, it is
listed) when a V that stands alone stays after the change, or when the file has the token and a V that stands alone before the change (a mixed file).
Read each refused file: change it by hand only when the number is the tln version.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOKEN = "<tln-version>"
DEFAULT_DIRS = ["tests/commands/cases", "tests/scenarios", "tests/selftest"]


def tree_version():
    text = open(os.path.join(ROOT, "cli", "lib", "Help.roc")).read()
    return re.search(r'^\s*version\s*=\s*"([^"]*)"', text, re.M).group(1)


def contexts(v):
    """(regex, replacement) pairs. The regex has the groups `a` (the text before V) and `b` (the text after V), which stay."""
    e = re.escape(v)
    end = r"(?![0-9]|\.[0-9])"
    return [
        # The User-Agent header and the fake routes that require it: `tln/V`.
        re.compile(r"(?P<a>tln/)" + e + end + r"(?P<b>)"),
        # `tln --version`, the gate texts (`this is tln V`, `fault of tln V`): `tln V`.
        re.compile(r"(?P<a>\btln )" + e + end + r"(?P<b>)"),
        # `recorded talon V`, `updated talon V to`: `talon V`.
        re.compile(r"(?P<a>\btalon )" + e + end + r"(?P<b>)"),
        # The release URL of tln (ci.yml install URL, the tools.json url): `roc-talon/talon/releases/download/vV/`.
        re.compile(r"(?P<a>roc-talon/talon/releases/download/v)" + e + r"(?P<b>/)"),
        # The install command of ci.yml: `install.sh | sh -s -- --yes --version V`.
        re.compile(r"(?P<a>install\.sh \| sh -s -- --yes --version )" + e + end + r"(?P<b>)"),
        # The compat rows and the probe bodies: `"talon_version":"V"`.
        re.compile(r'(?P<a>"talon_version": ?")' + e + r'(?P<b>")'),
        # The talon record of tools.json: `"version":"V","url":"https://github.com/roc-talon/talon/`.
        re.compile(r'(?P<a>"version":")' + e + r'(?P<b>","url":"https://github\.com/roc-talon/talon/)'),
        # The version column of share_queue.tsv (also in a tree.diff and a calls.log): a tab, V, a tab and a date.
        re.compile(r"(?P<a>\t)" + e + r"(?P<b>\t\d{4}-\d\d-\d\dT)"),
    ]


def is_text(data):
    return b"\0" not in data


def main(argv):
    write = "--write" in argv
    dirs = [a for a in argv if a != "--write"] or DEFAULT_DIRS
    v = tree_version()
    bounded = re.compile(r"(?<![0-9.])" + re.escape(v) + r"(?![0-9]|\.[0-9])")
    pats = contexts(v)
    changed = refused = 0
    lines_changed = 0
    refused_list = []
    for d in dirs:
        top = os.path.join(ROOT, d)
        if not os.path.isdir(top):
            continue
        for dp, dns, fns in os.walk(top):
            dns.sort()
            for fn in sorted(fns):
                p = os.path.join(dp, fn)
                if os.path.islink(p) or not os.path.isfile(p):
                    continue
                data = open(p, "rb").read()
                if v.encode() not in data or not is_text(data):
                    continue
                text = data.decode("utf-8", "surrogateescape")
                if not bounded.search(text):
                    continue
                rel = os.path.relpath(p, ROOT)
                if TOKEN in text:
                    refused += 1
                    refused_list.append((rel, "mixed: the file has the token and the version"))
                    continue
                new = text
                for pat in pats:
                    new = pat.sub(lambda m: m.group("a") + TOKEN + m.group("b"), new)
                left = [ln for ln in new.splitlines() if bounded.search(ln)]
                if left:
                    refused += 1
                    refused_list.append((rel, "%d lines keep the version, first: %s" % (len(left), left[0].strip()[:160])))
                    continue
                if new != text:
                    changed += 1
                    lines_changed += sum(1 for a, b in zip(text.splitlines(), new.splitlines()) if a != b)
                    if write:
                        st = os.stat(p)
                        with open(p, "wb") as f:
                            f.write(new.encode("utf-8", "surrogateescape"))
                        os.chmod(p, st.st_mode)
    print("version %s: %d files %s (%d lines), %d files refused" % (v, changed, "changed" if write else "to change", lines_changed, refused))
    for rel, why in refused_list:
        print("REFUSED %s: %s" % (rel, why))
    if not write:
        print("dry run: nothing written (use --write)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
