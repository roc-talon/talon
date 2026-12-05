#!/usr/bin/env bash
# L2 runner: command code with the fake Fx, in a compiled basic-cli test app (TESTING.md 2.4).
# Usage: tests/commands/run.sh [filter ...]
#   UPDATE=1       write the actual output to expect/ (TW21)
#   CASES=<dir>    another case tree (the self-test of the runner uses it)
#   L2BIN=<file>   use this test app, do not build one
#   JOBS=<n>       cases at the same time
#   OPT=dev|speed  build mode of the test app (default dev, TW25). Another value: exit 2
# A case is a dir `<area>/<id>-<name>/` that has a file `entry`. The work dir is $TMPDIR/talon-l2/<case>/.
#   entry           the entry of tests/commands/main.roc: run | prompt | harness (one word)
#   fx/             the answers of the fake Fx (the table is in tests/commands/FakeFx.roc)
#   given/home/, given/project/   the start state of the dirs (the fake Fx works in them)
#   expect/stdout, expect/stderr, expect/exit, expect/calls.log, expect/tree.diff
# calls.log has one line for each Fx call, in order. A missing expected file is an empty file (exit: 0).
set -u
SELF=$(cd "$(dirname "$0")" && pwd)
. "$SELF/../../scripts/env.sh"
. "$SELF/../lib.sh"
tln_version || exit 2 # TLN_VERSION: the version that the token `<tln-version>` of a case stands for (tests/lib.sh)
CASES=${CASES:-$SELF/cases}
# The real path of TMPDIR: macOS has a trailing slash (`T//`) and the link /var -> /private/var, so the path that a process reports (getcwd) would not be the path that normalize replaces.
# On macOS the work dir has the length of `/tmp/talon-l2/<case>` (tests/lib.sh set_caseroot), because some expected sizes hold the path.
set_caseroot talon-l2

run_case() {
    local dir=$1 bin=$2 name W entry
    name=${dir#"$CASES"/}
    W=$CASEROOT/$CASEPREFIX$(echo "$name" | tr / _)
    rm -rf "$W"
    mkdir -p "$W/home" "$W/project" "$W/out" "$W/fx"
    ln -s "$SELF/../fixtures" "$W/fixtures" # the real roc outputs of tests/fixtures/check/out, for the answers of the fake probes! (slice 006)
    [ -d "$dir/given" ] && cp -a "$dir/given/." "$W/"
    [ -d "$dir/fx" ] && cp -a "$dir/fx/." "$W/fx/"
    decode_names "$W" # %3F, %3A, %5C: the names that Windows refuses (tests/lib.sh)
    # Slice 024: in a `.json` file of the given home and project (`projects.json`, a `.talon.json` with a path), `{w}` is the case dir, as in `fx/env`. The path of a project must be a real path.
    find "$W/home" "$W/project" -name '*.json' -type f -exec sed -i "s#{w}#$W#g" {} + 2> /dev/null
    expand_tree "$W" # the token <tln-version> of given/ and fx/ is the version of this tree, before the orig/ copy, so tree.diff has only the changes of the case (tests/lib.sh)
    mkdir -p "$W/orig" && cp -a "$W/home" "$W/orig/home" && cp -a "$W/project" "$W/orig/project"
    entry=$(cat "$dir/entry")
    # Slice 088f (R-LY10): a Windows root variable must be absolute on Windows (`C:/AppData/Local`), and a real path on the Linux and macOS host. A case whose `fx/` has the text `C:/` gets the link `<W>/C:` -> `home`, and the app runs in <W>, so `C:/x` is the file `<W>/home/x`. The log then has the portable text `C:/x`, not a work dir path.
    local run_in=.
    if grep -rqs 'C:/' "$dir/fx"; then ln -s home "$W/C:"; run_in=$W; fi
    (cd "$run_in" && "$bin" "$W" "$entry") > "$W/out/app.log" 2>&1
    local app_rc=$?
    [ -f "$W/out/exit" ] || { echo "  the test app wrote no exit file (exit $app_rc):"; sed -e 's/^/    /' "$W/out/app.log"; return 1; }
    for f in stdout stderr calls.log; do
        touch "$W/out/$f"
        normalize "$W" < "$W/out/$f" > "$W/out/$f.n"
    done
    tree_diff "$W" > "$W/out/tree.diff"
    local ex=$dir/expect
    if [ "${UPDATE:-0}" = 1 ]; then
        update_file "$ex/stdout" "$W/out/stdout.n" optional
        update_file "$ex/stderr" "$W/out/stderr.n" optional
        update_file "$ex/exit" "$W/out/exit"
        update_file "$ex/calls.log" "$W/out/calls.log.n" optional
        update_file "$ex/tree.diff" "$W/out/tree.diff"
        return 0
    fi
    if [ -f "$ex/exit" ]; then cp "$ex/exit" "$W/out/exit.expected"; else echo 0 > "$W/out/exit.expected"; fi
    local fail=0 report=$W/out/report
    : > "$report"
    compare_file "exit code" "$W/out/exit.expected" "$W/out/exit" >> "$report" || fail=1
    compare_file "stdout" "$ex/stdout" "$W/out/stdout.n" >> "$report" || fail=1
    # Slice 260 (G1): the Fx calls are always compared through anc_filter (tests/lib.sh). The calls on the ancestors of the work dir (`list_dirs /tmp/talon-l2`,
    # `/tmp`, `/` and the words `<dir>/talon.toml`) are left out of both files on each machine, so an expected file made under `<repo>/.tmp/tmp` (the walk up stops at the repo root)
    # passes on CI (`/tmp/talon-l2`) too. The walk past the work dir is not checked by L2.
    if [ -f "$ex/calls.log" ]; then anc_filter "$W" < "$ex/calls.log" | sed -e '\#^list_dirs /$#d' > "$W/out/calls.expected"; else : > "$W/out/calls.expected"; fi
    anc_filter "$W" < "$W/out/calls.log.n" | sed -e '\#^list_dirs /$#d' > "$W/out/calls.actual"
    if [ "$CASEROOT" = /tmp/talon-l2 ]; then
        compare_file "stderr" "$ex/stderr" "$W/out/stderr.n" >> "$report" || fail=1
    else
        # The list of dirs after $WORK in the text "Checked: ..." (the walk up from the work dir) is left out of the stderr files: the walk up stops at the repository root
        # of a work dir under the repo (.tmp/).
        sed -E 's#(Checked: .*\$WORK)(, [^, ]+)*\. Pass#\1. Pass#' "$ex/stderr" > "$W/out/stderr.expected" 2> /dev/null || : > "$W/out/stderr.expected"
        sed -E 's#(Checked: .*\$WORK)(, [^, ]+)*\. Pass#\1. Pass#' "$W/out/stderr.n" > "$W/out/stderr.actual"
        compare_file "stderr" "$W/out/stderr.expected" "$W/out/stderr.actual" >> "$report" || fail=1
    fi
    compare_file "Fx calls" "$W/out/calls.expected" "$W/out/calls.actual" >> "$report" || fail=1
    compare_file "file tree" "$ex/tree.diff" "$W/out/tree.diff" >> "$report" || fail=1
    if [ $fail = 1 ]; then cat "$report"; return 1; fi
    return 0
}

if [ "${1:-}" = --case ]; then
    run_case "$3" "$2"
    exit $?
fi

check_opt
BIN=${L2BIN:-$WORK/bin/l2}
if [ -z "${L2BIN:-}" ]; then
    "$ROC" build "$SELF/main.roc" --no-cache --opt="$OPT" --output="$BIN" > "$WORK/build-l2.log" 2>&1 ||
        { echo "build of the L2 app failed:"; cat "$WORK/build-l2.log"; exit 1; }
fi

mapfile -t ALL < <(find "$CASES" -name entry -type f -printf '%h\n' | sort)
SEL=()
for c in "${ALL[@]}"; do
    rel=${c#"$CASES"/}
    if [ $# -eq 0 ]; then SEL+=("$c"); continue; fi
    for f in "$@"; do
        case $rel in *"$f"*) SEL+=("$c"); break ;; esac
    done
done
if [ ${#SEL[@]} -eq 0 ]; then echo "commands: no case matches"; exit 1; fi

mkdir -p "$CASEROOT"
# Slice 260 (G1): an expected file made with UPDATE=1 under another work root can differ from the CI form in the stderr text "Checked: ..." (the walk up) and in a size
# that holds the work dir path. So UPDATE=1 under another root prints a warning: read each changed line (TW21).
if [ "${UPDATE:-0}" = 1 ] && [ "$CASEROOT" != /tmp/talon-l2 ]; then
    echo "WARN: UPDATE=1 with the work root $CASEROOT, not /tmp/talon-l2 (CI): the stderr walk text (\"Checked: ...\") and the sizes that hold the work dir path can differ from CI. Read each changed line (TW21)." >&2
fi
RESULTS=$(mktemp -d)
printf '%s\0' "${SEL[@]}" |
    xargs -0 -P "$(parallel_jobs)" -I{} bash -c '
        out=$("$0" --case "$1" "$2" 2>&1); rc=$?
        n=$(echo "${2#"$3"/}" | tr / _)
        printf "%s\n" "$out" > "$4/$n.out"; echo $rc > "$4/$n.rc"' "$0" "$BIN" {} "$CASES" "$RESULTS"

pass=0 failed=0
for c in "${SEL[@]}"; do
    rel=${c#"$CASES"/}
    n=$(echo "$rel" | tr / _)
    if [ "$(cat "$RESULTS/$n.rc")" = 0 ]; then
        pass=$((pass + 1))
        # UPDATE=1: the WARN lines of update_file (tests/lib.sh), such as the lines that got the token <tln-version>.
        [ "${UPDATE:-0}" = 1 ] && grep '^WARN' "$RESULTS/$n.out" | sed -e "s#^#$rel: #"
    else
        failed=$((failed + 1)); echo "FAIL $rel"; sed -e 's/^/  /' "$RESULTS/$n.out"
    fi
done
rm -rf "$RESULTS"
echo "commands: $pass passed, $failed failed"
[ $failed -eq 0 ]
