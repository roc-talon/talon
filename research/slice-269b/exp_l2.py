#!/usr/bin/env python3
"""Slice 269b test agent: writes the INTENDED expect/ files of the 269b L2 cases (the behaviour of the slice, not of the code of today).
The calls of the parts that do not change (start, registry read, consent, download, extract, compat check, .talon.json, default) are copied from
registry/cv1-roc-default and logproof/lp17-compiler. The new parts are marked NEW in this file. tree.diff is made with `tree_diff` of tests/lib.sh.
Usage (repo root): python3 -I research/slice-269b/exp_l2.py <case> ...
"""
import json, os, shutil, subprocess, sys

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
FAKE = "b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78"
REG = "http://127.0.0.1:9"
IDX = "$HOME/.cache/roc/talon/index/registry/http_127.0.0.1_9/toolchains.json"
DB = "$HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1"
UA = "  User-Agent: tln/0.0.2"
CURL = "curl --fail --location --silent --show-error --proto =https,http --proto-redir =https --retry 2 --connect-timeout 30 --output"
TMPHEX = "0123456789abcdef"


def start(h="$HOME", tty=True):
    out = ["args", "env_all"]
    if tty:
        out.append("tty")
        out.append(f"read_files {h}/.config/talon/config.toml")
    out += ["env_all", "clock", "platform", f"read_files {h}/.config/talon/config.toml"]
    return out


def registry_read(h="$HOME", after=0, rows=3, write=True):
    out = [f"list_dirs {h}/.cache/roc/toolchains", f"read_files {IDX.replace('$HOME', h)}", f"http_get {REG}/v1/toolchains?after={after}", UA]
    if write:
        out.append(f"write_atomic {IDX.replace('$HOME', h)}")
    if rows:
        out += [f"db_query {DB.replace('$HOME', h)} pinned={rows}", f"db_write {DB.replace('$HOME', h)} pinned={rows}"]
    return out


def github_tag(repo, tag):
    # NEW (Q647, RQ9 (a)): one request by the tag of the named id; no list, no paging, no cache page. `programs gh` is the token lookup of each GitHub read today.
    return ["programs gh", f"http_get https://api.github.com/repos/{repo}/releases/tags/{tag}", UA]


def seen_read(h="$HOME"):
    # NEW (R-CV6, B9): the check of the first-seen row of the named compiler (a changed sha256 is exit 16 before any prompt, as for a list).
    return [f"db_query {DB.replace('$HOME', h)} pinned=1"]


def seen_write(h="$HOME"):
    # NEW (R-CV6, B9; ri2: no row without consent): the first-seen row, source github-digest, after the consent and before the download.
    return [f"db_write {DB.replace('$HOME', h)} pinned=1"]


def install(id_, asset, url, h="$HOME", ask=None, default=False, exe="roc", seen=True, windows=False):
    t = f"{h}/.cache/roc/toolchains"
    tmp = f"{t}/{id_}.{TMPHEX}.tmp"
    out = []
    if ask:
        out.append(f'ask "{ask}"')
    if seen:
        out += seen_write(h)
    out += [f"lock {t}/{id_} nowait: held", f"list_dirs {t}", "random", "programs curl wget", f"make_dirs {tmp}",
            "spawn_all limit=8", f"  job - {CURL} {tmp}/{asset} {url}", f"sha256_file {tmp}/{asset}", "spawn_all limit=1"]
    out.append(f"  job - tar -xf {tmp}/{asset} -C {tmp} --strip-components=1")
    out.append(f"delete {tmp}/{asset}")
    if not windows:
        out += ["spawn_all limit=1", f"  job - chmod 0755 {tmp}/{exe}"]
    out += [f"list_dirs {h}/.cache/roc",
            f"write_atomic {h}/.cache/roc/talon/tmp/{TMPHEX}/empty.roc", "spawn_all limit=1",
            f"  job {h}/.cache/roc/talon/tmp/{TMPHEX} {tmp}/{exe} check {h}/.cache/roc/talon/tmp/{TMPHEX}/empty.roc",
            f"list_dirs {h}/.cache/roc", f"delete {h}/.cache/roc/talon/tmp/{TMPHEX}", f"write_atomic {tmp}/.talon.json",
            f"lock {h}/.config/talon/config.toml nowait: held", f"read_files {h}/.config/talon/config.toml"]
    if default:
        out += [f"read_files {h}/.config/talon/config.toml", f"write_atomic {h}/.config/talon/config.toml"]
    out += [f"unlock {h}/.config/talon/config.toml", f"rename {tmp} {t}/{id_}", f"unlock {t}/{id_}"]
    return out


def installed_again(h="$HOME"):
    return start(h) + [f"list_dirs {h}/.cache/roc/toolchains", f"lock {h}/.config/talon/config.toml nowait: held", f"read_files {h}/.config/talon/config.toml", f"unlock {h}/.config/talon/config.toml"]


def talon_json(id_, url, published, typed=None, now="2026-12-02T12:00:00Z", sha=FAKE):
    return json.dumps({"format": 1, "id": id_, "url": url, "sha256": sha, "sha256_source": "github-digest", "typed": typed or id_, "compat": None, "installed_at": now, "published_at": published}, separators=(",", ":")) + "\n"


def tsv(rows):
    # Db.file_text (cli/lib/Db.roc): the pinned rows are sorted by (tag, target) in byte order (269b dispute D1).
    rows = sorted(rows, key=lambda r: (r[0].encode(), r[1].encode()))
    return "format\t1\n" + "".join(f"pinned\t{t}\t{g}\t{s}\t{src}\n" for (t, g, s, src) in rows)


REG_ROWS = [(f"nightly-2026-10-{d}", "linux_x86_64", FAKE, "registry") for d in ["12-2664a27", "13-91fa0c2", "17-601b54c"]]


def tree(c, changes, given="given/home"):
    """changes: {relative path under home: text or None (deleted)}. Returns the tree.diff text."""
    w = os.path.join(ROOT, ".tmp/slice-269b/tree", os.path.basename(c))
    shutil.rmtree(w, ignore_errors=True)
    os.makedirs(w)
    src = os.path.join(c, given)
    for d in ["orig/home", "home"]:
        if os.path.isdir(src):
            shutil.copytree(src, os.path.join(w, d))
        else:
            os.makedirs(os.path.join(w, d))
    os.makedirs(os.path.join(w, "orig/project")); os.makedirs(os.path.join(w, "project"))
    subprocess.run(["bash", "-c", f'. tests/lib.sh; decode_names "{w}"'], check=True)
    for rel, text in changes.items():
        p = os.path.join(w, "home", rel)
        if text is None:
            os.remove(p)
            continue
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write(text)
    return subprocess.run(["bash", "-c", f'. tests/lib.sh; tree_diff "{w}"'], capture_output=True, text=True, check=True).stdout


def write(c, stdout, stderr, calls, tree_text, exit_code="0"):
    e = os.path.join(c, "expect")
    os.makedirs(e, exist_ok=True)
    for name, text in [("stdout", stdout), ("stderr", stderr), ("calls.log", "\n".join(calls) + "\n"), ("tree.diff", tree_text), ("exit", exit_code + "\n")]:
        p = os.path.join(e, name)
        if text == "" and name != "tree.diff" and name != "exit":
            if os.path.exists(p):
                os.remove(p)
            continue
        with open(p, "w") as f:
            f.write(text)


def note(id_, repo):
    return f"note: {id_} is not in the registry log: it comes from https://github.com/{repo}/releases/tag/{id_} and only its GitHub digest is checked."


def compat_warn(id_):
    return f"warning: the compat id of {id_} is not known: roc check touched no compat dir"


U010 = "https://github.com/roc-lang/roc/releases/download/0.1.0/roc-linux_x86_64-0.1.0.tar.gz"
P010 = "2026-11-30T02:25:48Z"


def ri1(c):
    a = "roc-linux_x86_64-0.1.0.tar.gz"
    calls = start() + registry_read() + github_tag("roc-lang/roc", "0.1.0") + seen_read() + install("0.1.0", a, U010, ask="Download 1 compiler, 95.0 MB: 0.1.0? [Y/n] ", default=True)
    calls += installed_again()
    h2 = "$HOME2"
    calls += start(h2, tty=False) + registry_read(h2) + github_tag("roc-lang/roc", "0.1.0") + seen_read(h2) + install("0.1.0", a, U010, h=h2)
    stdout = ("== roc install 0.1.0\ninstalled 0.1.0\n0.1.0 is now the default compiler\nexit 0\n"
              "== roc install 0.1.0\n0.1.0 is already installed\nexit 0\n"
              "== roc install 0.1.0 --json --yes env:HOME={w}/home2\n"
              '{"schema":1,"command":"roc install","ok":true,"data":{"id":"0.1.0","path":"$HOME2/.cache/roc/toolchains/0.1.0","installed":true,"default":false,"compiler":{"source":"github","in_log":false}},"error":null}\n'
              "exit 0\n")
    stderr = "\n".join([note("0.1.0", "roc-lang/roc"), compat_warn("0.1.0"), note("0.1.0", "roc-lang/roc"), "downloading 0.1.0 (95.0 MB)", compat_warn("0.1.0"), "installed 0.1.0"]) + "\n"
    t = ".cache/roc/toolchains/0.1.0"
    rows = json.loads(open(os.path.join(c, "fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0")).read())["toolchains"]
    td = tree(c, {
        ".cache/roc/talon/compat.tsv": tsv(REG_ROWS + [("0.1.0", "linux_x86_64", FAKE, "github-digest")]),
        ".cache/roc/talon/index/registry/http_127.0.0.1_9/toolchains.json": json.dumps({"format": 1, "rows": rows}, separators=(",", ":")) + "\n",
        f"{t}/.talon.json": talon_json("0.1.0", U010, P010),
        f"{t}/LICENSE": "fake", f"{t}/legal_details": "fake", f"{t}/roc": "fake",
        ".config/talon/config.toml": 'registry = "http://127.0.0.1:9"\nshare = true\ndefault-roc = "0.1.0"\n',
    })
    write(c, stdout, stderr, calls, td)


CASE_FUNCS = {"roc/ri1-install-unlisted": ri1}


def runs_of(c, n):
    """The calls of run n (from 1) of the expect/calls.log that is on disk now (a guard run kept from the UPDATE=1 output, read by the test agent)."""
    lines = open(os.path.join(c, "expect/calls.log")).read().rstrip("\n").split("\n")
    idx = [i for i, l in enumerate(lines) if l == "args"] + [len(lines)]
    return lines[idx[n - 1]:idx[n]]


def reg_tree(c, extra_rows=(), files=None):
    rows = json.loads(open(os.path.join(c, "fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0")).read())["toolchains"]
    ch = {
        ".cache/roc/talon/compat.tsv": tsv(REG_ROWS + list(extra_rows)),
        ".cache/roc/talon/index/registry/http_127.0.0.1_9/toolchains.json": json.dumps({"format": 1, "rows": rows}, separators=(",", ":")) + "\n",
    }
    ch.update(files or {})
    return tree(c, ch)


def ri2(c):
    calls = start() + registry_read() + github_tag("roc-lang/roc", "0.1.0") + seen_read() + ['ask "Download 1 compiler, 95.0 MB: 0.1.0? [Y/n] "']
    write(c, "== roc install 0.1.0\nexit 13\n", note("0.1.0", "roc-lang/roc") + "\ntln: error[consent]: 0.1.0 is not installed. Nothing was downloaded.\n", calls, reg_tree(c))


def ri3(c):
    a = "roc-linux_x86_64-0.1.0.tar.gz"
    real = "40f3e43f762dbf18597201739a6f645badcd05edbf9ea353805c5453a9336cfd"
    t = "$HOME/.cache/roc/toolchains"
    tmp = f"{t}/0.1.0.{TMPHEX}.tmp"
    calls = start() + registry_read() + github_tag("roc-lang/roc", "0.1.0") + seen_read() + seen_write() + [
        f"lock {t}/0.1.0 nowait: held", f"list_dirs {t}", "random", "programs curl wget", f"make_dirs {tmp}", "spawn_all limit=8",
        f"  job - {CURL} {tmp}/{a} {U010}", f"sha256_file {tmp}/{a}", f"delete {tmp} $HOME/.cache/roc/talon/tmp/{TMPHEX}", f"unlock {t}/0.1.0"]
    stderr = "\n".join([note("0.1.0", "roc-lang/roc"), "downloading 0.1.0 (95.0 MB)", f"tln: error[integrity]: sha256 of 0.1.0 differs: expected {real}, got {FAKE}. Talon deleted the download."]) + "\n"
    write(c, "== roc install 0.1.0 --yes\nexit 16\n", stderr, calls, reg_tree(c, [("0.1.0", "linux_x86_64", real, "github-digest")]))


def ri4(c):
    guard = runs_of(c, 2)
    calls = start() + registry_read() + github_tag("roc-lang/roc", "0.1.0") + seen_read() + guard
    ch = "c" * 64
    stderr = "\n".join([
        f"tln: error[integrity]: the sha256 of 0.1.0 for linux_x86_64 changed: first seen {ch} (github-digest), now {FAKE} (github-digest). Talon does not use this compiler. Select another compiler.",
        f"tln: error[integrity]: the sha256 of nightly-2026-10-13-91fa0c2 for linux_x86_64 changed: first seen {ch} (github-digest), now {FAKE} (registry). Talon does not use this compiler. Select another compiler."]) + "\n"
    stdout = "== roc install 0.1.0 --yes\nexit 16\n== roc install nightly-2026-10-13-91fa0c2 --yes env:HOME={w}/home2\nexit 16\n"
    # The row of 0.1.0 stays as it was (no write): R-CV6.
    rows = json.loads(open(os.path.join(c, "fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0")).read())["toolchains"]
    td = tree(c, {
        ".cache/roc/talon/compat.tsv": "format\t1\npinned\t0.1.0\tlinux_x86_64\t" + ch + "\tgithub-digest\n" + "".join(f"pinned\t{t}\t{g}\t{s}\t{src}\n" for (t, g, s, src) in REG_ROWS),
        ".cache/roc/talon/index/registry/http_127.0.0.1_9/toolchains.json": json.dumps({"format": 1, "rows": rows}, separators=(",", ":")) + "\n",
    })
    write(c, stdout, stderr, calls, td)


def ri7(c):
    n = "nightly-2026-11-30-67e986d"
    a = "roc_nightly-linux_x86_64-2026-11-30-67e986d.tar.gz"
    u = f"https://github.com/roc-lang/nightlies/releases/download/{n}/{a}"
    calls = start() + registry_read() + github_tag("roc-lang/nightlies", n) + seen_read() + install(n, a, u, default=True)
    stdout = f"== roc install {n} --yes\ninstalled {n}\n{n} is now the default compiler\nexit 0\n"
    stderr = "\n".join([note(n, "roc-lang/nightlies"), f"downloading {n} (92.5 MB)", compat_warn(n)]) + "\n"
    t = f".cache/roc/toolchains/{n}"
    td = reg_tree(c, [(n, "linux_x86_64", FAKE, "github-digest")], {
        f"{t}/.talon.json": talon_json(n, u, "2026-11-30T22:42:36Z"),
        f"{t}/LICENSE": "fake", f"{t}/legal_details": "fake", f"{t}/roc": "fake",
        ".config/talon/config.toml": 'registry = "http://127.0.0.1:9"\nshare = true\ndefault-roc = "nightly-2026-11-30-67e986d"\n',
    })
    write(c, stdout, stderr, calls, td)


WIN_CMD = "roc install 0.1.0 --yes env:LOCALAPPDATA=C:/AppData/Local env:APPDATA=C:/AppData/Roaming"


def win_start():
    cfg = "C:/AppData/Roaming\\talon/config.toml"
    # R-ST10: on Windows DelFlow.sweep! runs before args! in each start.
    return ["env_all", "list_dirs C:/AppData/Local\\talon/bin", "args", "env_all", "tty", f"read_files {cfg}", "env_all", "clock", "platform", f"read_files {cfg}"]


def win_reg(pins=3):
    L = "C:/AppData/Local\\roc"
    idx = f"{L}/talon/index/registry/http_127.0.0.1_9/toolchains.json"
    db = f"{L}/talon/compat.db busy_ms=5000 format=1"
    out = [f"list_dirs {L}/toolchains", f"read_files {idx}", f"http_get {REG}/v1/toolchains?after=0", UA, f"write_atomic {idx}"]
    # The 3 rows are for linux_x86_64: none is for the host, so no pin row and no db call (as today, run 4 of registry/cv1-roc-default has only linux rows).
    return out


def ri16(c):
    L = "C:/AppData/Local\\roc"
    a = "roc-windows_x86_64-0.1.0.zip"
    u = f"https://github.com/roc-lang/roc/releases/download/0.1.0/{a}"
    calls = win_start() + win_reg() + github_tag("roc-lang/roc", "0.1.0") + [f"db_query {L}/talon/compat.db busy_ms=5000 format=1 pinned=1"]
    body = install("0.1.0", a, u, h="C:/AppData/Local\\roc__H", default=True, exe="roc.exe", windows=True)
    # install() writes $HOME-style paths; map them to the Windows roots of the case.
    fix = lambda l: l.replace("C:/AppData/Local\\roc__H/.cache/roc", L).replace("C:/AppData/Local\\roc__H/.config/talon", "C:/AppData/Roaming\\talon").replace(".cache/roc/talon/compat.db", "talon/compat.db")
    body = [fix(l) for l in body]
    body = [l.replace(f"db_write C:/AppData/Local\\roc__H/talon/compat.db", f"db_write {L}/talon/compat.db") for l in body]
    calls += body
    stdout = f"== {WIN_CMD}\ninstalled 0.1.0\n0.1.0 is now the default compiler\nexit 0\n"
    stderr = "\n".join([note("0.1.0", "roc-lang/roc"), "downloading 0.1.0 (92.9 MB)", compat_warn("0.1.0")]) + "\n"
    rows = json.loads(open(os.path.join(c, "fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0")).read())["toolchains"]
    t = "AppData/Local\\roc/toolchains/0.1.0"
    td = tree(c, {
        "AppData/Local\\roc/talon/compat.tsv": tsv([("0.1.0", "windows_x86_64", FAKE, "github-digest")]),
        "AppData/Local\\roc/talon/index/registry/http_127.0.0.1_9/toolchains.json": json.dumps({"format": 1, "rows": rows}, separators=(",", ":")) + "\n",
        f"{t}/.talon.json": talon_json("0.1.0", u, P010),
        f"{t}/LICENSE": "fake", f"{t}/legal_details": "fake", f"{t}/roc.exe": "fake",
        "AppData/Roaming\\talon/config.toml": 'registry = "http://127.0.0.1:9"\nshare = true\ndefault-roc = "0.1.0"\n',
    })
    write(c, stdout, stderr, calls, td)


def ri17(c):
    calls = win_start() + win_reg() + github_tag("roc-lang/roc", "0.1.0")
    rows = json.loads(open(os.path.join(c, "fx/http/127.0.0.1%3A9/v1/toolchains%3Fafter=0")).read())["toolchains"]
    td = tree(c, {"AppData/Local\\roc/talon/index/registry/http_127.0.0.1_9/toolchains.json": json.dumps({"format": 1, "rows": rows}, separators=(",", ":")) + "\n"})
    write(c, f"== {WIN_CMD}\nexit 2\n", "tln: error[usage]: 0.1.0 has no asset for windows_arm64\n", calls, td)


CASE_FUNCS.update({
    "roc/ri2-install-unlisted-no-consent": ri2,
    "roc/ri3-digest-mismatch": ri3,
    "roc/ri4-first-seen-other": ri4,
    "registry/ri7-named-nightly-unlisted": ri7,
    "roc/ri16-windows-zip": ri16,
    "roc/ri17-no-asset-windows-arm64": ri17,
})


def ri9(c):
    # 269b dispute D3: the expected files of ri9 now follow proxy/px2-install (no compat warning in the proxy, default-roc written by R-SO24).
    # They were taken with UPDATE=1 from the 269b code and read. This function gives the old form: do not run it again for ri9.
    a = "roc-linux_x86_64-0.1.0.tar.gz"
    run1 = runs_of(c, 1)
    head = runs_of(c, 2)  # today's run 2 is the start of the intended run 2 (up to the read of path-roc.json)
    t = "$HOME/.cache/roc/toolchains"
    run2 = head + ["clock", "platform", "read_files $HOME/.config/talon/config.toml", f"list_dirs {t}"] + github_tag("roc-lang/roc", "0.1.0") + seen_read() + install("0.1.0", a, U010) + [
        f"write_atomic {t}/0.1.0/.last-use", "canonical $HOME/.cache $HOME/.cache/roc", f"exec {t}/0.1.0/roc check p1/main.roc",
        "  env XDG_CACHE_HOME=$HOME/.cache", "  env ROC_CACHE_DIR=$HOME/.cache/roc", "  env TALON_IN_PROXY=1"]
    run3 = runs_of(c, 3)[:14] + [f"write_atomic {t}/0.1.0/.last-use", "canonical $HOME/.cache $HOME/.cache/roc", f"exec {t}/0.1.0/roc check p1/main.roc",
        "  env XDG_CACHE_HOME=$HOME/.cache", "  env ROC_CACHE_DIR=$HOME/.cache/roc", "  env TALON_IN_PROXY=1"]
    stdout = "== @roc check p1/main.roc env:CI=true\nexit 13\n== @roc check p1/main.roc env:CI=true env:TALON_AUTO_INSTALL=yes\nexit 0\n== @roc check p1/main.roc\nexit 0\n"
    stderr = "\n".join(["tln: error[consent]: the compiler 0.1.0 (the roc: entry of the header) is not installed. Run: tln roc install 0.1.0, or set TALON_AUTO_INSTALL=yes.", "downloading 0.1.0 (95.0 MB)", compat_warn("0.1.0")]) + "\n"
    tt = ".cache/roc/toolchains/0.1.0"
    old = open(os.path.join(c, "expect/tree.diff")).read()
    td = tree(c, {
        ".cache/roc/talon/compat.tsv": tsv([("0.1.0", "linux_x86_64", FAKE, "github-digest")]),
        ".cache/roc/talon/projects.json": '{"format":1,"projects":[{"path":"$PROJECT/p1/main.roc","last_use":1792670400}]}\n',
        f"{tt}/.talon.json": talon_json("0.1.0", U010, P010, now="2026-10-22T12:00:00Z"),
        f"{tt}/.last-use": "2026-10-22T12:00:00Z\n",
        f"{tt}/LICENSE": "fake", f"{tt}/legal_details": "fake", f"{tt}/roc": "fake",
    })
    write(c, stdout, stderr, run1 + run2 + run3, td)


CASE_FUNCS["proxy/ri9-pin-release"] = ri9

for n in sys.argv[1:]:
    CASE_FUNCS[n](os.path.join(CASES, n))
