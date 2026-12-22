#!/usr/bin/env bash
# L3 runner: `tln` end to end with the real Fx, fake roc, a new dir on tmpfs and a fixed environment
# (TESTING.md 3). Usage: tests/run.sh [filter ...]
#   filter    a case path, or a part of it (`json/`, `unknown`). No filter: the fast set.
#   UPDATE=1  write the actual output to expect/ (TW21: only for outputs that the slice changes)
#   SLOW=1      also run the cases with the tag slow (TW27)
#   OPT=dev|speed    build mode of tln, fxprobe and flowprobe (default dev, TW25). Another value: exit 2
#   NET=1       also run the cases with the tag net (real network; the nightly run only, TW28). A net case has no network cut, and gets GITHUB_TOKEN and GH_TOKEN (slice 053)
#   REAL_CACHE=<dir>  the real roc cache that a case with the tag net or real-roc may copy (default ~/.cache/roc). The cases only copy it (slice 053).
#                     A case with the file `needs-real-cache` is skipped, with a SKIP line, when that dir does not exist.
#   REAL_ROC=1  also run the cases with the tag real-roc, with the pinned roc in place of the fake (L4)
#   SCENARIOS=<dir>  another case tree (the self-test of the runner uses it)
#   TLN=<file>       use this binary, do not build one
#   JOBS=<n>         cases at the same time (default: the CPU count)
#   BWRAP=0          do not cut the network with bwrap
#   CASE_TIMEOUT=<s> a case that runs longer fails (default 120)
# Case layout and rules: TESTING.md 3.1, 3.2. Expected files that are missing are empty (exit: 0).
# Extra to TESTING.md 3.2 (proposals of slice 001):
#   - given/roc.tsv: tab-separated rules, see tests/fakes/roc.
#   - stdout and stderr: `$HOME`, `$PROJECT` and `$WORK` stand for the dirs of the case.
#   - tag tty: the cmd runs under a pseudo terminal (tests/tools/ptyrun.py; with given/http/ it runs with the fake HTTP server, slice 025). stdout and stderr are one
#     stream, so expect/stdout has all the output and expect/stderr must be empty.
#     given/answers is the text that is typed in.
#   - the tag no-alias: the case does not change the host names (it names the host of the probe itself: `flowprobe nightlies --host <target>` has the default linux_x86_64, on every system).
#   - the tag linux-x64 skips the case on a host that is not Linux x86_64. Another host gets the names of its own (tests/lib.sh alias_in, alias_out) and the GNU tools (make_gnu_shim).
#   - the tag blocked is never run (SKIP line with its skip-reason); the tags windows, exdev, slow (without SLOW=1), net (without NET=1) and real-roc (without REAL_ROC=1) are not in the fast set.
#   - expect/facts.tsv (slice 030): the rows of `home/.cache/roc/talon/compat.db` after the cmd (the dump of tests/tools/dumpdb.py, the line form of `Db.file_text`).
#     When the file is missing, the db is not compared. An empty file means that there is no db file. UPDATE=1 writes it, and removes it when the db is missing.
#   - expect/roc.log: when it is missing, the case expects no roc call.
#   - given/http/ (slice 003): routes for the fake HTTP server (tests/tools/fakehttp.py, the format is in its doc comment). The runner
#     starts one server for the case (tests/tools/with-http.sh), in the namespace of the case (the network is off, but the loopback
#     works in it). The cmd sees TALON_GITHUB_API, TALON_GITHUB_RAW and TALON_HTTP. `$PORT` stands for the port in all output and in
#     the tree diff. expect/http.log (optional) is the log of the requests: one line for each, in the order of arrival.
#     expect/http-bodies/ (optional, slice 200) has one file for each request that had a body, named by the line number of the request in http.log (from 1).
#   - the fake roc can run the pinned roc for a rule (the exit field `real`, tests/fakes/roc): `roc unbundle` has no fake.
#   - the tag worker (slice 224, the contract run, docs/slices/224-contract-run.md): the case runs only when L3W_DIR is the dir of a Worker build (the step l3w of scripts/test.sh), else it is skipped.
#     The runner starts the real Worker for the case (tests/tools/with-worker.sh, worker/tests/serve.mjs), from `<case>/worker/` (seed.sql, github/, settings.json), and the cmd sees
#     TALON_REGISTRY and TALON_WORKER (http://127.0.0.1:8787). With given/http/ the fake HTTP server runs too (GitHub for tln). expect/worker.log (optional) is the log of the
#     requests to the Worker, expect/worker-github.log (optional) the log of the requests of the Worker to its fake GitHub. L3W_ONLY=1: only the cases with the tag worker. NODE: the node binary.
set -u
SELF=$(cd "$(dirname "$0")" && pwd)
. "$SELF/../scripts/env.sh"
. "$SELF/lib.sh"
tln_version || exit 2 # TLN_VERSION: the version that the token `<tln-version>` of a case stands for (tests/lib.sh)
# The GNU timeout by its full path: the case runs under `env -i` with a PATH of its own (macOS: gtimeout, or a timeout in a gnubin dir that is not on that PATH).
for TIMEOUT_CMD in gnutimeout gtimeout timeout; do TIMEOUT_CMD=$(command -v "$TIMEOUT_CMD") && break; done
SCENARIOS=${SCENARIOS:-$SELF/scenarios}
# The shell of the cmd files. Ubuntu has dash as sh. The sh of macOS is bash in POSIX mode, where `VAR=x func` keeps VAR after the call, and dash does not: the cases with such a line see a wrong time or downloader.
# So macOS uses dash (brew install dash) when it is there. Another system keeps its sh.
CASE_SH=sh
if [ "$(uname -s)" = Darwin ]; then CASE_SH=$(command -v dash || echo sh); fi
export CASE_SH
# The real path of TMPDIR: macOS has a trailing slash (`T//`) and the link /var -> /private/var, so the path that a process reports (getcwd) would not be the path that normalize replaces.
# On macOS the work dir has the length of `/tmp/talon-test/<case>` (tests/lib.sh set_caseroot), as the L2 runner does.
set_caseroot talon-test

# run_case <case dir>: run one case. Prints nothing on a pass. Prints the reasons on a failure.
# The exit code is 0 (pass), 1 (fail) or 2 (skipped).
run_case() {
    local dir=$1 name tags W
    name=${dir#"$SCENARIOS"/}
    tags=$(cat "$dir/tags" 2> /dev/null || true)
    # The tag blocked (slice 225, G-C229): the case waits for an outside state (for example a host that does not resolve yet). It is always skipped, with a SKIP line that gives the first line of its file `skip-reason`.
    case " $tags " in *" blocked "*) echo "blocked: $(head -n 1 "$dir/skip-reason" 2> /dev/null || echo 'no skip-reason file')"; return 2 ;; esac
    for t in windows exdev; do
        case " $tags " in *" $t "*) return 2 ;; esac
    done
    # The tag linux-x64: the output has a name that holds a hash of the host (the key of `talon/x/<hash>/`) or a size of a file with the target name (`x64musl`, `arm64mac`), so alias_in and alias_out cannot hide the host.
    case " $tags " in *" linux-x64 "*) [ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || { echo "the tag linux-x64: the output has a hash or a size of the host"; return 2; } ;; esac
    case " $tags " in *" slow "*) [ "${SLOW:-0}" = 1 ] || return 2 ;; esac
    case " $tags " in *" real-roc "*) [ "${REAL_ROC:-0}" = 1 ] || return 2 ;; esac
    case " $tags " in *" net "*) [ "${NET:-0}" = 1 ] || return 2 ;; esac
    case " $tags " in *" worker "*) [ -n "${L3W_DIR:-}" ] || return 2 ;; esac
    # Slice 053: a case with the file `needs-real-cache` copies the real roc cache. When that dir does not exist (the runner of the nightly run has none), the case is skipped with a reason.
    if [ -f "$dir/needs-real-cache" ] && [ ! -d "${REAL_CACHE:-$HOME/.cache/roc}" ]; then
        echo "no real roc cache: ${REAL_CACHE:-$HOME/.cache/roc} does not exist (set REAL_CACHE)"
        return 2
    fi

    W=$CASEROOT/$CASEPREFIX$(echo "$name" | tr / _)
    rm -rf "$W"
    mkdir -p "$W/home" "$W/project" "$W/out" "$W/bin"
    [ -d "$dir/given" ] && cp -a "$dir/given/." "$W/"
    decode_names "$W" # %3F, %3A, %5C: the names that Windows refuses (tests/lib.sh)
    expand_tree "$W" # the token <tln-version> of given/ is the version of this tree, before the orig/ copy (tests/lib.sh)
    # A host that is not Linux x86_64 (macOS arm64): the names of the host in the case (the fake release lists, the targets) are the names of this host. The output gets the Linux names back.
    local alias=0
    case " $tags " in *" no-alias "*) ;; *) host_alias_on && alias=1 ;; esac
    # The cmd file with the token expanded (it is read from the case dir, not from the work dir).
    if grep -qF -e "$VERSION_TOKEN" "$dir/cmd"; then expand_ver < "$dir/cmd" > "$W/cmd.ver"; fi
    if [ $alias = 1 ]; then
        alias_tree "$W"
        if [ -f "$W/cmd.ver" ]; then alias_in < "$W/cmd.ver" > "$W/cmd.aliased"; else alias_in < "$dir/cmd" > "$W/cmd.aliased"; fi
    fi
    mkdir -p "$W/home" "$W/project" "$W/orig"
    cp -a "$W/home" "$W/orig/home"
    cp -a "$W/project" "$W/orig/project"

    # Fake roc first on PATH. With the tag real-roc, the pinned roc.
    if [[ " $tags " == *" real-roc "* ]]; then
        ln -s "$ROC" "$W/bin/roc"
    else
        ln -s "$SELF/fakes/roc" "$W/bin/roc"
    fi
    local envs=(
        "HOME=$W/home" "PATH=$W/bin:$BIN:${GNU_SHIM:+$GNU_SHIM:}/usr/bin:/bin"
        "XDG_CACHE_HOME=$W/home/.cache" "XDG_CONFIG_HOME=$W/home/.config" "XDG_DATA_HOME=$W/home/.local/share"
        "ROC_CACHE_DIR=$W/home/.cache/roc" "TALON_TEST_DIR=$W" "TZ=UTC" "LANG=C.UTF-8" "CI=true"
        "TALON_REGISTRY=direct" "TALON_TEST_REAL_ROC=$ROC"
    )
    case " $tags " in *" tty "*) envs+=("TALON_INTERACTIVE=1") ;; esac
    # Slice 053: the tag net is the one tag that needs the real network, so the case is not cut off (netoff), and it gets the token of the caller
    # (R-RG3: 60 requests an hour with no token). A case with the tag net or real-roc can copy a real roc cache (TALON_TEST_REAL_CACHE:
    # REAL_CACHE, else ~/.cache/roc of the caller). The case must only copy it, and work in the copy.
    local cut=netoff v
    case " $tags " in
    *" net "*)
        cut=env
        for v in GITHUB_TOKEN GH_TOKEN; do [ -n "${!v:-}" ] && envs+=("$v=${!v}"); done
        ;;
    esac
    case " $tags " in *" net "* | *" real-roc "*) envs+=("TALON_TEST_REAL_CACHE=${REAL_CACHE:-$HOME/.cache/roc}") ;; esac
    if [ -f "$W/env" ]; then
        while IFS= read -r line; do [ -n "$line" ] && envs+=("$line"); done < "$W/env"
    fi

    local cmdfile=$dir/cmd run
    [ -f "$W/cmd.ver" ] && cmdfile=$W/cmd.ver
    [ -f "$W/cmd.aliased" ] && cmdfile=$W/cmd.aliased
    if [[ " $tags " == *" tty "* ]]; then
        run=(python3 -I "$SELF/tools/ptyrun.py" "$W/answers" "$CASE_SH" -e "$cmdfile")
        # Slice 025: a case with the tag tty and routes gets the fake HTTP server too (the pseudo terminal runs the server and the command).
        [ -d "$W/http" ] && run=(python3 -I "$SELF/tools/ptyrun.py" "$W/answers" "$SELF/tools/with-http.sh" "$W" "$SELF/fixtures" "$CASE_SH" -e "$cmdfile")
    else
        # A case that hangs (a lock that waits for ever, slice 002) fails after CASE_TIMEOUT s with exit code 124.
        run=("$TIMEOUT_CMD" "${CASE_TIMEOUT:-120}" "$CASE_SH" -e "$cmdfile")
        # A case with routes gets the fake HTTP server (slice 003). It runs inside the namespace of the case.
        [ -d "$W/http" ] && run=("$TIMEOUT_CMD" "${CASE_TIMEOUT:-120}" "$SELF/tools/with-http.sh" "$W" "$SELF/fixtures" "$CASE_SH" -e "$cmdfile")
        # Slice 224: the tag worker puts the real Worker (with-worker.sh) between the fake HTTP server and the cmd.
        if [[ " $tags " == *" worker "* ]]; then
            local wk=("$SELF/tools/with-worker.sh" "$W" "$dir" "$L3W_DIR" "${NODE:-$(command -v node)}" "$CASE_SH" -e "$cmdfile")
            run=("$TIMEOUT_CMD" "${CASE_TIMEOUT:-120}" "${wk[@]}")
            [ -d "$W/http" ] && run=("$TIMEOUT_CMD" "${CASE_TIMEOUT:-120}" "$SELF/tools/with-http.sh" "$W" "$SELF/fixtures" "${wk[@]}")
        fi
    fi
    (cd "$W/project" && $cut env -i "${envs[@]}" "${run[@]}" > "$W/out/stdout.raw" 2> "$W/out/stderr.raw" < /dev/null)
    echo $? > "$W/out/exit"
    local back=cat
    [ $alias = 1 ] && back=alias_out
    normalize "$W" < "$W/out/stdout.raw" | hexnorm | $back > "$W/out/stdout"
    normalize "$W" < "$W/out/stderr.raw" | hexnorm | $back > "$W/out/stderr"
    tree_diff "$W" | $back > "$W/out/tree.diff"
    dump_facts "$W" | $back > "$W/out/facts.tsv"
    if [ -f "$W/roc.log" ]; then normalize "$W" < "$W/roc.log" | hexnorm | $back > "$W/out/roc.log"; else : > "$W/out/roc.log"; fi
    if [ -f "$W/http.log" ]; then normalize "$W" < "$W/http.log" | $back > "$W/out/http.log"; else : > "$W/out/http.log"; fi
    local wl
    for wl in worker.log worker-github.log; do if [ -f "$W/$wl" ]; then normalize "$W" < "$W/$wl" > "$W/out/$wl"; else : > "$W/out/$wl"; fi; done
    # Slice 200: the request bodies of the fake server, one file for each request that had a body, named by its line number in http.log. Normalized as http.log is (the port is $PORT).
    mkdir -p "$W/out/http-bodies"
    if [ -d "$W/http-bodies" ]; then
        for f in "$W"/http-bodies/*; do [ -f "$f" ] && normalize "$W" < "$f" > "$W/out/http-bodies/${f##*/}"; done
    fi

    local ex=$dir/expect
    if [ "${UPDATE:-0}" = 1 ]; then
        update_file "$ex/stdout" "$W/out/stdout" optional
        update_file "$ex/stderr" "$W/out/stderr" optional
        update_file "$ex/exit" "$W/out/exit"
        update_file "$ex/tree.diff" "$W/out/tree.diff"
        update_file "$ex/roc.log" "$W/out/roc.log" optional
        update_file "$ex/facts.tsv" "$W/out/facts.tsv" optional
        update_file "$ex/http.log" "$W/out/http.log" optional
        update_file "$ex/worker.log" "$W/out/worker.log" optional
        update_file "$ex/worker-github.log" "$W/out/worker-github.log" optional
        # Slice 200: expect/http-bodies/ is kept only when the case has it (or when a request had a body and the dir is asked for with HTTP_BODIES=1).
        if [ -d "$ex/http-bodies" ] || [ "${HTTP_BODIES:-0}" = 1 ]; then
            rm -rf "$ex/http-bodies"; mkdir -p "$ex/http-bodies"
            for f in "$W"/out/http-bodies/*; do [ -f "$f" ] && update_tokens "$f" "$ex/http-bodies/${f##*/}"; done
        fi
        return 0
    fi
    [ -f "$ex/exit" ] || echo 0 > "$W/out/exit.expected"
    [ -f "$ex/exit" ] && cp "$ex/exit" "$W/out/exit.expected"
    local fail=0 report=$W/out/report
    : > "$report"
    compare_file "exit code" "$W/out/exit.expected" "$W/out/exit" >> "$report" || fail=1
    compare_file "stdout" "$ex/stdout" "$W/out/stdout" >> "$report" || fail=1
    compare_file "stderr" "$ex/stderr" "$W/out/stderr" >> "$report" || fail=1
    compare_file "file tree" "$ex/tree.diff" "$W/out/tree.diff" >> "$report" || fail=1
    if [ -f "$ex/roc.log" ]; then
        compare_file "roc calls" "$ex/roc.log" "$W/out/roc.log" >> "$report" || fail=1
    elif [ -s "$W/out/roc.log" ]; then
        { echo "  unexpected roc call (the case has no expect/roc.log):"; sed -e 's/^/    /' "$W/out/roc.log"; } >> "$report"
        fail=1
    fi
    [ -f "$ex/facts.tsv" ] && { compare_file "compat.db rows" "$ex/facts.tsv" "$W/out/facts.tsv" >> "$report" || fail=1; }
    [ -f "$ex/http.log" ] && { compare_file "http requests" "$ex/http.log" "$W/out/http.log" >> "$report" || fail=1; }
    [ -f "$ex/worker.log" ] && { compare_file "worker requests" "$ex/worker.log" "$W/out/worker.log" >> "$report" || fail=1; }
    [ -f "$ex/worker-github.log" ] && { compare_file "worker github requests" "$ex/worker-github.log" "$W/out/worker-github.log" >> "$report" || fail=1; }
    # Slice 200: optional expect/http-bodies/ (one file for each request with a body, named by its line number in http.log). A missing or extra file, or another content, fails the case.
    if [ -d "$ex/http-bodies" ]; then
        # The expected bodies with the token expanded (tests/lib.sh expand_tree).
        rm -rf "$W/out/http-bodies.expected"; cp -a "$ex/http-bodies" "$W/out/http-bodies.expected"; expand_tree "$W/out/http-bodies.expected"
        if ! diff -r -u --label expected --label actual "$W/out/http-bodies.expected" "$W/out/http-bodies" > "$W/out/http-bodies.diff"; then
            { echo "  http request bodies differ (- expected, + actual):"; sed -e 's/^/    /' "$W/out/http-bodies.diff"; } >> "$report"
            fail=1
        fi
    fi
    if [ $fail = 1 ]; then cat "$report"; return 1; fi
    return 0
}

if [ "${1:-}" = --case ]; then
    BIN=$2
    run_case "$3"
    exit $?
fi

check_opt
# Build `tln`, `fxprobe` and `flowprobe` once for the run.
BIN=$WORK/bin
if [ -z "${TLN:-}" ]; then
    "$ROC" build "$ROOT/cli/main.roc" --no-cache --opt="$OPT" --output="$BIN/tln" > "$WORK/build-tln.log" 2>&1 ||
        { echo "build of tln failed:"; cat "$WORK/build-tln.log"; exit 1; }
    "$ROC" build "$ROOT/cli/fxprobe.roc" --no-cache --opt="$OPT" --output="$BIN/fxprobe" > "$WORK/build-fxprobe.log" 2>&1 ||
        { echo "build of fxprobe failed:"; cat "$WORK/build-fxprobe.log"; exit 1; }
    "$ROC" build "$ROOT/cli/flowprobe.roc" --no-cache --opt="$OPT" --output="$BIN/flowprobe" > "$WORK/build-flowprobe.log" 2>&1 ||
        { echo "build of flowprobe failed:"; cat "$WORK/build-flowprobe.log"; exit 1; }
else
    BIN=$(dirname "$TLN")
fi

# Select the cases: each dir that has a `cmd` file, filtered by the arguments.
mapfile -t ALL < <(find "$SCENARIOS" -name cmd -type f -printf '%h\n' | sort)
CASES=()
for c in "${ALL[@]}"; do
    rel=${c#"$SCENARIOS"/}
    if [ $# -eq 0 ]; then CASES+=("$c"); continue; fi
    for f in "$@"; do
        case $rel in *"$f"*) CASES+=("$c"); break ;; esac
    done
done
# Slice 224: L3W_ONLY=1 keeps only the cases with the tag worker (the step l3w).
if [ "${L3W_ONLY:-0}" = 1 ]; then
    _w=()
    for c in "${CASES[@]}"; do case " $(cat "$c/tags" 2> /dev/null | tr '\n' ' ') " in *" worker "*) _w+=("$c") ;; esac; done
    CASES=("${_w[@]}")
fi
if [ ${#CASES[@]} -eq 0 ]; then echo "scenarios: no case matches"; exit 1; fi

mkdir -p "$CASEROOT"
# macOS: the GNU tools for the cases (tests/lib.sh make_gnu_shim). The cases run in the children of xargs, which get the variable.
GNU_SHIM=
# Slice 339: a dir of its own for each run ($$), because make_gnu_shim does rm -rf. Two runs with one $WORK (l3 and selftest) must not delete the links of each other.
if [ "$(uname -s)" = Darwin ]; then GNU_SHIM=$WORK/gnu.$$; trap 'rm -rf "$GNU_SHIM"' EXIT; make_gnu_shim "$GNU_SHIM"; fi
export GNU_SHIM
RESULTS=$(mktemp -d)
printf '%s\0' "${CASES[@]}" |
    xargs -0 -P "$(parallel_jobs)" -I{} bash -c '
        out=$("$0" --case "$1" "$2" 2>&1); rc=$?
        n=$(echo "${2#"$3"/}" | tr / _)
        printf "%s\n" "$out" > "$4/$n.out"; echo $rc > "$4/$n.rc"' "$0" "$BIN" {} "$SCENARIOS" "$RESULTS"

pass=0 failed=0 skipped=0
for c in "${CASES[@]}"; do
    rel=${c#"$SCENARIOS"/}
    n=$(echo "$rel" | tr / _)
    rc=$(cat "$RESULTS/$n.rc")
    case $rc in
    0) pass=$((pass + 1)); [ "${UPDATE:-0}" = 1 ] && grep '^WARN' "$RESULTS/$n.out" | sed -e "s#^#$rel: #" ;; # UPDATE=1: the WARN lines of update_file (tests/lib.sh)
    2) skipped=$((skipped + 1)); [ -s "$RESULTS/$n.out" ] && echo "SKIP $rel: $(head -n 1 "$RESULTS/$n.out")" ;;
    *) failed=$((failed + 1)); echo "FAIL $rel"; sed -e 's/^/  /' "$RESULTS/$n.out" ;;
    esac
done
rm -rf "$RESULTS"
echo "scenarios: $pass passed, $failed failed, $skipped skipped"
[ $failed -eq 0 ]
