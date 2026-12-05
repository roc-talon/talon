# Shared functions of the case runners (tests/run.sh for L3, tests/commands/run.sh for L2).
# Source it after scripts/env.sh. A case work dir `$W` holds:
#   home/ project/   the live state (copied from given/)
#   orig/home orig/project   the start state, for the tree diff
#   out/             what the case wrote (stdout, stderr, exit, calls.log, roc.log)

# --- File names of the fixtures (Windows clones) ---
# A name in a case dir (`given/`, `fx/`) is percent-encoded when Windows refuses the character: `?` is `%3F`, `:` is `%3A`, `\` is `%5C`, and `%` is `%25`
# (Windows refuses `? : * < > | "` in a name, git refuses a `\`, and a clone fails with `invalid path`). A fake HTTP route that has a query is the file
# `releases%3Fper_page=100`, the host dir of `127.0.0.1:9` is `127.0.0.1%3A9`, and the dir of a Windows home `u\.local\bin` is `u%5C.local%5Cbin`.
# This is the one place of the rule: the runners call decode_names after they copy the case into the work dir. So the fake Fx (tests/commands/FakeJobs.roc), the fake HTTP server
# (tests/tools/fakehttp.py) and the case see the real names (`?`, `:`, `\`). A test or a tool that writes a fixture name makes the encoded name (tests/tools/mk-*.sh).
# pct_decode <name>: the name with each `%XX` (two upper case hex digits) changed to its byte. The result is in the variable DECODED.
pct_decode() {
    local rest=$1 out= h c
    DECODED=
    while [[ $rest =~ ^([^%]*)%([0-9A-F][0-9A-F])(.*)$ ]]; do
        printf -v h '\\x%s' "${BASH_REMATCH[2]}"
        printf -v c "$h"
        out+=${BASH_REMATCH[1]}$c
        rest=${BASH_REMATCH[3]}
    done
    DECODED=$out$rest
}
# decode_names <dir>: rename each file and dir under <dir> whose name has a `%`, with pct_decode. The deepest names go first. A symbolic link is renamed, never followed.
decode_names() {
    local p d b
    while IFS= read -r -d '' p; do
        d=${p%/*}
        b=${p##*/}
        pct_decode "$b"
        [ "$DECODED" = "$b" ] || mv -- "$p" "$d/$DECODED"
    done < <(find "$1" -depth -name '*%*' -print0)
}

# normalize <W>: read stdin, write stdout. Paths of the work dir become $HOME, $PROJECT and $WORK,
# so expected files do not hold a machine path (TESTING.md 3.1).
# Slice 003: the port of the fake HTTP server (`<W>/http.port`) is `$PORT`, so an expected file has no port.
normalize() {
    local port=0
    [ -s "$1/http.port" ] && port=$(cat "$1/http.port")
    sed -e "s#$1/home#\$HOME#g" -e "s#$1/project#\$PROJECT#g" -e "s#$1#\$WORK#g" -e "s#127\.0\.0\.1:$port#127.0.0.1:\$PORT#g"
}

# --- The work dirs on macOS (the runners of L2 and L3) ---
# The expected files of L2 are written on Linux with TMPDIR=/tmp. The work dir of a case is `/tmp/talon-l2/<case>`, and three things in the output depend on that path:
# the ancestors of the work dir (`list_dirs /tmp`, `read_files /tmp/talon.toml`), the size of a file that holds the work dir (`{w}` in a `.talon.json`), and the order of the paths.
# macOS has TMPDIR=/var/folders/xx/yyyy/T/ (the real path is /private/var/...), which is 60 characters longer, and /tmp is the link /private/tmp.
# set_caseroot <name>: sets CASEROOT (the parent dir of the work dirs) and CASEPREFIX (the start of the name of each work dir): the work dir is $CASEROOT/$CASEPREFIX<case>.
# Linux: <real TMPDIR>/<name>, no prefix. macOS: /private/tmp/<first characters of name><case>, which has exactly the length of /tmp/<name>/<case>, so the sizes are the same
# (CASE_SHORT_ROOT=0 gives the Linux form, the self-test needs it: its groups have their own TMPDIR).
set_caseroot() {
    local real pad
    real=$(cd "${TMPDIR:-/tmp}" && pwd -P)
    CASEROOT=$real/$1
    CASEPREFIX=
    if [ "$(uname -s)" = Darwin ] && [ "${CASE_SHORT_ROOT:-1}" = 1 ] && [ -d /private/tmp ]; then
        pad=$((${#1} - 7)) # ${#"/private/tmp/"} = 13 = ${#"/tmp/"} + 1 + 7
        CASEROOT=/private/tmp
        CASEPREFIX=${1:0:$pad}
    fi
}

# anc_filter <W>: read stdin (a calls.log), write stdout. Takes out the calls that name an ancestor dir of the work dir, which is a different path on each machine:
# the lines `list_dirs <dir>` (not the root `/`) and the words `<dir>/talon.toml` of a `read_files` line. The dirs are the real ancestors of <W> and the ancestors of the Linux
# work dir (`/tmp/talon-l2`, `/tmp`), so it works for the expected file and for the actual file. The L2 runner uses it for each case (slice 260, G1).
anc_filter() {
    local d=${1%/*} dirs=() x e script=()
    dirs=(/tmp/talon-l2 /tmp)
    while [ -n "$d" ]; do dirs+=("$d"); d=${d%/*}; done
    dirs+=("") # the root: the word `/talon.toml`, and the line `list_dirs /` stays
    for x in "${dirs[@]}"; do
        e=$(printf '%s' "$x" | sed -e 's/[][\\.*^$#+?(){}|]/\\&/g')
        [ -n "$x" ] && script+=(-e "\\#^list_dirs $e\$#d")
        script+=(-e "/^read_files /s# $e/talon\\.toml( |\$)#\\1#g")
    done
    sed -E "${script[@]}"
}

# --- GNU tools in the cases of L3 (macOS) ---
# A case runs under `env -i` with PATH=<bin>:/usr/bin:/bin, and the cmd files use GNU options (`sed -i`, `touch -d`, `date -d`, `sha256sum`, `ls` error texts, `uniq -c` with no padding) and wget.
# On macOS /usr/bin has the BSD tools. make_gnu_shim <dir> links the tools of the Homebrew `gnubin` dirs of PATH (coreutils, gnu-sed, findutils, diffutils, gnu-tar) wget and xz (GNU tar starts it for a .tar.xz, the BSD tar has the code in itself) into <dir>,
# and the runner puts <dir> before /usr/bin. Nothing is made on a system with no `gnubin` dir in PATH.
make_gnu_shim() {
    local d f dirs
    rm -rf "$1"
    mkdir -p "$1"
    IFS=: read -ra dirs <<< "$PATH"
    for d in "${dirs[@]}"; do
        case $d in
        */gnubin) for f in "$d"/*; do [ -e "$f" ] && ln -sf "$f" "$1/${f##*/}"; done ;;
        esac
    done
    for f in wget xz; do
        d=$(command -v "$f" 2> /dev/null) && ln -sf "$d" "$1/$f"
    done
    return 0
}

# --- Host names in the cases of L3 (macOS) ---
# The scenarios are written for Linux x86_64: the fake release lists have `linux_x86_64` assets, the targets are `x64musl`, the Zig index has `x86_64-linux`. On a macOS arm64 host, `tln`
# looks for the assets of its own host. host_alias_on: this is such a host. alias_in changes the names of the Linux host to the names of this host, for the text of a case (cmd, given/);
# alias_out changes them back in the output, so the expected files stay the same. The pairs are swaps, so a case that names the other host on purpose (`--host macos_apple_silicon`) still works.
# The names that hold a hash (the key of `talon/x/<hash>/`) cannot change: a case with such a name has the tag `linux-x64` and is skipped on another host.
host_alias_on() { [ "${HOST_ALIAS:-$(uname -s)-$(uname -m)}" = Darwin-arm64 ]; }
alias_in() {
    sed -e 's/linux_x86_64/@A1@/g' -e 's/macos_apple_silicon/linux_x86_64/g' -e 's/@A1@/macos_apple_silicon/g' \
        -e 's/x64musl/@A2@/g' -e 's/arm64mac/x64musl/g' -e 's/@A2@/arm64mac/g' \
        -e 's/x86_64-linux-musl/aarch64-macos/g' -e 's/x86_64-linux/aarch64-macos/g'
}
# The lines of a platform file in the real bundles of tests/fixtures (`targets: {` ... `x64musl: { inputs: ["libhost.a", app] },`) are text in an archive: alias_in cannot change them, so alias_out leaves them (`/libhost\.a/b`).
alias_out() {
    sed -e '/libhost\.a/b' -e 's/linux_x86_64/@A1@/g' -e 's/macos_apple_silicon/linux_x86_64/g' -e 's/@A1@/macos_apple_silicon/g' \
        -e 's/x64musl/@A2@/g' -e 's/arm64mac/x64musl/g' -e 's/@A2@/arm64mac/g' \
        -e 's/\(LLVM bundle *\)aarch64-macos/\1@A3@/g' -e 's/aarch64-macos/x86_64-linux/g' -e 's/@A3@/x86_64-linux-musl/g'
}
# alias_tree <dir>: alias_in for the names and for the text files under <dir>. A binary file (an archive) is not changed.
alias_tree() {
    local f g b
    while IFS= read -r -d '' f; do
        b=${f##*/}
        g=${f%/*}/$(printf '%s' "$b" | alias_in)
        [ "$f" = "$g" ] || mv -- "$f" "$g"
    done < <(find "$1" -depth \( -name '*linux_x86_64*' -o -name '*macos_apple_silicon*' -o -name '*x64musl*' -o -name '*arm64mac*' -o -name '*x86_64-linux*' \) -print0)
    while IFS= read -r -d '' f; do
        grep -qI . "$f" 2> /dev/null || continue
        grep -q 'linux_x86_64\|macos_apple_silicon\|x64musl\|arm64mac\|x86_64-linux' "$f" || continue
        alias_in < "$f" > "$f.alias" && cat "$f.alias" > "$f" && rm -f "$f.alias"
    done < <(find "$1" -type f -print0)
}

# hexnorm: read stdin, write stdout. The random name of a probe copy (`talon/tmp/<16hex>`, R-CC2) is `talon/tmp/$HEX`, so an expected file of L3 has no random text (slice 007).
# L2 does not use it: its fake `Fx` makes the same name each time (`fx/random`).
hexnorm() { sed -e 's#/talon/tmp/[0-9a-f]\{16\}#/talon/tmp/$HEX#g'; }

# tree_diff <W>: the change of home/ and project/ against orig/, as a unified diff with no times.
# Left out: compat.db and its WAL files compat.db-wal and compat.db-shm (slice 030: a process that ends leaves them, the rows are in `expect/facts.tsv`), path-roc.json (slice 022b: it holds the size and the mtime of files of the machine), a dir or file named tmp, and files that end in .tmp (TESTING.md 3.1).
# The paths of the work dir in the file content are `$HOME`, `$PROJECT` and `$WORK` (slice 002: `projects.json` has paths).
tree_diff() {
    # LC_ALL=C: diff -r orders the names of a dir with the collation of the locale (en_US puts `.talon.json` after `LICENSE`, C and C.UTF-8 before it). The expected files have the order of C.
    (cd "$1" && LC_ALL=C diff -rNu -x 'compat.db*' -x path-roc.json -x tmp -x '*.tmp' orig/home home
        LC_ALL=C diff -rNu -x 'compat.db*' -x path-roc.json -x tmp -x '*.tmp' orig/project project) |
        sed -e 's#^\(---\|+++\) orig/#\1 #' -e 's#^\(---\|+++\) \([^	]*\)	.*$#\1 \2#' \
            -e '/^diff -rNu /d' | normalize "$1"
}

# dump_facts <W>: the rows of `home/.cache/roc/talon/compat.db` as text, for `expect/facts.tsv` (slice 030). `tests/tools/dumpdb.py` has the form. No db file: no output.
dump_facts() { python3 -I "$(dirname "${BASH_SOURCE[0]}")/tools/dumpdb.py" "$1/home/.cache/roc/talon/compat.db"; }

# --- The token of the tln version ---
# A case file holds the token `<tln-version>`, not the release number, so that a version bump changes no case file. The token is the version of this tree (`Help.version` in
# cli/lib/Help.roc, read with the regex of tests/tools/dumpdb.py, which prints the token in facts.tsv too). The runners expand the token in the work dir of a case
# (expand_tree, before the orig/ copy) and in each expected file (compare_file), and UPDATE=1 writes the token back (update_file, collapse_ver).
VERSION_TOKEN='<tln-version>'
# tln_version: sets and exports TLN_VERSION. A TLN_VERSION of the caller stays (the self-test gives another version).
tln_version() {
    [ -n "${TLN_VERSION:-}" ] ||
        TLN_VERSION=$(sed -n 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$(dirname "${BASH_SOURCE[0]}")/../cli/lib/Help.roc" | head -n 1)
    [ -n "$TLN_VERSION" ] || { echo "tests/lib.sh: no version in cli/lib/Help.roc" >&2; return 1; }
    export TLN_VERSION
    VERSION_SED="s/<tln-version>/$(printf '%s' "$TLN_VERSION" | sed -e 's/[\/&]/\\&/g')/g" # the sed script of expand_ver
}
# expand_ver: read stdin, write stdout, with each token changed to the version.
expand_ver() { sed -e "$VERSION_SED"; }
# expand_tree <dir>: expand_ver in place, for each text file under <dir> that has the token. grep -r follows no symbolic link, so a link out of the dir is not changed.
expand_tree() {
    local f
    # --null and not -Z: BSD grep (macOS) reads -Z as "decompress", so the names came with line ends.
    grep -rIlF --null -e "$VERSION_TOKEN" -- "$1" 2> /dev/null |
        while IFS= read -r -d '' f; do sed -i -e "$VERSION_SED" "$f"; done
}
# collapse_ver: read stdin, write stdout, with each version that stands alone changed to the token: no digit or `.` before it, and no digit or `.<digit>` after it
# (so `10.0.3` and `0.0.31` stay). It writes the count of changed lines to stderr.
collapse_ver() {
    python3 -I -c '
import re, sys
v, tok = sys.argv[1], sys.argv[2]
pat = re.compile(r"(?<![0-9.])" + re.escape(v) + r"(?![0-9]|\.[0-9])")
n = 0
out = sys.stdout.buffer
for line in sys.stdin.buffer:
    new = pat.sub(tok, line.decode("utf-8", "surrogateescape")).encode("utf-8", "surrogateescape")
    n += new != line
    out.write(new)
sys.stderr.write("%d\n" % n)
' "$TLN_VERSION" "$VERSION_TOKEN"
}

# compare_file <label> <expected file> <actual file>: prints a diff and returns 1 on a difference.
# A missing expected file is an empty file. The token is expanded in both files first (the actual facts.tsv has it: tests/tools/dumpdb.py).
compare_file() {
    local label=$1 expected=$2 actual=$3
    [ -f "$expected" ] || expected=/dev/null
    expand_ver < "$expected" > "$actual.exp-v"
    expand_ver < "$actual" > "$actual.act-v"
    if ! diff -u --label expected --label actual "$actual.exp-v" "$actual.act-v" > "$actual.diff"; then
        echo "  $label differs (- expected, + actual):"
        sed -e 's/^/    /' "$actual.diff"
        return 1
    fi
    return 0
}

# update_file <expected file> <actual file>: UPDATE=1. An empty actual file for an optional file removes it.
# The version is written as the token (collapse_ver). When lines change, a line `WARN: <file>: N lines ...` is printed: read them, a number that is not the tln version can look the same (TW21).
update_file() {
    local expected=$1 actual=$2 optional=${3:-}
    if [ -n "$optional" ] && [ ! -s "$actual" ]; then
        rm -f "$expected"
    else
        mkdir -p "$(dirname "$expected")"
        update_tokens "$actual" "$expected"
    fi
}
# update_tokens <from> <to>: copy a file with collapse_ver, and print the WARN line of update_file.
update_tokens() {
    local n
    grep -qF -e "$TLN_VERSION" "$1" 2> /dev/null || { cp "$1" "$2"; return 0; }
    n=$(collapse_ver < "$1" 2>&1 > "$2.vtok") || { rm -f "$2.vtok"; cp "$1" "$2"; echo "WARN: $2: collapse_ver failed, the file has the version as it is"; return 0; }
    mv -f "$2.vtok" "$2"
    [ "$n" = 0 ] || echo "WARN: $2: $n lines with the version $TLN_VERSION are written with the token $VERSION_TOKEN (check that each is the tln version)"
}

# netoff <cmd...>: run with no network when bwrap works (BWRAP=0 turns it off). Else run plain.
netoff() {
    if [ "${BWRAP:-1}" != 0 ] && command -v bwrap > /dev/null 2>&1 &&
        bwrap --dev-bind / / --unshare-net true > /dev/null 2>&1; then
        bwrap --dev-bind / / --unshare-net "$@"
    else
        "$@"
    fi
}

# parallel_jobs: how many cases run at the same time.
parallel_jobs() { echo "${JOBS:-$(nproc 2> /dev/null || echo 4)}"; }

# check_opt: the build mode of the test binaries (TW25). OPT is dev (default) or speed. Another value: exit 2, before any build.
check_opt() {
    OPT=${OPT:-dev}
    case $OPT in
    dev | speed) export OPT ;;
    *) echo "OPT must be dev or speed (got: $OPT)" >&2; exit 2 ;;
    esac
}

# --- The l0 files (research/l0-time/RESULTS.md) ---
# Each `roc test` process compiles the modules that it imports again, so one process for each unit file cost 43 s of CPU for 86 files. A unit file in tests/unit is a unit module (`<Name>Test.roc`,
# no header, a type `<Name>Test :: [].{}`), and a few drivers (`tests/unit/l0-<n>.roc`, apps that import the modules) run them: 8 processes, 25 s of CPU.
# unit_is_app <file>: the first line of the file starts with `app `. The loops below use no process for a file (82 files: 1 s with `head` and `grep`, 0.05 s with `read`).
unit_is_app() { local first; IFS= read -r first < "$1" && [[ $first == app\ * ]]; }
# unit_files: the files that the l0 step gives to `roc test`: the apps of tests/unit (the drivers) and the tests of the packages. Run it in the root of the repo.
unit_files() {
    local f
    for f in tests/unit/*.roc; do
        [ -f "$f" ] && unit_is_app "$f" && echo "$f"
    done
    # packages/records is a W0 package (TW31): the w0 step runs it with both compilers.
    ls packages/*/tests/*.roc 2> /dev/null | grep -v '^packages/records/'
    return 0
}
# unit_modules_check <dir>: every unit module of the dir (a file that is not an app) is imported by exactly one app of the dir. A module that no driver imports is never run, and `roc test` says nothing.
# Prints one line for each fault. Exit 1 when there is a fault.
unit_modules_check() {
    local f n c line rc=0 drivers=() mods=()
    local -A seen
    for f in "$1"/*.roc; do
        [ -f "$f" ] || continue
        if unit_is_app "$f"; then drivers+=("$f"); else mods+=("$f"); fi
    done
    if [ ${#drivers[@]} -gt 0 ]; then
        while IFS= read -r line; do seen[$line]=$((${seen[$line]:-0} + 1)); done < <(grep -hx 'import [A-Za-z0-9_]*' "${drivers[@]}")
    fi
    for f in ${mods[@]+"${mods[@]}"}; do
        n=${f##*/}
        n=${n%.roc}
        c=${seen["import $n"]:-0}
        if [ "$c" != 1 ]; then
            echo "l0: $f: $c drivers import $n (it must be 1: add \`import $n\` to the driver with the smallest time in \$WORK/l0-times)"
            rc=1
        fi
    done
    return $rc
}

# --- Memory rule of scripts/test.sh (research/test-memory/RESULTS.md) ---
# jobs_for <cores> <budget_mb> <reserve_mb> <per_job_mb>: how many jobs fit. min(cores, (budget - reserve) / per_job), never under 1. A pure function.
jobs_for() {
    awk -v c="$1" -v b="$2" -v r="$3" -v p="$4" 'BEGIN { n = int((b - r) / p); if (n > c) n = c; if (n < 1) n = 1; print n }'
}
# mem_budget_mb: the memory that one run may use. TEST_MEM_GB, or a third of MemAvailable (Linux), or 8 GB when the machine does not say.
mem_budget_mb() {
    if [ -n "${TEST_MEM_GB:-}" ]; then
        awk -v g="$TEST_MEM_GB" 'BEGIN { printf "%d\n", g * 1024 }'
    else
        awk '/^MemAvailable:/ { printf "%d\n", $2 / 1024 / 3; f = 1 } END { if (!f) print 8192 }' /proc/meminfo 2> /dev/null || echo 8192
    fi
}
# roc_jobs <reserve_mb> <per_job_mb>: jobs for the `roc` calls of a step. JOBS caps it (default: the CPU count).
roc_jobs() { jobs_for "$(parallel_jobs)" "$(mem_budget_mb)" "$1" "$2"; }
# prune_roc_objects: `roc check` and `roc build` read every file of the object cache (objects-v7) into memory, so the cost grows with the cache:
# 11 GB of files gave 14 GB RSS and 3.7 s for `roc check cli/main.roc` (0.3 s and 0.5 GB with none). Each edit of cli/lib adds a 13 MB file.
# Keep the OBJ_KEEP (default 3) newest files of each dir. A file under 10 minutes old stays, so a run at the same time does not lose its file.
prune_roc_objects() {
    local o d f keep=${OBJ_KEEP:-3} old
    for o in "${ROC_CACHE_DIR:-/nonexistent}"/compat-*/objects-v7; do
        [ -d "$o" ] || continue
        while IFS= read -r d; do
            old=()
            while IFS= read -r f; do old+=("$f"); done < <(find "$d" -maxdepth 1 -type f -mmin +10)
            [ ${#old[@]} -gt "$keep" ] || continue
            ls -t -- "${old[@]}" | tail -n +$((keep + 1)) | while IFS= read -r f; do rm -f -- "$f"; done
        done < <(find "$o" -type d)
    done
}

# roc_build_ok <exit code> <output file>: the verdict on a `roc build` of the Worker (slice 106, platform note P2). roc exits with 2 when the build has warnings and no
# errors, and it writes the file. Accepted: exit 0, or exit 2 when the output says `0 errors and N warning(s)`. The warnings are printed. Any other exit code fails.
roc_build_ok() {
    [ "$1" = 0 ] && return 0
    if [ "$1" = 2 ] && grep -Eq '(^|[^0-9])0 errors and [0-9]+ warnings? found' "$2"; then
        echo "roc build: exit 2 with 0 errors and warnings only: accepted. The warnings:"
        cat "$2"
        return 0
    fi
    return 1
}

# --- The Worker build of scripts/test.sh, safe for parallel runs (slice 101). The build of one stamp is the dir $WORK/worker/<stamp>/ (app.wasm and .roc-cfw/). ---
# worker_publish <tmp dir> <final dir>: move a finished build dir to its stamp name. Two runs with the same stamp: the first rename wins, the other removes its dir and uses the first.
# A dir that is in use is never changed: a run reads only the dir of its own stamp.
worker_publish() {
    if [ -d "$2" ]; then rm -rf "$1"; return 0; fi
    mv -T "$1" "$2" 2> /dev/null || { [ -d "$2" ] && rm -rf "$1"; }
    [ -d "$2" ]
}
# worker_prune <root> <keep> <current>: remove the old stamp dirs of <root>, keep the <keep> newest and <current>, and remove the unfinished `.tmp.*` dirs older than 60 minutes.
worker_prune() {
    local d n=0
    touch "$3"
    while IFS= read -r d; do
        n=$((n + 1))
        [ "$n" -gt "$2" ] && [ "$d" != "$3" ] && rm -rf "$d"
    done < <(find "$1" -mindepth 1 -maxdepth 1 -type d -not -name '.tmp.*' -printf '%T@ %p\n' | sort -rn | cut -d' ' -f2-)
    find "$1" -mindepth 1 -maxdepth 1 -type d -name '.tmp.*' -mmin +60 -exec rm -rf {} + 2> /dev/null
    return 0
}

# worker_stamp: the stamp of the Worker build (needs ROOT, ROC_TAG_WORKER, WORKER_OPT): a checksum of the compiler tag, the mode, and every file that the build can read: the files of worker/ and of
# packages/records (the Roc sources, and the files that `import "..." as x : Str` embeds, such as worker/sql/*.sql), and the SQL texts of sql/queries/ (slice 110). Not in the stamp: tests, the build
# products (app.wasm, .roc-cfw/, worker.js), the Wrangler files, .wrangler. The names are in the checksum too.
worker_stamp() {
    local q=
    [ -d "$ROOT/sql/queries" ] && q="$ROOT/sql/queries"
    {
        echo "$ROC_TAG_WORKER $WORKER_OPT"
        find "$ROOT/worker" "$ROOT/packages/records" $q \( -name tests -o -name .roc-cfw -o -name .wrangler -o -name node_modules \) -prune -o -type f \
            -not -name app.wasm -not -name worker.js -not -name wrangler.toml -not -name talon.toml -not -name .gitignore -print 2> /dev/null |
            LC_ALL=C sort | while IFS= read -r f; do printf '%s\n' "${f#"$ROOT"/}"; cat "$f"; done
    } | cksum | tr ' ' '-'
}
