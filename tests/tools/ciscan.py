#!/usr/bin/env python3
"""Static checks of the CI workflow files (slice 018b, TW28). No third-party module.

Usage: python3 -I ciscan.py <check> <repo root>
Checks: yaml fast nightly pin portable release (slice 052). Prints one line `FAIL: <reason>` for each problem.
Exit code 0 when there is no problem, else 1.

The workflows cannot run in the test run (no remote, no runner). So these checks read the files.
The reader below parses the YAML subset that the workflow files must use (docs/slices/018b-ci-jobs.md,
"Shape of the workflow files"): block mappings and sequences, plain and quoted scalars, one-line
flow lists, `{}`, and block scalars (`|`, `>`). Anchors, aliases, tags, multi-line plain scalars
and a flow mapping with keys are errors: that is a rule of the shape, so a file stays easy to read.
If PyYAML is importable, `yaml` also runs its parser on each file.
"""
import glob
import os
import re
import sys


class YamlError(Exception):
    pass


def unquote(s):
    if s[0] == "'":
        return s[1:-1].replace("''", "'")
    return s[1:-1]


def cut_comment(v):
    """Remove a trailing comment of a value. A quoted value ends at its closing quote."""
    v = v.strip()
    if v.startswith("#"):
        return ""
    if v[:1] in ("'", '"'):
        q = v[0]
        i = 1
        while i < len(v):
            if v[i] == q:
                if q == "'" and v[i + 1:i + 2] == "'":
                    i += 2
                    continue
                break
            if v[i] == "\\" and q == '"':
                i += 1
            i += 1
        if i >= len(v):
            raise YamlError("unclosed quote: " + v)
        return v[:i + 1]
    m = re.search(r"\s#", v)
    return v[:m.start()].strip() if m else v


def scalar(v, no):
    v = cut_comment(v)
    if v == "":
        return None
    if v[0] in "&*!%@`":
        raise YamlError("line %d: anchor, alias, tag or reserved start is not in the subset: %s" % (no, v))
    if v[0] in ("'", '"'):
        return unquote(v)
    if v == "{}":
        return {}
    if v[0] == "{":
        raise YamlError("line %d: a flow mapping with keys is not in the subset" % no)
    if v[0] == "[":
        if v[-1] != "]":
            raise YamlError("line %d: a flow list must end on the same line" % no)
        inner = v[1:-1].strip()
        return [scalar(x, no) or "" for x in inner.split(",")] if inner else []
    return v


KEY = re.compile(r"""^("[^"]*"|'[^']*'|[^\s:#'"\[\]{}\-][^:]*|-[^\s:][^:]*):(?:\s+(.*))?$""")


class Reader:
    def __init__(self, text):
        self.raw = text.split("\n")
        self.i = 0
        for n, line in enumerate(self.raw, 1):
            ind = re.match(r"[ \t]*", line).group(0)
            if "\t" in ind:
                raise YamlError("line %d: tab in indentation" % n)
        if text.startswith("---") or "\n---" in text:
            raise YamlError("document markers are not in the subset")

    def peek(self):
        """Index of the next line that is not blank and not a comment, or None."""
        j = self.i
        while j < len(self.raw):
            s = self.raw[j].strip()
            if s and not s.startswith("#"):
                return j
            j += 1
        return None

    def indent(self, j):
        return len(self.raw[j]) - len(self.raw[j].lstrip(" "))

    def block(self, indent):
        j = self.peek()
        if j is None or self.indent(j) != indent:
            raise YamlError("line %d: bad indent" % ((j or 0) + 1))
        self.i = j
        if self.raw[j].lstrip().startswith("- ") or self.raw[j].strip() == "-":
            return self.seq(indent)
        return self.map(indent)

    def seq(self, indent):
        out = []
        while True:
            j = self.peek()
            if j is None or self.indent(j) != indent or not (self.raw[j].lstrip().startswith("- ") or self.raw[j].strip() == "-"):
                if j is not None and self.indent(j) > indent:
                    raise YamlError("line %d: unexpected indent" % (j + 1))
                return out
            line = self.raw[j]
            rest = line.lstrip()[1:].lstrip(" ")
            inner = indent + (len(line.lstrip()) - len(rest))
            if rest == "" or rest.startswith("#"):
                self.i = j + 1
                k = self.peek()
                if k is None or self.indent(k) <= indent:
                    out.append(None)
                else:
                    out.append(self.block(self.indent(k)))
            elif KEY.match(rest):
                self.raw[j] = " " * inner + rest
                self.i = j
                out.append(self.map(inner))
            else:
                self.i = j + 1
                out.append(scalar(rest, j + 1))

    def map(self, indent):
        out = {}
        while True:
            j = self.peek()
            if j is None:
                return out
            ind = self.indent(j)
            if ind < indent:
                return out
            if ind > indent:
                raise YamlError("line %d: unexpected indent (a multi-line plain scalar?)" % (j + 1))
            text = self.raw[j][ind:]
            if text.startswith("- ") or text == "-":
                return out
            m = KEY.match(text.rstrip())
            if not m:
                raise YamlError("line %d: not a key: %s" % (j + 1, text))
            key = m.group(1)
            if key[0] in ("'", '"'):
                key = unquote(key)
            if key in out:
                raise YamlError("line %d: duplicate key %s" % (j + 1, key))
            rest = m.group(2)
            self.i = j + 1
            rest = cut_comment(rest) if rest is not None else ""
            if rest[:1] in ("|", ">"):
                out[key] = self.literal(indent, rest)
            elif rest == "":
                k = self.peek()
                if k is not None and self.indent(k) > indent:
                    out[key] = self.block(self.indent(k))
                elif k is not None and self.indent(k) == indent and self.raw[k].lstrip().startswith("- "):
                    out[key] = self.seq(indent)
                else:
                    out[key] = None
            else:
                out[key] = scalar(rest, j + 1)

    def literal(self, indent, head):
        lines = []
        while self.i < len(self.raw):
            line = self.raw[self.i]
            if line.strip() and self.indent(self.i) <= indent:
                break
            lines.append(line)
            self.i += 1
        while lines and not lines[-1].strip():
            lines.pop()
        sizes = [len(x) - len(x.lstrip(" ")) for x in lines if x.strip()]
        cut = min(sizes) if sizes else 0
        body = [x[cut:] for x in lines]
        return ("\n".join(body) if head[0] == "|" else " ".join(x.strip() for x in body)) + ("" if head.endswith("-") else "\n")


def load(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    r = Reader(text)
    j = r.peek()
    if j is None:
        raise YamlError("empty file")
    doc = r.block(r.indent(j))
    if r.peek() is not None:
        raise YamlError("line %d: text after the document" % (r.peek() + 1))
    try:
        import yaml  # optional second parser
    except ImportError:
        return doc
    try:
        yaml.safe_load(text)
    except yaml.YAMLError as e:
        raise YamlError("PyYAML: %s" % e)
    return doc


# --- helpers over the parsed workflow ---
def jobs(doc):
    j = doc.get("jobs") if isinstance(doc, dict) else None
    return j if isinstance(j, dict) else {}


def steps(job):
    s = job.get("steps") if isinstance(job, dict) else None
    return [x for x in s if isinstance(x, dict)] if isinstance(s, list) else []


def env_of(*nodes):
    out = {}
    for n in nodes:
        e = n.get("env") if isinstance(n, dict) else None
        if isinstance(e, dict):
            out.update({k: str(v) for k, v in e.items()})
    return out


TEST_SH = re.compile(r"^[ \t]*((?:[A-Za-z_][A-Za-z_0-9]*=\S*[ \t]+)*)scripts/test\.sh[ \t]*(.*)$", re.M)


def test_runs(doc):
    """Yield (job name, job, index, step, inline env, argument text) for each step that runs scripts/test.sh."""
    for name, job in jobs(doc).items():
        for n, st in enumerate(steps(job)):
            for m in TEST_SH.finditer(str(st.get("run", ""))):
                inline = dict(a.split("=", 1) for a in m.group(1).split())
                yield name, job, n, st, inline, m.group(2).strip()


def shell_of(job, st):
    d = job.get("defaults")
    d = d.get("run") if isinstance(d, dict) else None
    return st.get("shell") or (d.get("shell") if isinstance(d, dict) else None)


def triggers(doc):
    on = doc.get("on")
    if isinstance(on, dict):
        return set(on)
    if isinstance(on, list):
        return set(on)
    return {on} if on else set()


def matrix_include(job):
    s = job.get("strategy")
    m = s.get("matrix") if isinstance(s, dict) else None
    inc = m.get("include") if isinstance(m, dict) else None
    return [x for x in inc if isinstance(x, dict)] if isinstance(inc, list) else []


def workflow(root, name, fails):
    p = os.path.join(root, ".github", "workflows", name)
    if not os.path.isfile(p):
        fails.append("%s is missing" % os.path.relpath(p, root))
        return None
    try:
        return load(p)
    except YamlError as e:
        fails.append("%s: %s" % (name, e))
        return None


def cache_steps(doc):
    for name, job in jobs(doc).items():
        for st in steps(job):
            if str(st.get("uses", "")).startswith("actions/cache"):
                w = st.get("with") if isinstance(st.get("with"), dict) else {}
                yield name, str(w.get("path", "")), str(w.get("key", "")), w


# --- the checks ---
def check_yaml(root, fails):
    files = sorted(glob.glob(os.path.join(root, ".github", "workflows", "*.y*ml")))
    names = [os.path.basename(f) for f in files]
    for need in ("ci.yml", "nightly.yml"):
        if need not in names:
            fails.append(".github/workflows/%s is missing" % need)
    for f in files:
        n = os.path.basename(f)
        try:
            doc = load(f)
        except YamlError as e:
            fails.append("%s: %s" % (n, e))
            continue
        if not isinstance(doc, dict):
            fails.append("%s: the top level is not a mapping" % n)
            continue
        for k in ("name", "on", "permissions", "jobs"):
            if k not in doc:
                fails.append("%s: top-level key %s is missing" % (n, k))
        perm = doc.get("permissions")
        if not (isinstance(perm, dict) and perm.get("contents") == "read"):
            fails.append("%s: permissions must be `contents: read` (least privilege)" % n)
        if not jobs(doc):
            fails.append("%s: no job" % n)
        for jn, job in jobs(doc).items():
            if "runs-on" not in job:
                fails.append("%s: job %s has no runs-on" % (n, jn))
            if not re.fullmatch(r"\d+", str(job.get("timeout-minutes", ""))):
                fails.append("%s: job %s has no timeout-minutes (a number)" % (n, jn))
            if not steps(job):
                fails.append("%s: job %s has no steps" % (n, jn))
            for st in steps(job):
                u = st.get("uses")
                if u is None and "run" not in st:
                    fails.append("%s: job %s has a step with no uses and no run" % (n, jn))
                if u is not None and not u.startswith("./") and not re.search(r"@(v\d+(\.\d+){0,2}|[0-9a-f]{40})$", u):
                    fails.append("%s: action %s is not pinned (a major tag `@v<N>` or a 40 digit sha)" % (n, u))


def check_fast(root, fails):
    doc = workflow(root, "ci.yml", fails)
    if doc is None:
        return
    for t in ("push", "pull_request"):
        if t not in triggers(doc):
            fails.append("ci.yml: no `%s` trigger" % t)
    runs = list(test_runs(doc))
    if not runs:
        fails.append("ci.yml: no step runs scripts/test.sh")
    got = {}
    for name, job, n, st, inline, args in runs:
        if job.get("runs-on") != "${{ matrix.os }}":
            fails.append("ci.yml: job %s must have `runs-on: ${{ matrix.os }}`" % name)
        if args != "${{ matrix.steps }}":
            fails.append("ci.yml: job %s runs `scripts/test.sh %s`, it must pass `${{ matrix.steps }}`" % (name, args))
        if shell_of(job, st) != "bash":
            fails.append("ci.yml: job %s: the test step needs `shell: bash` (the default on Windows is PowerShell)" % name)
        env = env_of(doc, job, st)
        env.update(inline)
        for v in ("OPT", "SLOW", "NET", "REAL_ROC"):
            if v in env:
                fails.append("ci.yml: job %s sets %s: the fast set has no such variable (TW20, TW25, TW27)" % (name, v))
        inc = matrix_include(job)
        for e in inc:
            got[str(e.get("os", "")).split("-")[0]] = e.get("steps")
    # TW35: Linux runs all steps. macOS runs the CLI steps and w0 (the default list of scripts/test.sh without w1, wbuild and w2). Windows runs check fmt l0 w0.
    for osn, want in (("ubuntu", ""), ("macos", "check fmt l0 l2 l3 w0 selftest l1"), ("windows", "check fmt l0 w0")):
        if osn not in got:
            fails.append("ci.yml: the matrix (include) has no %s entry" % osn)
        elif (got[osn] or "") != want:
            fails.append("ci.yml: matrix steps of %s are `%s`, must be `%s`" % (osn, got[osn] or "", want))
    # Linux: bubblewrap for the network cut of L3 (tests/lib.sh netoff). Ubuntu 24.04 blocks user namespaces by default.
    lin = [st for job in jobs(doc).values() for st in steps(job) if "Linux" in str(st.get("if", ""))]
    if not any("bubblewrap" in str(s.get("run", "")) and "apparmor_restrict_unprivileged_userns=0" in str(s.get("run", "")) for s in lin):
        fails.append("ci.yml: no step `if: runner.os == 'Linux'` that installs bubblewrap and sets kernel.apparmor_restrict_unprivileged_userns=0")


def check_nightly(root, fails):
    doc = workflow(root, "nightly.yml", fails)
    if doc is None:
        return
    on = doc.get("on")
    sched = on.get("schedule") if isinstance(on, dict) else None
    crons = [x.get("cron") for x in sched if isinstance(x, dict)] if isinstance(sched, list) else []
    if not crons or not all(isinstance(c, str) and len(c.split()) == 5 for c in crons):
        fails.append("nightly.yml: `on.schedule` needs a list with `cron: <5 fields>`")
    for t in ("workflow_dispatch",):
        if t not in triggers(doc):
            fails.append("nightly.yml: no `%s` trigger (the merge run by hand)" % t)
    for t in ("push", "pull_request"):
        if t in triggers(doc):
            fails.append("nightly.yml: has a `%s` trigger: the nightly run is not for each change" % t)
    runs = list(test_runs(doc))
    if not runs:
        fails.append("nightly.yml: no step runs scripts/test.sh")
    for name, job, n, st, inline, args in runs:
        env = env_of(doc, job, st)
        env.update(inline)
        for k, v in (("OPT", "speed"), ("SLOW", "1"), ("NET", "1"), ("REAL_ROC", "1")):
            if env.get(k) != v:
                fails.append("nightly.yml: job %s must set %s=%s for scripts/test.sh (got %s)" % (name, k, v, env.get(k)))
        if "GITHUB_TOKEN" not in env and "GH_TOKEN" not in env:
            fails.append("nightly.yml: job %s must give GITHUB_TOKEN to the test step (the net cases call api.github.com, R-RG3)" % name)
        if args:
            fails.append("nightly.yml: job %s runs `scripts/test.sh %s`: the nightly run has all steps" % (name, args))
        if not str(job.get("runs-on", "")).startswith("ubuntu"):
            fails.append("nightly.yml: job %s must run on ubuntu" % name)
    for name, path, key, w in cache_steps(doc):
        if ".work/cache" in path:
            fails.append("nightly.yml: job %s caches the roc package cache: the nightly run must download the packages again (R-FE6)" % name)


def check_pin(root, fails):
    script = os.path.join(root, "scripts", "get-roc.sh")
    env_sh = open(os.path.join(root, "scripts", "env.sh"), encoding="utf-8").read()
    pinned = re.findall(r"nightly-\d{4}-\d{2}-\d{2}-[0-9a-f]+", env_sh)
    # Slice 288: ROC_TAG is a release tag (semver, `0.1.0`) or a nightly tag.
    m = re.search(r"^ROC_TAG=\$\{ROC_TAG:-(nightly-\d{4}-\d{2}-\d{2}-[0-9a-f]+|\d+\.\d+\.\d+)\}$", env_sh, re.M)
    if not m:
        fails.append("scripts/env.sh: no line `ROC_TAG=${ROC_TAG:-<release, such as 0.1.0, or nightly-<date>-<sha>>}`")
    elif m.group(1) != "0.1.0":
        fails.append("scripts/env.sh: ROC_TAG is %s, the pin is 0.1.0 (docs/slices/PLAN.md)" % m.group(1))
    # Slice 101 (TW28, R-WH13): a second tag, ROC_TAG_WORKER, for worker/ (the nightly of the platform release).
    mw = re.search(r"^ROC_TAG_WORKER=\$\{ROC_TAG_WORKER:-(nightly-\d{4}-\d{2}-\d{2}-[0-9a-f]+)\}$", env_sh, re.M)
    if not mw:
        fails.append("scripts/env.sh: no line `ROC_TAG_WORKER=${ROC_TAG_WORKER:-nightly-<date>-<sha>}`")
    # Each nightly tag is in the text once, in its own line: ROC_TAG (when it is a nightly) and ROC_TAG_WORKER.
    want_n = 1 + (1 if m and m.group(1).startswith("nightly-") else 0)
    if len(pinned) != want_n:
        fails.append("scripts/env.sh: the nightly tags must be in the text %d time(s) (ROC_TAG if it is a nightly, and ROC_TAG_WORKER), found %d" % (want_n, len(pinned)))
    roc_line = re.search(r"^ROC=\$\{ROC:-(.*)\}$", env_sh, re.M)
    if not roc_line or not re.search(r"\$\{?ROC_TAG\}?", roc_line.group(1)):
        fails.append("scripts/env.sh: the default of ROC must use $ROC_TAG")
    elif m and env_sh.index("ROC_TAG=") > roc_line.start():
        fails.append("scripts/env.sh: ROC_TAG must be set before the ROC line")
    if not os.path.isfile(script):
        fails.append("scripts/get-roc.sh is missing")
    else:
        t = open(script, encoding="utf-8").read()
        if not os.access(script, os.X_OK):
            fails.append("scripts/get-roc.sh is not executable")
        if t.split("\n", 1)[0] != "#!/usr/bin/env bash":
            fails.append("scripts/get-roc.sh: the first line must be `#!/usr/bin/env bash`")
        for word in ("env.sh", "ROC_TAG", "roc-lang/nightlies", "linux_x86_64", "macos_apple_silicon", "windows_x86_64", "sha256", "digest"):
            if word not in t:
                fails.append("scripts/get-roc.sh does not mention %s" % word)
        if re.search(r"nightly-\d{4}-", t):
            fails.append("scripts/get-roc.sh has a literal nightly tag: the tag comes from scripts/env.sh only")
    for name in ("ci.yml", "nightly.yml"):
        doc = workflow(root, name, fails)
        if doc is None:
            continue
        p = os.path.join(root, ".github", "workflows", name)
        text = open(p, encoding="utf-8").read()
        if re.search(r"nightly-\d{4}-", text):
            fails.append("%s: a literal nightly tag: the tag comes from scripts/env.sh only" % name)
        for bad in ("cloudflare-workers", ".cache/nightlies"):
            if bad in text:
                fails.append("%s: uses %s, a local path that CI does not have" % (name, bad))
        run_idx = {}
        for jn, job in jobs(doc).items():
            ss = steps(job)
            # Exception (slice 276): the job `install` of ci.yml tests install.sh and install.ps1 only. It needs no Roc compiler, so it has no get-roc step. Every other job is checked.
            if name == "ci.yml" and jn == "install":
                continue
            get = [n for n, s in enumerate(ss) if re.search(r"scripts/get-roc\.sh", str(s.get("run", "")))]
            if not get:
                fails.append("%s: job %s has no step that runs scripts/get-roc.sh" % (name, jn))
                continue
            body = str(ss[get[0]].get("run", ""))
            if "GITHUB_ENV" not in body or not re.search(r"\bROC=", body):
                fails.append("%s: job %s: the get-roc step must write ROC=<path> to $GITHUB_ENV" % (name, jn))
            tags = [n for n, s in enumerate(ss) if "ROC_TAG" in str(s.get("run", "")) and "GITHUB_ENV" in str(s.get("run", ""))]
            if not tags:
                fails.append("%s: job %s: no step writes ROC_TAG (from scripts/env.sh) to $GITHUB_ENV" % (name, jn))
            for n, st in enumerate(ss):
                if re.search(r"^\s*(?:\w+=\S*\s+)*scripts/test\.sh", str(st.get("run", "")), re.M) and n < get[0]:
                    fails.append("%s: job %s runs the tests before get-roc" % (name, jn))
        binc = [(n, p, k, w) for n, p, k, w in cache_steps(doc) if "nightlies" in p]
        if not binc:
            fails.append("%s: no cache step for the roc binary (path with `nightlies`)" % name)
        for n, p, k, w in cache_steps(doc):
            if "runner.os" not in k:
                fails.append("%s: cache key `%s` has no runner.os" % (name, k))
        for n, p, k, w in binc:
            if "env.ROC_TAG" not in k or "restore-keys" in w:
                fails.append("%s: the roc binary cache key must have env.ROC_TAG and no restore-keys (another tag must not restore)" % name)
        if name == "ci.yml":
            pk = [(n, p, k, w) for n, p, k, w in cache_steps(doc) if ".work/cache" in p]
            if not pk:
                fails.append("ci.yml: no cache step for the roc package cache (path `.work/cache/roc`)")
            for n, p, k, w in pk:
                if "hashFiles(" not in k and "steps." not in k:
                    fails.append("ci.yml: the package cache key needs a hash of the header URLs (hashFiles or a step output)")


def check_portable(root, fails):
    shells = sorted(set(glob.glob(os.path.join(root, "scripts", "*.sh")) + glob.glob(os.path.join(root, "tests", "*.sh")) +
                        glob.glob(os.path.join(root, "tests", "commands", "*.sh")) + glob.glob(os.path.join(root, "tests", "tools", "*.sh"))))
    for f in shells:
        t = open(f, encoding="utf-8").read()
        rel = os.path.relpath(f, root)
        first = t.split("\n", 1)[0]
        if re.search(r"\bmapfile\b|\breadarray\b|\bdeclare -A\b", t) and first != "#!/usr/bin/env bash":
            fails.append("%s: uses bash 4 features, the first line must be `#!/usr/bin/env bash` (macOS /bin/bash is 3.2), found `%s`" % (rel, first))
        if re.search(r"\|\s*bc\b|\$\(\s*bc\b", t):
            fails.append("%s: uses bc (Git Bash on Windows has none): use awk" % rel)
    doc = workflow(root, "ci.yml", fails)
    if doc is None:
        return
    mac = [st for job in jobs(doc).values() for st in steps(job) if "macOS" in str(st.get("if", ""))]
    body = "\n".join(str(s.get("run", "")) for s in mac)
    if "brew install" not in body:
        fails.append("ci.yml: no step `if: runner.os == 'macOS'` with `brew install`")
    for pkg in ("bash", "coreutils", "findutils", "diffutils"):
        if not re.search(r"brew install[^\n]*\b%s\b" % pkg, body):
            fails.append("ci.yml: the macOS step does not install %s (the scripts need GNU tools)" % pkg)
    if "GITHUB_PATH" not in body or "gnubin" not in body:
        fails.append("ci.yml: the macOS step must put the gnubin dirs and brew bash first on PATH (GITHUB_PATH)")


TARGETS = {"x64musl": "tln-x64musl", "arm64musl": "tln-arm64musl", "x64mac": "tln-x64mac", "arm64mac": "tln-arm64mac", "x64win": "tln-x64win.exe"}
OS_OF = {"x64musl": "ubuntu", "arm64musl": "ubuntu", "x64mac": "macos", "arm64mac": "macos", "x64win": "windows"}


def check_release(root, fails, path=None):
    """The release workflow (slice 052, R-IS1, R-IS2, R-S1, R-HF10, R-SE13). `path` is another file (the control rows of the self-test)."""
    name = "release.yml"
    if path is None:
        doc = workflow(root, name, fails)
        text_path = os.path.join(root, ".github", "workflows", name)
    else:
        text_path = path
        try:
            doc = load(path)
        except (OSError, YamlError) as e:
            fails.append("%s: %s" % (os.path.basename(path), e))
            return
    if doc is None:
        return
    text = open(text_path, encoding="utf-8").read()
    # Trigger: the push of a tag `v...` only. No branch, no pull request, no dispatch (a run by hand has no tag), no schedule.
    on = doc.get("on")
    push = on.get("push") if isinstance(on, dict) else None
    if not (isinstance(on, dict) and set(on) == {"push"} and isinstance(push, dict) and set(push) == {"tags"}):
        fails.append("%s: `on` must be `push` with `tags` only (no branches, no pull_request, no schedule, no workflow_dispatch)" % name)
    else:
        tags = push["tags"]
        if not (isinstance(tags, list) and tags and all(isinstance(x, str) and x.startswith("v") for x in tags)):
            fails.append("%s: `on.push.tags` must be a list of patterns that start with `v` (a release tag is v<X.Y.Z>)" % name)
    perm = doc.get("permissions")
    if not (isinstance(perm, dict) and perm == {"contents": "read"}):
        fails.append("%s: the top-level permissions must be `contents: read` only" % name)
    # No other target, no arm64win (R-HF10), no literal nightly tag, no local path of the platform repository (TW28).
    if "arm64win" in text:
        fails.append("%s: names arm64win: Talon ships the 5 targets of basic-cli, and basic-cli has no arm64win (R-HF10, R-IS2)" % name)
    if re.search(r"nightly-\d{4}-", text):
        fails.append("%s: a literal nightly tag: the tag comes from scripts/env.sh only (TW28)" % name)
    if "cloudflare-workers" in text or ".cache/nightlies" in text:
        fails.append("%s: uses a local path (cloudflare-workers, .cache/nightlies) that CI does not have (TW28)" % name)
    js = jobs(doc)
    if set(js) != {"build", "publish"}:
        fails.append("%s: the jobs must be `build` and `publish` (found %s)" % (name, sorted(js)))
        return
    # build: one entry for each of the 5 targets, on the system that can link it (research/release-targets/linux-cross.txt: Linux links the musl targets only; macOS and Windows need their own linker libraries)
    b = js["build"]
    if str(b.get("runs-on", "")).replace(" ", "") != "${{matrix.os}}":
        fails.append("%s: job build must run on `${{ matrix.os }}`" % name)
    bperm = b.get("permissions")
    if bperm not in (None, {"contents": "read"}):
        fails.append("%s: job build must not have more than `contents: read` (it runs the build, it does not publish)" % name)
    inc = matrix_include(b)
    got = {}
    for e in inc:
        got[str(e.get("target"))] = e
    if sorted(got) != sorted(TARGETS) or len(inc) != len(TARGETS):
        fails.append("%s: the build matrix must have one entry for each of %s (found %s)" % (name, sorted(TARGETS), sorted(got)))
    for tg, asset in TARGETS.items():
        e = got.get(tg)
        if e is None:
            continue
        if e.get("asset") != asset:
            fails.append("%s: target %s must have `asset: %s` (R-IS2), found %s" % (name, tg, asset, e.get("asset")))
        if not str(e.get("os", "")).startswith(OS_OF[tg]):
            fails.append("%s: target %s must build on %s-* (found %s)" % (name, tg, OS_OF[tg], e.get("os")))
    d = b.get("defaults")
    d = d.get("run") if isinstance(d, dict) else None
    if not (isinstance(d, dict) and d.get("shell") == "bash"):
        fails.append("%s: job build needs `defaults.run.shell: bash` (the default shell on Windows is PowerShell)" % name)
    bs = steps(b)
    runs = [str(s.get("run", "")) for s in bs]
    if not any("actions/checkout" in str(s.get("uses", "")) for s in bs):
        fails.append("%s: job build has no actions/checkout step" % name)
    get = [n for n, r in enumerate(runs) if "scripts/get-roc.sh" in r]
    tag = [n for n, r in enumerate(runs) if "ROC_TAG" in r and "GITHUB_ENV" in r]
    if not get or not tag:
        fails.append("%s: job build must write ROC_TAG to $GITHUB_ENV (from scripts/env.sh) and run scripts/get-roc.sh, as ci.yml does (TW28)" % name)
    guard = [n for n, r in enumerate(runs) if "cli/lib/Help.roc" in r and "GITHUB_REF_NAME" in r]
    if not guard or "exit 1" not in runs[guard[0]]:
        fails.append("%s: job build needs a guard step that reads Help.version from cli/lib/Help.roc, compares it with $GITHUB_REF_NAME (v<version>) and stops with `exit 1` (Q-V)" % name)
    build = [n for n, r in enumerate(runs) if re.search(r"\bbuild\b", r) and "cli/main.roc" in r]
    if not build:
        fails.append("%s: job build has no `roc build ... cli/main.roc` step" % name)
    else:
        r = runs[build[0]]
        for need in ("--target=${{ matrix.target }}", "--output=${{ matrix.asset }}", "--opt=speed"):
            if need not in r:
                fails.append("%s: the build step must have %s" % (name, need))
        if guard and build[0] < guard[0]:
            fails.append("%s: the guard step must run before the build step" % name)
        if get and build[0] < max(get + tag):
            fails.append("%s: the build step runs before the compiler is installed" % name)
    up = [s for s in bs if str(s.get("uses", "")).startswith("actions/upload-artifact@")]
    if not up or "matrix.asset" not in str((up[0].get("with") or {}).get("path", "")) or "matrix.target" not in str((up[0].get("with") or {}).get("name", "")):
        fails.append("%s: job build must upload the asset (`actions/upload-artifact@v<N>` with name `${{ matrix.target }}` and path `${{ matrix.asset }}`)" % name)
    # publish: the one job with write rights. It sums, attests and releases the 5 binaries and the 2 scripts (R-IS1, R-IS2, R-S1).
    p = js["publish"]
    need = p.get("needs")
    if need != "build" and need != ["build"]:
        fails.append("%s: job publish must need build" % name)
    if not str(p.get("runs-on", "")).startswith("ubuntu"):
        fails.append("%s: job publish must run on ubuntu (sha256sum, gh)" % name)
    if p.get("permissions") != {"contents": "write", "id-token": "write", "attestations": "write"}:
        fails.append("%s: job publish needs exactly `contents: write`, `id-token: write` and `attestations: write` (the release and the attestation)" % name)
    ps = steps(p)
    pr = [str(s.get("run", "")) for s in ps]
    use = [str(s.get("uses", "")) for s in ps]
    def at(pred):
        for n, s in enumerate(ps):
            if pred(s, str(s.get("run", "")), str(s.get("uses", ""))):
                return n
        return None
    i_co = at(lambda s, r, u: u.startswith("actions/checkout@"))
    i_dl = at(lambda s, r, u: u.startswith("actions/download-artifact@"))
    i_test = at(lambda s, r, u: "install/test.sh" in r)
    i_sum = at(lambda s, r, u: "sha256sum" in r and "sha256sums.txt" in r)
    i_att = at(lambda s, r, u: u.startswith("actions/attest-build-provenance@"))
    i_rel = at(lambda s, r, u: "gh release create" in r)
    for label, i in (("actions/checkout", i_co), ("actions/download-artifact", i_dl), ("a run of install/test.sh (the scripts are tested before they are released)", i_test),
                     ("a step that writes sha256sums.txt with sha256sum", i_sum), ("actions/attest-build-provenance", i_att), ("`gh release create`", i_rel)):
        if i is None:
            fails.append("%s: job publish has no step for %s" % (name, label))
    if None not in (i_co, i_dl, i_test, i_sum, i_att, i_rel) and not (i_co < i_dl and i_dl < i_sum and i_sum < i_att and i_att < i_rel and i_test < i_rel):
        fails.append("%s: job publish must go in this order: checkout, download, sha256sums.txt, attestation, release (and install/test.sh before the release)" % name)
    if i_att is not None and "tln-" not in str((ps[i_att].get("with") or {}).get("subject-path", "")):
        fails.append("%s: the attestation `subject-path` must name the tln-* binaries (`gh attestation verify` of install.sh checks the binary, R-S1)" % name)
    if i_rel is not None:
        r = pr[i_rel]
        for word in ("sha256sums.txt", "install/install.sh", "install/install.ps1", "tln-", "--verify-tag"):
            if word not in r:
                fails.append("%s: the `gh release create` step must name %s (the assets are the 5 binaries, sha256sums.txt, install.sh and install.ps1: R-IS1, R-IS2)" % (name, word))
        if "GH_TOKEN" not in str((ps[i_rel].get("env") or {})) and "GH_TOKEN" not in r:
            fails.append("%s: the `gh release create` step needs GH_TOKEN in its env" % name)
    if i_sum is not None and "tln-" not in pr[i_sum]:
        fails.append("%s: the sha256sums.txt step must sum the tln-* files" % name)


def check_compatbot(root, fails):
    """Slice 223 (Registry R-MX1, R-MX15, R-MX17, R-TP7, R-TP2, R-TP17): .github/workflows/compat-bot.yml. The file name is part of BOT_WORKFLOW_REF, so it is checked by name."""
    name = "compat-bot.yml"
    doc = workflow(root, name, fails)
    if doc is None:
        return
    if triggers(doc) != {"schedule", "workflow_dispatch"}:
        fails.append("%s: the triggers must be `schedule` and `workflow_dispatch` only (R-TP7: the Worker accepts only these event names)" % name)
    perm = doc.get("permissions")
    if perm != {"contents": "read"}:
        fails.append("%s: the top-level permissions must be exactly `contents: read`" % name)
    js = jobs(doc)
    # Slice 229 (Design Q606): the job `bot` (one Linux runner, R-MX10, R-MX15, read-only, has the OIDC token) and the job `stats` (commits the stats, no OIDC token).
    if set(js) != {"bot", "stats"}:
        fails.append("%s: two jobs, `bot` and `stats` (Q606), found %s" % (name, sorted(js)))
        return
    jn, job = "bot", js["bot"]
    if not str(job.get("runs-on", "")).startswith("ubuntu"):
        fails.append("%s: job %s must run on ubuntu (one Linux runner, R-MX10)" % (name, jn))
    if job.get("permissions") != {"contents": "read", "id-token": "write"}:
        fails.append("%s: job %s needs exactly `contents: read` and `id-token: write` (the OIDC token of R-TP2, and no right to write)" % (name, jn))
    text = open(os.path.join(root, ".github", "workflows", name), encoding="utf-8").read()
    if "secrets." in text:
        fails.append("%s: the bot uses no secret: the token is the OIDC token (R-TP2)" % name)
    if "cloudflare-workers/" in text:
        fails.append("%s: a workflow never uses a path of cloudflare-workers/ (TW28)" % name)
    # Slice 223, Q577 (R-MX18 item 11): the details of the workflow.
    if "'43 4 * * *'" not in text and '"43 4 * * *"' not in text:
        fails.append("%s: the schedule must be the cron `43 4 * * *`" % name)
    on = doc.get("on")
    wd = on.get("workflow_dispatch") if isinstance(on, dict) else None
    ins = wd.get("inputs") if isinstance(wd, dict) else None
    if not (isinstance(ins, dict) and "tags" in ins):
        fails.append("%s: workflow_dispatch needs the input `tags`" % name)
    if "inputs.tags" not in text:
        fails.append("%s: the run of `bot` must get ${{ inputs.tags }} as its operands" % name)
    if str(job.get("if", "")).strip() != "github.repository == 'roc-talon/talon'":
        fails.append("%s: the job needs `if: github.repository == 'roc-talon/talon'`" % name)
    if str(job.get("timeout-minutes", "")) != "120":
        fails.append("%s: the job needs timeout-minutes: 120" % name)
    conc = doc.get("concurrency")
    if not (isinstance(conc, dict) and conc.get("group") == "compat-bot" and str(conc.get("cancel-in-progress")).lower() == "false"):
        fails.append("%s: concurrency must be group `compat-bot` with `cancel-in-progress: false`" % name)
    if env_of(job).get("TALON_AUTO_INSTALL") != "yes":
        fails.append("%s: the env of the job needs TALON_AUTO_INSTALL: yes (the compiler of a probe is a required download)" % name)
    if "GITHUB_TOKEN" in text:
        fails.append("%s: no GITHUB_TOKEN: the GitHub list is read with no token (Q567)" % name)
    if "TALON_REGISTRY" not in str(env_of(doc, job)):
        fails.append("%s: the env of the job must set TALON_REGISTRY (the audience of the token is the registry base URL, R-TP17)" % name)
    ss = steps(job)
    run = [str(s.get("run", "")) for s in ss]
    def at(word):
        for n, r in enumerate(run):
            if word in r:
                return n
        return None
    i_get = at("scripts/get-roc.sh")
    i_tln = at("cli/main.roc")
    i_bot = at("bot/main.roc")
    i_run = None
    for n, r in enumerate(run):
        if re.search(r"^[ \t]*bot(\s|$)", r, re.M):
            i_run = n
    for label, i in (("an install of the compiler with scripts/get-roc.sh", i_get), ("a build of cli/main.roc (tln, for the probes)", i_tln), ("a build of bot/main.roc", i_bot), ("a step that runs `bot`", i_run)):
        if i is None:
            fails.append("%s: job %s has no step for %s" % (name, jn, label))
    if None not in (i_get, i_tln, i_bot, i_run) and not (i_get < i_tln and i_get < i_bot and max(i_tln, i_bot) < i_run):
        fails.append("%s: the steps must go in this order: the compiler, the builds, the run of `bot`" % name)
    if i_run is not None:
        e = env_of(doc, job, ss[i_run])
        if "TALON_REGISTRY" not in e:
            fails.append("%s: the step that runs `bot` has no TALON_REGISTRY" % name)
        if "GH_TOKEN" in env_of(ss[i_run]) or "GH_TOKEN" in run[i_run]:
            fails.append("%s: the step that runs `bot` has no GH_TOKEN" % name)
    # Slice 229 (Design Q606): the stats. The bot job stays read-only, sets COMPAT_STATS_DIR and gives the files as an Actions artifact. The job `stats` commits them to the branch `compat-stats`.
    if "COMPAT_STATS_DIR" not in str(env_of(doc, job, *ss)):
        fails.append("%s: job %s must set COMPAT_STATS_DIR (Q606: without it the bot writes no stats)" % (name, jn))
    uses = [str(x.get("uses", "")) for x in ss]
    i_up = None
    for n, u in enumerate(uses):
        if u.startswith("actions/upload-artifact@"):
            i_up = n
    if i_up is None:
        fails.append("%s: job %s must upload the stats as an Actions artifact with actions/upload-artifact (Q606)" % (name, jn))
    elif i_run is not None and i_up < i_run:
        fails.append("%s: the upload of the stats must come after the step that runs `bot` (Q606)" % name)
    elif "!cancelled()" not in str(ss[i_up].get("if", "")):
        fails.append("%s: the upload step must have `if: ${{ !cancelled() }}`: stats of a failed bot run are kept, a cancelled run is not (Q606, answer Q-C)" % name)
    st = js["stats"]
    if st.get("permissions") != {"contents": "write"}:
        fails.append("%s: job stats needs exactly `contents: write` (Q606: no `id-token`, so no OIDC token)" % name)
    if "id-token" in str(st) or "ACTIONS_ID_TOKEN" in str(st):
        fails.append("%s: job stats must not have `id-token` or an OIDC variable (Q606)" % name)
    if "!cancelled()" not in str(st.get("if", "")):
        fails.append("%s: job stats must have `if: ${{ !cancelled() }}`: it runs when `bot` fails, not when cancelled (Q606, answer Q-C)" % name)
    needs = st.get("needs")
    if needs not in ("bot", ["bot"]):
        fails.append("%s: job stats must have `needs: bot` (it commits the artifact of the bot job, Q606)" % name)
    if not str(st.get("runs-on", "")).startswith("ubuntu"):
        fails.append("%s: job stats must run on ubuntu" % name)
    sst = steps(st)
    if not any(str(x.get("uses", "")).startswith("actions/download-artifact@") for x in sst):
        fails.append("%s: job stats must download the artifact of the bot job with actions/download-artifact (Q606)" % name)
    if "compat-stats" not in str(sst):
        fails.append("%s: job stats must commit to the branch `compat-stats`, not to the default branch (Q606)" % name)
    if any(re.search(r"^[ \t]*bot(\s|$)", str(x.get("run", "")), re.M) for x in sst):
        fails.append("%s: job stats must not run `bot`" % name)


CHECKS = {"yaml": check_yaml, "fast": check_fast, "nightly": check_nightly, "pin": check_pin, "portable": check_portable, "release": check_release, "compatbot": check_compatbot}

if __name__ == "__main__":
    if len(sys.argv) not in (3, 4) or sys.argv[1] not in CHECKS or (len(sys.argv) == 4 and sys.argv[1] != "release"):
        print("usage: ciscan.py <%s> <repo root> [file: only for `release`, a workflow file to check in place of .github/workflows/release.yml]" % "|".join(CHECKS))
        sys.exit(2)
    fails = []
    try:
        if len(sys.argv) == 4:
            check_release(sys.argv[2], fails, sys.argv[3])
        else:
            CHECKS[sys.argv[1]](sys.argv[2], fails)
    except (OSError, YamlError) as e:
        fails.append("%s" % e)
    for x in fails:
        print("FAIL: " + x)
    sys.exit(1 if fails else 0)
