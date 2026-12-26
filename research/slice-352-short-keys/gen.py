#!/usr/bin/env python3
"""Slice 352 (Design Q753): makes the L2 cases registry/q753-* from base runs of the code of 8b0f5172c.

A base case is an equivalent input that the code of 8b0f5172c runs correctly today: `install <name>@<range>` (the path of
`tln add`, with the one `?short=` request of R-AD34) or a key with the full name (the want path of slice 347). Measured on
2026-12-26: a short key must give the same Fx calls as the base, with the edits of each spec below (the `?short=` lines,
the talon.toml write). The human text of a key and the talon.toml lines are the TW24 proposals of docs/slices/352-short-keys.md.

Usage: gen.py <base cases dir> <base work root> <out cases dir> <tests/lib.sh>
"""
import os
import shutil
import subprocess
import sys

BASE, WORK, OUT, LIB = sys.argv[1:5]
GET = "$HOME/.cache/roc/talon/index/registry/http_127.0.0.1_9/get"
V1 = "fx/http/127.0.0.1%3A9/v1"


def short_lines(key, hexname):
    return [
        f"list_dirs {GET}",
        f"http_get http://127.0.0.1:9/v1/packages?short={key}",
        "  User-Agent: tln/<tln-version>",
        f"write_atomic {GET}/{hexname}.json {GET}/{hexname}.meta",
    ]


def copy_lines(hexname):
    return [f"list_dirs {GET}", f"read_files {GET}/{hexname}.meta {GET}/{hexname}.json"]


KNOWN = "e8cec20c87bf4932f25f45bfe0252fd9"  # /v1/packages?short=known
BOTH = "734a26bb3fc72e5702168411a3b22d88"  # /v1/packages?short=both
ONE_KNOWN = '{"matches":[{"matches":[{"first_log_index":1,"name":"acme/known","state":"active"}],"short":"known"}]}'


def runs_of(text):
    """Split calls.log into runs: each run starts at a line `args`."""
    runs, cur = [], None
    for line in text.splitlines():
        if line == "args":
            cur = []
            runs.append(cur)
        cur.append(line)
    return runs


def insert_after(run, anchor, lines):
    for i, line in enumerate(run):
        if line.startswith(anchor):
            return run[: i + 1] + lines + run[i + 1 :]
    raise SystemExit(f"anchor not found: {anchor}")


def read(p):
    with open(p) as f:
        return f.read()


def write(p, text):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(text)


def replace_all(text, pairs, where):
    for old, new in pairs:
        if old not in text:
            raise SystemExit(f"{where}: not found: {old!r}")
        text = text.replace(old, new)
    return text


def make(spec):
    name, base = spec["name"], spec["base"]
    b = os.path.join(BASE, "registry", base)
    d = os.path.join(OUT, "registry", name)
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(b, d, symlinks=True)
    shutil.rmtree(os.path.join(d, "expect"), ignore_errors=True)
    for rel, text in spec.get("given", {}).items():
        write(os.path.join(d, rel), text)
    for rel, text in spec.get("fixtures", {}).items():
        write(os.path.join(d, V1, rel), text)
        write(os.path.join(d, V1, rel + ".meta"), 'status 200\nheader content-type: application/json\nheader cache-control: max-age=60\nheader etag: "s1"\n')
    write(os.path.join(d, "fx/commands"), "".join(c + "\n" for c in spec["commands"]))
    write(os.path.join(d, "rules"), spec["rules"])
    # Expected files.
    e = os.path.join(d, "expect")
    os.makedirs(e)
    be = os.path.join(b, "expect")
    runs = runs_of(read(os.path.join(be, "calls.log")))
    for k, anchor, lines in spec.get("calls", []):
        runs[k] = insert_after(runs[k], anchor, lines)
    write(os.path.join(e, "calls.log"), "".join(line + "\n" for run in runs for line in run))
    base_cmds = read(os.path.join(b, "fx/commands")).splitlines()
    for f in ("stdout", "stderr"):
        p = os.path.join(be, f)
        text = read(p) if os.path.exists(p) else ""
        if f == "stdout":
            for old, new in zip(base_cmds, spec["commands"]):
                text = text.replace(f"== {old}\n", f"== {new}\n", 1)
        text = replace_all(text, spec.get(f, []), f"{name}/{f}")
        if text:
            write(os.path.join(e, f), text)
    shutil.copy(os.path.join(be, "exit"), os.path.join(e, "exit"))
    # tree.diff: the final dirs of the base work dir, with the files of the spec, against the given dirs of the new case.
    w = os.path.join(WORK, "registry_" + base)
    t = os.path.join(WORK, "gen352_" + name)
    shutil.rmtree(t, ignore_errors=True)
    os.makedirs(t)
    for part in ("orig", "home", "project"):
        shutil.copytree(os.path.join(w, part), os.path.join(t, part), symlinks=True)
    subprocess.run(["grep", "-rlZ", w, t], capture_output=True)
    for root, _, files in os.walk(t):
        for fn in files:
            p = os.path.join(root, fn)
            try:
                s = read(p)
            except UnicodeDecodeError:
                continue
            if w in s:
                write(p, s.replace(w, t))
    for rel, text in spec.get("given", {}).items():
        if rel.startswith("given/"):
            # The given file, before the command; a file that the command writes is in `final` below.
            write(os.path.join(t, "orig", rel[len("given/"):]), text)
            write(os.path.join(t, rel[len("given/"):]), text)
    for rel, text in spec.get("final", {}).items():
        write(os.path.join(t, rel), text)
    diff = subprocess.run(["bash", "-c", f'. "{LIB}"; tree_diff "{t}"'], capture_output=True, text=True).stdout
    write(os.path.join(e, "tree.diff"), diff)
    shutil.rmtree(t)


def cache_files(hexname, short, body):
    g = "home/.cache/roc/talon/index/registry/http_127.0.0.1_9/get"
    return {f"{g}/{hexname}.json": body, f"{g}/{hexname}.meta": f'url /v1/packages?short={short}\netag "s1"\nmax-age 60\n'}


F = "--no-check"
P1 = "--file p1/main.roc"
TOML_LINE = '$PROJECT/{p}/talon.toml: known = "^1.1"\n'
SPECS = [
    {
        "name": "q753-key-one",
        "base": "b-one",
        "given": {f"given/project/{p}/talon.toml": '[dependencies]\nknown = "^1.1"\n' for p in ("p1", "p2")},
        "commands": [f"install {F} --dry-run {P1}", f"install {F} {P1}", f"install {F} --dry-run {P1}", f"install {F} --json --file p2/main.roc"],
        "stdout": [
            (TOML_LINE.format(p="p1"), '$PROJECT/p1/talon.toml: known = "acme/known@^1.1" (was "^1.1")\n'),
            ('"toml":[{"path":"$PROJECT/p2/talon.toml","key":"known","value":"^1.1"}]', '"toml":[{"path":"$PROJECT/p2/talon.toml","key":"known","value":"acme/known@^1.1"}]'),
        ],
        "stderr": [(TOML_LINE.format(p="p2"), '$PROJECT/p2/talon.toml: known = "acme/known@^1.1" (was "^1.1")\n')],
        "final": {f"project/{p}/talon.toml": '[dependencies]\nknown = "acme/known@^1.1"\n' for p in ("p1", "p2")},
        "rules": """R-AD40 R-I8 R-I5 R-I2 R-AD3 R-AD34 R-AD35 R-SN1 R-J3 Q753 (slice 352, Design Q753 (1)): `talon.toml` has the short key `known = "^1.1"` that no header has, with a registry. The world of q748-override-key, with the `?short=known` answer of sn6-install-short-one (one match, acme/known).
Run 1 (`--dry-run`): one `GET /v1/packages?short=known` (no guard for it, R-RG4), `matched "known": acme/known`, then the want path of slice 347 (R-AP1 read, guard, the group with range `^1.1` in the closure query), `+ known: acme/known 1.1.0`, and the line `talon.toml: known = "acme/known@^1.1" (was "^1.1")`. Nothing is written.
Run 2: the same write: the header entry, and `talon.toml` gets the full name (Q753 (1)). The `?short=` answer is a kept copy (max-age 60).
Run 3: the second load: `nothing to change`, no `?short=` request (the key is a header alias now).
Run 4 (p2, `--json`): `data.toml` has the item with the full name; `data.written` has `talon.toml`.
RED before the slice: each run stops with exit 2 `'known' is a short name, and GitHub has no index of short names`, with no `?short=` request.
expect/: made by research/slice-352-short-keys/gen.py from the base `install known@^1.1` (the same Fx calls, measured), with the talon.toml lines of the TW24 proposal.
""",
    },
    {
        "name": "q753-override-one",
        "base": "b-ov3",
        "given": {f"given/project/{p}/talon.toml": '[overrides]\nknown = "^1.1"\n' for p in ("p1", "p2")},
        "commands": [f"install {F} --dry-run {P1}", f"install {F} {P1}", f"install {F} --dry-run --file p3/main.roc", f"install {F} --json --file p2/main.roc"],
        "stdout": [
            (TOML_LINE.format(p="p1"), '$PROJECT/p1/talon.toml: [overrides] known = "acme/known@^1.1" (was "^1.1")\n'),
            ('"toml":[{"path":"$PROJECT/p2/talon.toml","key":"known","value":"^1.1"}]', '"toml":[{"path":"$PROJECT/p2/talon.toml","table":"overrides","key":"known","value":"acme/known@^1.1"}]'),
        ],
        "stderr": [(TOML_LINE.format(p="p2"), '$PROJECT/p2/talon.toml: [overrides] known = "acme/known@^1.1" (was "^1.1")\n')],
        "final": {f"project/{p}/talon.toml": '[overrides]\nknown = "acme/known@^1.1"\n' for p in ("p1", "p2")},
        "rules": """R-AD40 R-I8 R-OV1 R-OV3 R-AD34 R-AD35 R-J3 Q753 (slice 352, Design Q753 (1), Q748 (5)): the short key is in `[overrides]` (`known = "^1.1"`), and no header has it. It takes the path of a `[dependencies]` key (R-I8).
Runs 1 and 2 (p1): `matched "known": acme/known`, `+ known: acme/known 1.1.0`, and the key gets the full name IN ITS OWN TABLE: `[overrides] known = "acme/known@^1.1"` (it does not move to `[dependencies]`: R-OV3 moves only a key that a write puts in `[dependencies]`). The line names the table: `talon.toml: [overrides] known = ...` (TW24).
Run 3 (p3): the state after the write (header entry 1.1.0, `[overrides] known = "acme/known@^1.1"`) loads, and `nothing to change` (green before the slice).
Run 4 (p2, `--json`): the `data.toml` item has the member `table` with the value `overrides` (only for a key of `[overrides]`, TW24).
RED before the slice: runs 1, 2 and 4 stop with exit 2 (the R-AD6 text).
expect/: research/slice-352-short-keys/gen.py, base `install known@^1.1` on `[overrides]` with an empty table.
""",
    },
    {
        "name": "q753-value-one",
        "base": "b-value",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nfoo = "known@^1.1"\n'},
        "commands": [f"install {F} --dry-run {P1}", f"install {F} {P1}", f"install {F} --dry-run {P1}"],
        "stdout": [('$PROJECT/p1/talon.toml: foo = "^1.1"\n', '$PROJECT/p1/talon.toml: foo = "acme/known@^1.1" (was "known@^1.1")\n')],
        "final": {"project/p1/talon.toml": '[dependencies]\nfoo = "acme/known@^1.1"\n'},
        "rules": """R-AD40 R-I8 R-I2 R-AD3 R-AD34 Q753 (slice 352, Design Q753 (1)): the short name is in the value: `foo = "known@^1.1"`. R-I2: it is `known@^1.1 --as foo`. The search sends `known`; the alias of the new entry is the key `foo`.
Run 1 (`--dry-run`): `matched "known": acme/known`, `+ foo: acme/known 1.1.0`, `talon.toml: foo = "acme/known@^1.1" (was "known@^1.1")`. Run 2: the write. Run 3: `nothing to change`.
RED before the slice: each run stops with exit 2 (the R-AD6 text), also run 3 (nothing was written).
expect/: research/slice-352-short-keys/gen.py, base `install known@^1.1 --as foo`.
""",
    },
    {
        "name": "q753-key-many",
        "base": "b-many",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nknown = "^1.1"\n'},
        "commands": [f"install {F} --dry-run {P1}"],
        "stderr": [
            ('"known" matches 2 packages:\n', '$PROJECT/p1/talon.toml:2: "known" matches 2 packages:\n'),
            ('tln: error[usage]: "known" matches 2 packages. Use a name from the list.\n', 'tln: error[usage]: $PROJECT/p1/talon.toml:2: "known" matches 2 packages. Write the full name of one of them in talon.toml: known = "<owner>/<repo>@^1.1".\n'),
        ],
        "rules": """R-I8 R-AD4 R-AD34 R-SN1 R-SN2 Q223 Q753 (slice 352): the short key `known = "^1.1"` has 2 matches (acme/known and zed/roc-known). Exit 2, the list as full names after the key and its line, nothing written, no closure query (R-I8: "it writes nothing").
RED before the slice: no `?short=` request, the R-AD6 text.
expect/: research/slice-352-short-keys/gen.py, base `install known` (the same calls), with the key texts of the TW24 proposal.
""",
    },
    {
        "name": "q753-key-none",
        "base": "b-none",
        "given": {"given/project/p1/talon.toml": '[dependencies]\npars = "^1"\n'},
        "commands": [f"install {F} --dry-run {P1}"],
        "stderr": [('tln: error[usage]: "pars" matches no indexed package. Use the full name (owner/repo).\n', 'tln: error[usage]: $PROJECT/p1/talon.toml:2: "pars" matches no indexed package. Write the full name in talon.toml: pars = "<owner>/<repo>@^1".\n')],
        "rules": """R-I8 R-AD5 R-AD34 R-SN5 Q223 Q753 (slice 352): the short key `pars = "^1"` has no match. One `?q=pars` read for the suggestions (R-SN5: display only), the `Similar names:` block, exit 2, no GitHub search (R-AD5), nothing written.
RED before the slice: no registry request, the R-AD6 text.
expect/: research/slice-352-short-keys/gen.py, base `install pars`.
""",
    },
    {
        "name": "q753-keys-two",
        "base": "b-two",
        "given": {"given/project/p1/talon.toml": '[dependencies]\npars = "^1"\nknown = "^1.1"\n'},
        "commands": [f"install {F} --dry-run {P1}"],
        "stderr": [
            ('"known" matches 2 packages:\n', '$PROJECT/p1/talon.toml:3: "known" matches 2 packages:\n'),
            ('2 short names are not identified: "pars", "known".', '2 short names are not identified: "pars" ($PROJECT/p1/talon.toml:2), "known" ($PROJECT/p1/talon.toml:3).'),
        ],
        "rules": """R-I8 R-AD34 R-AD4 R-AD5 Q223 Q753 (slice 352): 2 short keys that fail, in one request `?short=pars&short=known` (the order of the file, R-AD34: one request for all short names of the command). ONE stop with exit 2 that lists each key with its line (R-I8: "It lists each of these keys").
RED before the slice: no request, the R-AD6 text for `pars` only.
expect/: research/slice-352-short-keys/gen.py, base `install pars known`.
""",
    },
    {
        "name": "q753-name-and-key",
        "base": "b-namekey",
        "given": {"given/project/p1/talon.toml": '[dependencies]\npars = "^1"\n'},
        "commands": [f"install known@^1.1 {F} --dry-run {P1}"],
        "stderr": [('tln: error[usage]: "pars" matches no indexed package. Use the full name (owner/repo).\n', 'tln: error[usage]: $PROJECT/p1/talon.toml:2: "pars" matches no indexed package. Write the full name in talon.toml: pars = "<owner>/<repo>@^1".\n')],
        "rules": """R-AD34 R-I8 R-AD5 Q753 (slice 352, Design Q753 (2)): a short name on the command line (`known@^1.1`, one match) and a short key (`pars`, no match) go in ONE request, the command names first: `?short=known&short=pars`. The key fails, so the command stops with exit 2 and the key text; nothing is used (no `matched` line).
RED before the slice: `?short=known` only, the `matched` line, then the R-AD6 text for `pars`.
expect/: research/slice-352-short-keys/gen.py, base `install known@^1.1 pars`.
""",
    },
    {
        "name": "q753-key-offline",
        "base": "b-off2-key",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nknown = "^1.1"\n'},
        "commands": [f"install {F} --dry-run --offline {P1}"],
        "calls": [(0, "read_files $PROJECT/p1/main.roc $PROJECT/p1/talon.toml", copy_lines(KNOWN))],
        "stdout": [
            ("== install --no-check --dry-run --offline --file p1/main.roc\n", '== install --no-check --dry-run --offline --file p1/main.roc\nmatched "known": acme/known\n'),
            ("  + known: acme/known 1.1.0\n", '  + known: acme/known 1.1.0\n$PROJECT/p1/talon.toml: known = "acme/known@^1.1" (was "^1.1")\n'),
        ],
        "rules": """R-AD40 R-IX6 R-AD37 R-AD34 R-I8 R-DI12 Q205 Q753 (slice 352): `--offline` with a registry and kept copies of the `?short=known` answer and of the R-AP1 answer of acme/known (fx/mtimes: kept at 2026-10-14T15:00:00Z). The key uses the copy (R-IX6): `matched "known": acme/known`, then the offline path of a full-name want (Q748-2: `Index.new_entry` on the kept R-AP1 copy), `+ known: acme/known 1.1.0`, the talon.toml line (dry run), `index: cached at 2026-10-14T15:00:00Z`.
RED before the slice: exit 2 with the R-AD6 text (no copy read).
expect/: research/slice-352-short-keys/gen.py, base: the full-name key `known = "acme/known@^1.1"` offline, with the read of the `?short=` copy (the form of `install known@^1.1 --offline`) after the load.
""",
    },
    {
        "name": "q753-key-offline-none",
        "base": "b-offnone",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nknown = "^1.1"\n'},
        "commands": [f"install {F} --dry-run --offline {P1}"],
        "rules": """R-IX6 R-AD37 R-AD34 Q205 Q753 (slice 352): `--offline` with a registry and no kept `?short=` answer: exit 15, no request, the text of `ShortNames.lookup_via!` (`... has no kept answer for known. Run the command with no --offline.`).
RED before the slice: exit 2 with the R-AD6 text.
expect/: research/slice-352-short-keys/gen.py, base `install known --offline`.
""",
    },
    {
        "name": "q753-key-snapshot",
        "base": "b-snap",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nknown = "^1.1"\n'},
        "commands": [f"install {F} --dry-run --snapshot log:30 {P1}"],
        "stderr": [('tln: error[usage]: "known" matches no indexed package. Use the full name (owner/repo).\n', 'tln: error[usage]: $PROJECT/p1/talon.toml:2: "known" matches no indexed package. Write the full name in talon.toml: known = "<owner>/<repo>@^1.1".\n')],
        "rules": """R-SN4 R-I8 R-AD34 R-AD5 Q753 (slice 352): `--snapshot log:30`, and the only match of `known` has `first_log_index` 40. The client hides it (R-SN4: "So `tln install` of a short key gives the same match set at the same snapshot"), so the key has no match: the `?q=known` read (no hit), exit 2.
RED before the slice: no request, the R-AD6 text.
expect/: research/slice-352-short-keys/gen.py, base `install known --snapshot log:30`.
""",
    },
    {
        "name": "q753-limit",
        "base": "b-limit",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nk1 = "^1"\nk2 = "^1"\n'},
        "commands": ["install " + "".join(f"n{i} " for i in range(1, 50)) + f"{F} --dry-run {P1}"],
        "stderr": [("51 short names are over the limit of 50: use full names (owner/repo) or run 2 commands", "51 short names are over the limit of 50: use full names (owner/repo) in the command or in talon.toml, or run 2 commands")],
        "rules": """R-AD34 R-SN1 R-I8 Q204 Q753 (slice 352, Design Q753 (2)): 49 short names on the command line and 2 short keys: 51 values for one request. Exit 2 before any request, and the text names talon.toml too.
RED before the slice: the 49 names pass the limit, and the request `?short=n1&...&short=n49` is sent (no fake answer: exit 15, `the answer of the registry http://127.0.0.1:9 is not a short-name answer`).
expect/: research/slice-352-short-keys/gen.py, base `install n1 ... n51`.
""",
    },
    {
        "name": "q753-direct-keys",
        "base": "b-direct",
        "commands": [f"install {F} --dry-run --registry direct {P1}"],
        "stderr": [("tln: error[usage]: $PROJECT/p1/talon.toml:2: 'known' is a short name, and GitHub has no index of short names. Use the full name (owner/repo).\n",
                    "$PROJECT/p1/talon.toml:2: 'known' is a short name\n$PROJECT/p1/talon.toml:3: 'pars' is a short name\ntln: error[usage]: 2 keys of talon.toml are short names, and GitHub has no index of short names. Use the full name (owner/repo) of each.\n")],
        "rules": """R-AD6 R-I8 Q753 (slice 352, Design Q753 (3)): `--registry direct` and 2 short keys. One stop with exit 2 that lists each key with its line (R-I8: "It lists each of these keys"), no request. With 1 short key the text does not change (resolve/rs-failures run 5).
RED before the slice: only `known` is named, with the text of 1 key.
expect/: research/slice-352-short-keys/gen.py, base: the same input on the code of 8b0f5172c (the same calls: the stop is at the same place).
""",
    },
    {
        "name": "q753-key-prefixed",
        "base": "b-pref",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nboth = "^0.1"\n'},
        "fixtures": {"packages%3Fshort=both": '{"matches":[{"matches":[{"first_log_index":1,"name":"acme/both","state":"active"}],"short":"both"}]}'},
        "commands": [f"install {F} --dry-run {P1}"],
        "calls": [(0, "read_files $PROJECT/p1/main.roc $PROJECT/p1/talon.toml", short_lines("both", BOTH))],
        "stdout": [("== install --no-check --dry-run --file p1/main.roc\n", '== install --no-check --dry-run --file p1/main.roc\nmatched "both": acme/both\n')],
        "final": cache_files(BOTH, "both", '{"matches":[{"matches":[{"first_log_index":1,"name":"acme/both","state":"active"}],"short":"both"}]}'),
        "rules": """R-DI6 R-I8 R-AD34 R-AD35 Q748 Q753 (slice 352, Design Q753 (5)): the short key `both = "^0.1"` matches acme/both (the `?short=` answer has only `owner/repo` names). acme/both has only prefixed packages, so the key gets the stop of R-DI6 with the key text (Q748-3): `the key "both" names acme/both. acme/both ws-0.1.0 has only prefixed packages: acme/both/ws. Name one of them.` Exit 2, nothing written. The world of q748-want-prefixed.
RED before the slice: no request, the R-AD6 text.
expect/: research/slice-352-short-keys/gen.py, base: the full-name key `both = "acme/both@^0.1"` (q748-want-prefixed run 3), with the `?short=both` lines after the load.
""",
    },
    {
        "name": "q753-key-stale",
        "base": "b-stale",
        "given": {f"given/project/{p}/talon.toml": '[dependencies]\nkn = "known@^1.0"\n' for p in ("p1", "dry")},
        "fixtures": {"packages%3Fshort=known": ONE_KNOWN},
        "commands": [f"install {F} --dry-run {P1}", f"install --rename-keys {F} {P1}", f"install {F} --dry-run {P1}"],
        "calls": [
            (0, "read_files $PROJECT/p1/main.roc $PROJECT/p1/talon.toml", short_lines("known", KNOWN)),
            (1, "read_files $PROJECT/p1/main.roc $PROJECT/p1/talon.toml", copy_lines(KNOWN)),
        ],
        "stdout": [
            ("== install --no-check --dry-run --file p1/main.roc\nexit 13\n", '== install --no-check --dry-run --file p1/main.roc\nmatched "known": acme/known\nexit 13\n'),
            ("$PROJECT/p1/talon.toml: key kn -> known\n", 'matched "known": acme/known\n$PROJECT/p1/talon.toml: kn = "acme/known@^1.0" (was "known@^1.0")\n$PROJECT/p1/talon.toml: key kn -> known\n'),
        ],
        "final": dict({"project/p1/talon.toml": '[dependencies]\nknown = "acme/known@^1.0"\n'}, **cache_files(KNOWN, "known", ONE_KNOWN)),
        "rules": """R-AD40 R-I8 R-NI1 R-EC13 R-AD34 Q753 (slice 352, Design Q753 (6), (1)): the header has acme/known 1.0.0 as `known`, and `talon.toml` has `kn = "known@^1.0"` (a short name in the value). The match is acme/known, a group that the header has under another alias: the stale-key table of R-I8.
Run 1 (non-interactive, no `--yes`): `matched "known": acme/known`, the report `talon.toml: key "kn" is "acme/known", which the header names "known"`, exit 13, nothing written.
Run 2 (`--rename-keys`): the key is renamed, and the value gets the full name of the match (Q753 (1)): `kn = "acme/known@^1.0" (was "known@^1.0")`, then `key kn -> known`. No header change.
Run 3: `nothing to change`.
RED before the slice: each run stops with exit 2 (the R-AD6 text), also run 3 (nothing was written).
expect/: research/slice-352-short-keys/gen.py, base: the full-name key `kn = "acme/known@^1.0"`, with the `?short=known` lines after the load (run 2: the kept copy).
""",
    },
    {
        "name": "q753-key-guard",
        "base": "b-guard",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nknown = "^1.1"\n', "fx/hooks": 'after-probes\t1\tproject/p1/talon.toml\t"^1.1"\t"^1.2"\n'},
        "commands": [f"install {P1}"],
        "final": {"project/p1/talon.toml": '[dependencies]\nknown = "^1.2"\n'},
        "rules": """R-AD40 R-CC7 R-EC17 Q753 (slice 352, Design Q753 (1)): the short key `known = "^1.1"` that the command rewrites to the full name is a span that Talon changes. An editor changes its value during the first probe (`fx/hooks`: `"^1.1"` to `"^1.2"`). `install` then writes no project file (no header entry, no full name) and stops with exit 17. The model is q751-move-guard.
RED before the slice: exit 2 with the R-AD6 text, before any probe.
expect/: research/slice-352-short-keys/gen.py, base: `install known@^1.1` with the key `known = "^1.0"` and the same hook on `"^1.0"` (slice 351: one entry, the selector rewrites the key; the same Fx calls and the same exit 17), on the code of ca7eb4bb9.
""",
    },
    {
        "name": "q753-key-repeat",
        "base": "b-repeat",
        "given": {"given/project/p1/talon.toml": '[dependencies]\nKnown = "^1"\n'},
        "commands": [f"install known@^1.1 {F} --dry-run {P1}"],
        "rules": """R-AD34 R-SN1 R-I8 R-I9 R-AD39 Q753 (slice 352, Design Q753 (7), Q352-7): the command name `known@^1.1` and the short key `Known = "^1"` are the same short name (no letter case, as the match). The one request sends it ONCE, in the place of the first (`?short=known`), and it counts once for the limit of 50. Both use that answer: one `matched "known": acme/known` line (one line for each value sent, TW24). The key then names the group of the new name under another alias: the stop of R-AD39 row 3 (R-I9), exit 2, nothing written.
RED before the slice: the `matched` line, then exit 2 with the R-AD6 text for `Known`.
expect/: research/slice-352-short-keys/gen.py, base: the same command with the full-name key `Known = "acme/known@^1"` on the code of ca7eb4bb9 (the same calls: one `?short=known`, then the same stop).
""",
    },
]

if __name__ == "__main__":
    only = set(sys.argv[5:])
    for s in SPECS:
        if not only or s["name"] in only:
            make(s)
            print("made", s["name"])
