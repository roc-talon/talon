#!/usr/bin/env python3
"""The rows of `talon/compat.db` as text (slice 030, TESTING.md 3.1 `expect/facts.tsv`). No third-party module.

Usage: python3 -I dumpdb.py <db file>
The lines are the form of `Db.file_text` (cli/lib/Db.roc): `format<TAB><user_version>`, then a `fact` line for each row of `facts` sorted by
(hash, nightly, target, closure), then a `pinned` line for each row of `pinned` sorted by (tag, target), then (slice 215) a `queue` line for each row of `share_queue` in the order of `seq`: the word `queue` and the 7 columns of R-TF7, then (slice 218) a `smoke` line for each row of `smoke` sorted by key: the word `smoke` and the 4 columns. Slice 286: a `fact` line has `talon_version` as the 7th field, a `pinned` line `channel` and `channel_source` as the 5th and 6th, a `smoke` line `talon_version` as the 5th (see below for the token). Only the columns that Talon knows are printed
(R-TF2: a column that a later Talon added is ignored). A file that does not exist gives no output at all. A file that is not a database gives the
one line `error<TAB><text>`, so that a comparison shows it.
"""
import os
import re
import sqlite3
import sys

# Slice 286 (Design Q680, Q685): the new columns are `facts.talon_version`, `smoke.talon_version`, `pinned.channel` and `pinned.channel_source`. A column that the file does not have (a file of 0.0.2) reads as the empty text.
# A `talon_version` that is the version of this tree (`Help.version` in cli/lib/Help.roc) is printed as the token `<tln-version>`, so that no expected file holds a release number. Another value (a row of an older tln) is printed as it is.
VERSION_TOKEN = "<tln-version>"


def tree_version():
    try:
        text = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "cli", "lib", "Help.roc")).read()
        return re.search(r'^\s*version\s*=\s*"([^"]*)"', text, re.M).group(1)
    except (OSError, AttributeError):
        return None


def norm(value, version):
    return VERSION_TOKEN if version is not None and value == version else value


def with_columns(con, table, base, extra):
    """The rows of `table` with the columns `base`, then the columns `extra` (the empty text for a column that the table does not have)."""
    try:
        have = [r[1] for r in con.execute("PRAGMA table_info(%s)" % table)]
    except sqlite3.OperationalError:
        return []
    if not have:
        return []
    cols = list(base) + [c if c in have else "''" for c in extra]
    return rows(con, "SELECT %s FROM %s" % (", ".join(cols), table))


def rows(con, sql):
    try:
        return con.execute(sql).fetchall()
    except sqlite3.OperationalError:
        return []  # no such table: a new file with no schema yet


def main(path):
    version = tree_version()
    if not os.path.exists(path):
        return
    try:
        con = sqlite3.connect(path)
        print("format\t%d" % con.execute("PRAGMA user_version").fetchone()[0])
        for r in sorted(with_columns(con, "facts", ["hash", "nightly", "target", "outcome", "modules", "closure"], ["talon_version"]), key=lambda r: (r[0], r[1], r[2], r[5], r[3], r[4])):
            print("fact\t" + "\t".join(r[:6] + (norm(r[6], version),)))
        for r in sorted(with_columns(con, "pinned", ["tag", "target", "sha256", "source"], ["channel", "channel_source"])):
            print("pinned\t" + "\t".join(r))
        # Slice 215 (R-TF7): the rows of `share_queue` in the order of `seq`, as the word `queue` and the line of `Db.queue_line` (the 7 columns, `seq` first). No table: no line.
        for r in rows(con, "SELECT seq, hash, nightly, target, result, talon_version, queued_at FROM share_queue ORDER BY seq"):
            print("queue\t" + "\t".join(str(c) for c in r))
        # Slice 218 (R-SM4, R-TF7): the rows of `smoke` sorted by key, as the word `smoke` and the line of `Db.smoke_line`. No table: no line.
        for r in sorted(with_columns(con, "smoke", ["hash", "nightly", "target", "outcome"], ["talon_version"])):
            print("smoke\t" + "\t".join(r[:4] + (norm(r[4], version),)))
    except sqlite3.DatabaseError as e:
        print("error\t%s" % e)


main(sys.argv[1])
