# Slice 279a: change the short fixture hashes of the L0 tests to roc hash texts (A2: at least 32 base58 characters, no leading 1).
# The tests keep their meaning: each fixture name `<repo>x<version with x>` becomes `fake_hash(name)` (the same rule in Roc and here).
# Usage (once, in the repo root): python3 -I research/slice-279a/migrate_fixtures.py
import re, sys

A = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

def fake_hash(name):
    text = name.replace(".", "x").replace("0", "o").replace("l", "L")
    out = "2" * max(0, 32 - len(text)) + text
    assert all(c in A for c in out) and 32 <= len(out) <= 43, out
    return out

HELPER = '''# Slice 279a (R-ID5, Q658 (3)): the hash of a release URL is a roc hash text: at least 32 base58 characters, no leading `1`. A fixture hash is a readable name
# (`<repo>x<version with x>`) with `0` as `o` and `l` as `L` (not base58), after `2` characters up to 32. `research/slice-279a/migrate_fixtures.py` has the same rule.
fake_hash : Str -> Str
fake_hash = |name| {
	text = name.replace_each(".", "x").replace_each("0", "o").replace_each("l", "L")
	pad = "2".repeat(U64.minus_saturated(32, text.count_utf8_bytes()))
	"${pad}${text}"
}

'''

U_OLD = 'u = |repo, ver| "https://github.com/acme/${repo}/releases/download/${ver}/${repo}x${ver.replace_each(".", "x")}.tar.zst"'
U_NEW = 'u = |repo, ver| {\n\tfixture_hash = fake_hash("${repo}x${ver}")\n\t"https://github.com/acme/${repo}/releases/download/${ver}/${fixture_hash}.tar.zst"\n}'
P_OLD = 'p = |ver| "json/releases/download/${ver}/jsonx${ver.replace_each(".", "x")}.tar.zst"'
P_NEW = 'p = |ver| {\n\tfixture_hash = fake_hash("jsonx${ver}")\n\t"json/releases/download/${ver}/${fixture_hash}.tar.zst"\n}'
HASH_OF_OLD = 'hash_of = |repo, ver| "${repo}x${ver.replace_each(".", "x")}"'
HASH_OF_NEW = 'hash_of = |repo, ver| fake_hash("${repo}x${ver}")'
# A literal fixture hash in an expected text: `<repo>x<d>x<d>x<d>` (also `pfxx0x1x0`, where the repo is `pfx`).
LIT = re.compile(r'(?<![A-Za-z0-9])([a-z]+?)x(\d+)x(\d+)x(\d+)(?![A-Za-z0-9])')

def add_helper(s):
    # After the type line `<Name>Test :: [].{}` and its blank line.
    m = re.search(r'^[A-Za-z]+Test :: \[\]\.\{\}\n\n', s, re.M)
    assert m, "no type line"
    return s[:m.end()] + HELPER + s[m.end():]

def lit(m):
    return fake_hash(m.group(0))

def migrate(path, literals=True, extra=()):
    s = open(path).read()
    orig = s
    for a, b in ((U_OLD, U_NEW), (P_OLD, P_NEW), (HASH_OF_OLD, HASH_OF_NEW)) + tuple(extra):
        s = s.replace(a, b)
    if literals:
        s = LIT.sub(lit, s)
    if s != orig and "fake_hash = " not in s:
        s = add_helper(s)
    open(path, "w").write(s)
    print(path, "changed" if s != orig else "same")

if __name__ == "__main__":
    for f in sys.argv[1:]:
        migrate(f)
