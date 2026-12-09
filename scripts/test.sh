#!/usr/bin/env bash
# The fast set (TW20): check, fmt check, L0, L1, L2, L3 fast, the registry layers W0 to W2 (TESTING.md 9), and the self-test of the runners.
# Exit 0 only when every step passes.
# Usage: scripts/test.sh [step ...]    steps: check fmt l0 l1 l2 l3 w0 w1 wbuild w2 wtrap registry-contract selftest (default: all steps, with l1 last: its builds start at the start and take 30 s, so l1 waits for no build)
#        VERBOSE=1                     print the log of each step, not only of a failed one
#        ROC=<path>                    another compiler (default: the pinned nightly, scripts/env.sh)
#        OPT=dev|speed                 build mode of the test binaries (default dev; speed is LLVM; another value: exit 2, TW25)
#        SLOW=1                        also run the L3 cases with the tag slow (TW27; tests/run.sh reads it)
#        JOBS=<n>                      L0 files, L1 targets and L2/L3 cases at the same time (default: the CPU count)
#        L1_RUNS=<n>                   inputs for each roc-fuzz target (default: the line `# l1-runs: <n>` of the target file, else 20000: a fixed count, TW6). L1_SEED=<n>: the seed (default 1).
#        L1_TIME=<s>                   the time limit of one roc-fuzz run (default 120, `--time`): a run that reaches it ends and passes, with fewer inputs than its count (roc-fuzz 0.7.0).
#        L1_DIR=<dir>                  the dir of the targets (default tests/fuzz)
#        L1_HOST=<system>-<arch>       the system for the l1 support check (default: uname -s and uname -m). roc-fuzz has a platform for Linux-x86_64 and Darwin-arm64 only: another system skips l1.
#        ROC_WORKER=<path>             the compiler of the registry Worker (default: ROC_TAG_WORKER of scripts/env.sh, TW31). w0 and wbuild use it.
#        wbuild: builds the Worker and the test app of slice 111 into $WORK/worker/<stamp>/ (app.wasm and .roc-cfw/: the manual path of cloudflare-workers/README.md, no tln, no roc-cfw), safe for runs at the same time,
#            then `sync --check`. It does nothing when the stamp is up to date. The build starts at the start of the run, with the other builds, and the step waits for it (budget 90 s, TW26).
#        w2: runs worker/tests/run.mjs on the build of wbuild (W2_DIR is that dir). It never builds. `w2` alone puts `wbuild` before it, so the time of w2 is the time of the cases.
#        w0 and w1 need Node 26 or later (TW34); w1 and w2 need Miniflare (the global wrangler 4, or MINIFLARE=<dir>).
#        registry-contract (slice 224, the old step id l3w; docs/slices/224-contract-run.md): the L3 cases with the tag worker (tests/run.sh L3W_ONLY=1), with tln against the real Worker of wbuild in Miniflare
#            (tests/tools/with-worker.sh, worker/tests/serve.mjs). It never builds the Worker: `registry-contract` alone puts `wbuild` before it. It needs the tln build, Node 26 and Miniflare (as w2).
#        BUDGET_<STEP>=<s>             change the budget of one step for this run (CHECK FMT L0 L1 L2 L3 W0 W1 WBUILD W2 WTRAP REGISTRY_CONTRACT SELFTEST, TW26)
#        TEST_TIMEOUT=<s>              the time limit of one test process: a `roc test` file (l0), a fuzz run (l1), a case of l2 and of l3 (default: 3 times the budget of its step: l0 30, l1 180, l2 90, l3 180).
#                                      A process over the limit is killed and fails its step (`l0: <file>: timed out after <s> s`). The builds have no limit. L3 reads CASE_TIMEOUT first (tests/run.sh).
#        BUDGET_TOTAL=<s>              the budget of the whole run (default 180, TW20)
#        TEST_MEM_GB=<n>               the memory that this run may use (default: a third of MemAvailable). Jobs of roc = min(CPUs, (budget - reserve) / per-job peak).
#                                      The peaks (1 GB for check and l0, 2 GB for a build) and the object cache rule are in research/test-memory/RESULTS.md.
#        OBJ_KEEP=<n>                  files kept in each dir of the roc object cache (default 3). A large cache makes `roc check` use 14 GB.
# The table has the budget of each step. With OPT=dev, a step over its budget, or a run over BUDGET_TOTAL, gives a WARN line (exit code 0).
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/env.sh"
. "$ROOT/tests/lib.sh"
check_opt
RUN_START=$(date +%s.%N)
cd "$ROOT" || exit 1
prune_roc_objects
LOGS=$WORK/logs
mkdir -p "$LOGS"
STEPS=("$@")
[ ${#STEPS[@]} -eq 0 ] && STEPS=(check fmt l0 l2 l3 w0 w1 wbuild w2 wtrap registry-contract selftest l1)
# w2 runs the cases on the build of wbuild and never builds. A run with w2 and no wbuild before it gets wbuild, so the build time is the time of its own step.
# Slice 123d: wtrap (the on_trap table of the manifest, worker/tests/trap-table.mjs) also reads the build of wbuild.
_s=(); _seen=0
for _x in "${STEPS[@]}"; do
    [ "$_x" = wbuild ] && _seen=1
    if { [ "$_x" = w2 ] || [ "$_x" = wtrap ] || [ "$_x" = registry-contract ]; } && [ $_seen = 0 ]; then _s+=(wbuild); _seen=1; fi
    _s+=("$_x")
done
STEPS=("${_s[@]}")

# Roc files with a header: the apps and packages of Talon. The l0 files (UNIT: the drivers of the unit modules in tests/unit, and the tests of the packages, `unit_files` of tests/lib.sh) are not here: `roc test` in the l0 step fails on every error
# and on every warning that `roc check` reports for them (exit 1 and exit 2, research/check-speed/RESULTS.md), so a second compile in `check` finds nothing new.
# tests/selftest.sh has the rows that keep this true (slice P1 section 5).
mapfile -t UNIT < <(unit_files | sort -u)
mapfile -t APPS < <({ echo cli/main.roc; echo cli/fxprobe.roc; echo cli/flowprobe.roc; echo cli/lib/main.roc; echo tests/commands/main.roc; echo bot/main.roc; echo bot/lib/main.roc
    ls packages/*/main.roc 2> /dev/null; } | sort -u)

# run_limited <s> <cmd...>: run the command with a time limit. Exit 124 when it ran out of time: the TERM signal goes to the process group, and 5 s later a KILL (a fuzz target can ignore TERM).
# GNU timeout (gnutimeout, or gtimeout on macOS) is first: the `timeout` of uutils coreutils waits 0.1 s before it ends, on each call.
for TIMEOUT_BIN in gnutimeout gtimeout timeout; do command -v "$TIMEOUT_BIN" > /dev/null 2>&1 && break; done
export TIMEOUT_BIN
run_limited() { "$TIMEOUT_BIN" -k 5 "$@"; local rc=$?; [ $rc = 137 ] && rc=124; return $rc; }
# limit_of <step>: the limit of one test process of the step: TEST_TIMEOUT, else 3 times the budget of the step (seconds, TW26).
limit_of() { if [ -n "${TEST_TIMEOUT:-}" ]; then echo "$TEST_TIMEOUT"; else awk -v b="${BUDGET[$1]}" 'BEGIN { printf "%g\n", b * 3 }'; fi; }

# The calls run in parallel (at most JOBS), as l0 does. The report is in the order of APPS.
# cli/main.roc goes first and alone: it fills the roc cache with the modules that the other apps share. With a cold cache (after an edit in cli/lib)
# the 5 apps at the same time took 8.5 s, and this order 5 s (research/check-speed/RESULTS.md).
step_check() {
    local rc=0 f n dir=$LOGS/check
    rm -rf "$dir"
    mkdir -p "$dir"
    check_one() {
        n=${1//\//_}
        "$ROC" check "$1" > "$2/$n.log" 2>&1; echo $? > "$2/$n.rc"
    }
    check_one cli/main.roc "$dir"
    export -f check_one
    export ROC
    printf '%s\0' "${APPS[@]}" | grep -zv '^cli/main.roc$' | xargs -0 -P "$(roc_jobs 0 "$CHECK_MB")" -I{} bash -c 'check_one "$1" "$2"' _ {} "$dir"
    for f in "${APPS[@]}"; do
        n=$(l0_name "$f")
        [ "$(cat "$dir/$n.rc")" = 0 ] && continue
        cat "$dir/$n.log"
        echo "^^^ roc check $f (exit $(cat "$dir/$n.rc"))"
        rc=1
    done
    return $rc
}
# The files under `given/` and `tests/fixtures/` are fixtures: some are not valid Roc on purpose (a bad header, slice 002; a syntax error, slice 006), and their line numbers are in the expected outputs.
step_fmt() { "$ROC" fmt --check $(find cli tests bot $(ls -d packages 2> /dev/null) -name '*.roc' -not -path '*/given/*' -not -path 'tests/fixtures/*' | sort); }
# The files run in parallel (at most JOBS). The report is in the order of UNIT.
# Slice 036b3: xargs starts the files in the order of the last run, the slowest first ($L0_TIMES, "<ms> <file>"), so the last jobs are short and no job runs alone at the end (12 jobs, the times of one run: alphabetical 7.4 s, slowest first 6.7 s). A file that has no time yet goes first. Each roc process gets L0_THREADS compile threads (default 1, `roc test --jobs`): the default of roc is one thread for each CPU, and 12 processes
# with 24 threads each spend 2 times the CPU time (docs/slices/036b3-module-split.md).
# Slice P1 5b (research/l0-time/RESULTS.md): the unit files are modules, and 9 drivers import them (slice 223 added l0-9), so a process compiles the shared modules of the design once for about 10 files, not once for each file (86 processes: 43 s of CPU, 12 processes: 25 s).
# With about 12 processes, 2 threads for each process are faster than 1.
L0_TIMES=$WORK/l0-times
L0_THREADS=${L0_THREADS:-2}
l0_order() {
    touch "$L0_TIMES"
    printf '%s\n' "${UNIT[@]}" | awk 'FILENAME == ARGV[1] { t[$2] = $1; next } { print (($0 in t) ? t[$0] : 999999999) " " $0 }' "$L0_TIMES" - | sort -rn -s -k1,1 | cut -d' ' -f2-
}
# ms_since <start>: the milliseconds from a `date +%s.%N` time to now.
ms_since() { awk -v a="$(date +%s.%N)" -v b="$1" 'BEGIN { printf "%d\n", (a - b) * 1000 }'; }
l0_name() { echo "${1//\//_}"; }
step_l0() {
    local rc=0 f n dir=$LOGS/l0
    rm -rf "$dir"
    mkdir -p "$dir"
    unit_modules_check tests/unit || rc=1
    export -f run_limited ms_since
    export L0_THREADS
    l0_order | tr '\n' '\0' | xargs -0 -P "$(roc_jobs "$BUILD_RESERVE_MB" "$CHECK_MB")" -I{} bash -c '
        n=${1//\//_}
        s=$(date +%s.%N)
        # roc test exits 1 on a failed expect and on a compile error, 124 when it ran out of time (run_limited)
        run_limited "$3" "$ROC" test "$1" --no-cache --jobs="$4" > "$2/$n.log" 2>&1; echo $? > "$2/$n.rc"
        ms_since "$s" > "$2/$n.ms"' _ {} "$dir" "$(limit_of l0)" "$L0_THREADS"
    for f in "${UNIT[@]}"; do
        n=$(l0_name "$f")
        [ -f "$dir/$n.ms" ] && echo "$(cat "$dir/$n.ms") $f"
    done > "$L0_TIMES.new" && mv "$L0_TIMES.new" "$L0_TIMES"
    for f in "${UNIT[@]}"; do
        n=$(l0_name "$f")
        if [ "$(cat "$dir/$n.rc")" = 0 ]; then
            echo "$f: $(grep -h 'passed' "$dir/$n.log" | head -n 1)"
        elif [ "$(cat "$dir/$n.rc")" = 124 ]; then
            echo "l0: $f: timed out after $(limit_of l0) s"; tail -n 20 "$dir/$n.log"; rc=1
        else
            echo "$f: FAILED"; cat "$dir/$n.log"; rc=1
        fi
    done
    return $rc
}
# L1 (TESTING.md 4): the roc-fuzz targets `tests/fuzz/*.roc`, one process for each target, at most JOBS at the same time. A target is built with `roc build --fuzz`, which needs LLVM
# (`--opt=dev` gives an error), so the build is always `--opt=speed` and does not follow OPT. It runs the count of the target (l1_runs_of) with the seed L1_SEED (TW6: a fixed count, no `--time`), in its own dir
# `$WORK/l1/<name>/` that is new for each run (the corpus `.roc-fuzz/` is made there, never in the repo, and a run never starts from an old corpus). A failure saves the input under
# `$WORK/l1/<name>/rep/failures/`: the report names the file and the command that replays it. TW5: the minimized input becomes an `expect` of L0 before the fix.
# The run count of one target: L1_RUNS when it is set (the nightly run sets a long one for all targets), else the line `# l1-runs: <n>` of the target file, else 20000.
# A target with a costly property keeps its own small count in the fast set (TESTING.md 1: the long runs are for the nightly run).
L1_SEED=${L1_SEED:-1}
L1_TIME=${L1_TIME:-120}
L1_DIR=${L1_DIR:-tests/fuzz}
l1_runs_of() {
    local n
    [ -n "${L1_RUNS:-}" ] && { echo "$L1_RUNS"; return; }
    n=$(sed -n 's/^# l1-runs: \([0-9][0-9]*\)$/\1/p' "$1" | head -n 1)
    echo "${n:-20000}"
}
l1_targets() { # the targets of the step, nothing on a system that has no roc-fuzz platform
    case ${L1_HOST:-$(uname -s)-$(uname -m)} in
    Linux-x86_64 | Darwin-arm64) ls "$L1_DIR"/*.roc 2> /dev/null | sort ;;
    esac
}
# The builds start with the other builds (plan_builds), so the LLVM build of a target runs while check, fmt and l0 run. The dirs are new for each run (the corpus `.roc-fuzz/` is made there,
# never in the repo, and a run never starts from an old corpus).
l1_build() { # l1_build <target.roc> <dir>
    local name d
    name=$(basename "$1" .roc)
    d=$2/$name
    mkdir -p "$d"
    "$ROC" build --fuzz --opt=speed ${BUILD_THREADS:+--jobs="$BUILD_THREADS"} "$1" --output="$d/target" > "$d/build.log" 2>&1
    echo $? > "$d/build.rc"
}
l1_run() { # l1_run <target.roc> <dir>: wait for the build, run the target with its count. The exit code is in <dir>/<name>/run.rc
    local name d runs
    name=$(basename "$1" .roc)
    d=$2/$name
    until [ -f "$d/build.rc" ]; do
        kill -0 "${BUILD_PID:-}" 2> /dev/null || [ -f "$d/build.rc" ] || return 0
        sleep 0.05
    done
    [ "$(cat "$d/build.rc")" = 0 ] || return 0
    runs=$(l1_runs_of "$1")
    ( cd "$d" && run_limited "$L1_LIMIT" ./target run --runs="$runs" --seed="$L1_SEED" --time="$L1_TIME" --report-dir="$d/rep" > "$d/run.log" 2>&1; echo $? > "$d/run.rc" )
}
step_l1() {
    local rc=0 f name d dir=$WORK/l1 targets
    mapfile -t targets < <(l1_targets)
    if [ ${#targets[@]} -eq 0 ]; then
        case ${L1_HOST:-$(uname -s)-$(uname -m)} in
        Linux-x86_64 | Darwin-arm64) echo "l1: no target in $L1_DIR" ;;
        *) echo "l1: skipped, roc-fuzz has no platform for ${L1_HOST:-$(uname -s)-$(uname -m)}" ;;
        esac
        return 0
    fi
    export -f l1_run l1_runs_of run_limited
    L1_LIMIT=$(limit_of l1)
    export ROC L1_RUNS L1_SEED L1_TIME BUILD_PID L1_LIMIT
    printf '%s\0' "${targets[@]}" | xargs -0 -P "${#targets[@]}" -I{} bash -c 'l1_run "$1" "$2"' _ {} "$dir"
    for f in "${targets[@]}"; do
        name=$(basename "$f" .roc)
        d=$dir/$name
        if [ ! -f "$d/build.rc" ]; then
            echo "$f: FAILED, no result"; rc=1
        elif [ "$(cat "$d/build.rc")" != 0 ]; then
            echo "$f: FAILED, the build"; cat "$d/build.log"; rc=1
        elif [ "$(cat "$d/run.rc" 2> /dev/null)" = 124 ]; then
            echo "l1: $f: timed out after $L1_LIMIT s (seed $L1_SEED, $(l1_runs_of "$f") runs)"; tail -n 20 "$d/run.log"; rc=1
        elif [ "$(cat "$d/run.rc" 2> /dev/null)" = 0 ]; then
            echo "$f: $(grep -h 'exploration' "$d/run.log" | head -n 1)"
        else
            echo "$f: FAILED (exit $(cat "$d/run.rc" 2> /dev/null), seed $L1_SEED, $(l1_runs_of "$f") runs)"
            grep -v -e '^INFO' -e '^#' -e '^"' -e '^######' "$d/run.log" | head -n 40
            for a in "$d"/rep/failures/*; do
                [ -f "$a" ] && echo "replay: $d/target replay $a"
            done
            rc=1
        fi
    done
    return $rc
}
# l2: the runner starts the test app once for each case. A wrapper app puts the time limit on each start and prints the case name on a timeout (the runner shows it with the failed case).
step_l2() {
    wait_build l2 || return 1
    printf '#!/usr/bin/env bash\n%s -k 5 %s %s "$@"\nrc=$?\n[ $rc = 137 ] && rc=124\n[ $rc = 124 ] && echo "l2: case $(basename "$1"): timed out after %s s"\nexit $rc\n' \
        "$(command -v "$TIMEOUT_BIN")" "$(limit_of l2)" "$WORK/bin/l2" "$(limit_of l2)" > "$WORK/bin/l2-limited"
    chmod +x "$WORK/bin/l2-limited"
    L2BIN=$WORK/bin/l2-limited tests/commands/run.sh
}
# l3: tests/run.sh has the limit of a case already (CASE_TIMEOUT, exit 124), so test.sh gives it the limit of the step.
step_l3() { wait_build tln && wait_build fxprobe && wait_build flowprobe && CASE_TIMEOUT=${CASE_TIMEOUT:-$(limit_of l3)} TLN=$WORK/bin/tln tests/run.sh; }
# --- The registry layers W0 to W2 (TESTING.md 9, docs/registry/PLAN.md B). The tests are in worker/tests/, sql/tests/. ---
ROC_WORKER=${ROC_WORKER:-$ROOT/cloudflare-workers/.cache/nightlies/$ROC_TAG_WORKER/roc}
need_node() { # TW34: Node 26 or later (JSPI, node:sqlite). No step runs npm install.
    command -v node > /dev/null 2>&1 || { echo "$1: node is missing (Node 26 or later)"; return 1; }
    [ "$(node -p 'process.versions.node.split(".")[0]')" -ge 26 ] || { echo "$1: Node 26 or later is needed, this is $(node --version)"; return 1; }
}
# records (slice 104, TW31): format and `roc test` of packages/records with the CLI compiler and with the worker compiler (R-PK7).
step_records() {
    local rc=0 r
    for r in "$ROC" "$ROC_WORKER"; do
        "$r" fmt --check packages/records/*.roc packages/records/tests/*.roc || rc=1
        run_limited "$(limit_of w0)" "$r" test packages/records/tests/w0.roc --no-cache || rc=1
    done
    return $rc
}
# w0: the frame checks of worker/, the format of its Roc files, and `roc test` of the pure modules (worker/lib/) with the worker compiler.
step_w0() {
    local rc=0
    worker/tests/frame.sh || rc=1
    "$ROC_WORKER" fmt --check $(find worker -name '*.roc' -not -path 'worker/.roc-cfw/*' | sort) || rc=1
    unit_modules_check worker/tests/unit || rc=1
    run_limited "$(limit_of w0)" "$ROC_WORKER" test worker/tests/unit/w0.roc --no-cache || rc=1
    step_records || rc=1
    return $rc
}
step_w1() { need_node w1 && run_limited "$(limit_of w1)" node sql/tests/run.mjs; }
step_wbuild() { need_node wbuild && wait_build "worker.$$"; }
# wtrap (slice 123d, Registry R-AP82): the on_trap table of app.wasm against the table of the design. No route of the Worker traps, so no W2 case can see it.
step_wtrap() {
    [ -f "$LOGS/worker-dir.$$" ] || { echo "wtrap: this run has no Worker build: the step wbuild did not run or failed. wtrap does not build."; return 1; }
    need_node wtrap && node worker/tests/trap-table.mjs "$(cat "$LOGS/worker-dir.$$")"
}
step_w2() {
    [ -f "$LOGS/worker-dir.$$" ] || { echo "w2: this run has no Worker build: the step wbuild did not run or failed. w2 does not build."; return 1; }
    need_node w2 && W2_DIR=$(cat "$LOGS/worker-dir.$$") W2_ARCHIVE_WASM=$(cat "$LOGS/worker-archive.$$" 2> /dev/null) run_limited "$(limit_of w2)" node worker/tests/run.mjs
}
# worker_build: app.wasm with the worker compiler, the shim copy, and `sync --check` (R-WH12: the same two steps as `tln run build`, without tln and roc-cfw).
# The mode is always --opt=speed, and OPT does not change it: on nightly 2026-10-31 the wasm32 --opt=dev backend gives wrong code for I128 to_u8_try, to_u16_try, to_i8_try and
# to_i16_try (3 gives Err(OutOfRange)), so a D1 BLOB or small integer field fails to read (research/roc-dev-wasm32-narrow/README.md). A Worker is never built with dev.
# Safe for runs at the same time (several agents run this script): the build of one stamp is the dir $WORK/worker/<stamp>/ with app.wasm and .roc-cfw/. The stamp is the checksum of the
# Roc sources of the Worker and of packages/records, the compiler tag and the mode. A build goes to a dir `.tmp.<run>` and is renamed to its stamp name (worker_publish): a run uses only
# the dir of its own stamp (W2_DIR), and no run changes a finished dir. Two runs with one stamp: both may build, the first rename wins. A warm run finds the dir and does not build.
# The 3 newest stamp dirs stay (worker_prune). worker/app.wasm and worker/.roc-cfw/ (for `wrangler dev`) are not written by the tests, and the tests do not read them.
WORKER_OPT=speed
worker_build() { # worker_build <run id>: the id (the pid of test.sh) names the files of this run
    local rid=$1 d=$ROOT/worker hash stamp root=$WORK/worker tmp final out rc chk
    stamp=$(worker_stamp)
    final=$root/$stamp
    mkdir -p "$root"
    archive_build "$rid" "$stamp" &
    local apid=$!
    if [ -f "$final/app.wasm" ] && [ -f "$final/.roc-cfw/index.js" ]; then
        echo "worker: the build $stamp is up to date, no build"
    else
        tmp=$root/.tmp.$rid
        rm -rf "$tmp"
        mkdir -p "$tmp"
        out=$tmp/roc-build.out
        ( cd "$d" && "$ROC_WORKER" build --target=wasm32 --no-cache --opt="$WORKER_OPT" ${BUILD_THREADS:+--jobs="$BUILD_THREADS"} --output="$tmp/app.wasm" main.roc ) > "$out" 2>&1
        rc=$?
        cat "$out"
        roc_build_ok "$rc" "$out" || { rm -rf "$tmp"; return 1; }
        rm -f "$out"
        hash=$(sed -n 's#.*roc-cloudflare-workers/releases/download/[^/]*/\([A-Za-z0-9]*\)\.tar\.zst.*#\1#p' "$d/main.roc" | head -n 1)
        [ -d "$ROC_CACHE_DIR/packages/$hash/js" ] || { echo "worker: the platform is not in the roc cache: $ROC_CACHE_DIR/packages/$hash"; rm -rf "$tmp"; return 1; }
        cp -r "$ROC_CACHE_DIR/packages/$hash/js" "$tmp/.roc-cfw"
        worker_publish "$tmp" "$final" || { echo "worker: could not make $final"; return 1; }
    fi
    worker_prune "$root" 3 "$final"
    echo "$final" > "$LOGS/worker-dir.$rid"
    wait "$apid"
    # sync --check in a private copy of the project (the entry file imports ./.roc-cfw/ by a relative path): this run reads only its own stamp dir.
    chk=$(mktemp -d "$root/.tmp.chk.XXXXXX") || return 1
    cp -r "$final/.roc-cfw" "$final/app.wasm" "$d/worker.js" "$d/wrangler.toml" "$d/main.roc" "$chk/"
    ( cd "$chk" && node .roc-cfw/cli.mjs sync --check --file main.roc )
    rc=$?
    rm -rf "$chk"
    return $rc
}
# archive_build <run id> <stamp>: the W2 test app of slice 111 (worker/archive-test.roc, the archive cases) in its own stamp dir $WORK/worker-archive/<stamp>/archive-test.wasm,
# with the compiler and the mode of the Worker, at the same time as the Worker build. The stamp of the Worker covers it (it is a file of worker/). Safe for runs at the same time
# (worker_publish). A failed build does not fail the Worker build: $LOGS/worker-archive.<run id> is then empty, and run.mjs fails only the cases with the file `app`.
archive_build() {
    local rid=$1 root=$WORK/worker-archive final tmp log=$LOGS/worker-archive-build.$1.log
    final=$root/$2
    : > "$LOGS/worker-archive.$rid"
    mkdir -p "$root"
    if [ ! -f "$final/archive-test.wasm" ]; then
        tmp=$root/.tmp.$rid
        rm -rf "$tmp"; mkdir -p "$tmp"
        ( cd "$ROOT/worker" && "$ROC_WORKER" build --target=wasm32 --no-cache --opt="$WORKER_OPT" ${BUILD_THREADS:+--jobs="$BUILD_THREADS"} --output="$tmp/archive-test.wasm" archive-test.roc ) > "$log" 2>&1
        roc_build_ok $? "$log" > /dev/null 2>&1 || { echo "worker: the build of archive-test.roc failed (only the cases with the file app fail): $log"; rm -rf "$tmp"; return 0; }
        worker_publish "$tmp" "$final" || { echo "worker: could not make $final"; return 0; }
    fi
    worker_prune "$root" 3 "$final"
    echo "$final/archive-test.wasm" > "$LOGS/worker-archive.$rid"
}
# registry-contract (slice 224, the old step id l3w): the L3 cases with the tag worker, on the Worker build of wbuild (L3W_DIR) and the tln build. Each case starts its own Worker (about 1 s) in the network namespace of the case,
# on the fixed port 8787 (tests/tools/with-worker.sh). Without a namespace (no bwrap, or BWRAP=0) the port is shared, so the cases run one at a time.
step_registry-contract() {
    [ -f "$LOGS/worker-dir.$$" ] || { echo "registry-contract: this run has no Worker build: the step wbuild did not run or failed. registry-contract does not build the Worker."; return 1; }
    need_node registry-contract || return 1
    wait_build tln || return 1
    local jobs=${JOBS:-}
    { [ "${BWRAP:-1}" != 0 ] && command -v bwrap > /dev/null 2>&1 && bwrap --dev-bind / / --unshare-net true > /dev/null 2>&1; } || jobs=1
    JOBS=$jobs L3W_DIR=$(cat "$LOGS/worker-dir.$$") L3W_ONLY=1 NODE=$(command -v node) CASE_TIMEOUT=${CASE_TIMEOUT:-$(limit_of registry-contract)} TLN=$WORK/bin/tln tests/run.sh
}
# The self-test gets the Worker build of this run, when it has one (the rows of s_l3w, slice 224, the step registry-contract); else those rows are skipped.
step_selftest() { wait_build l2 && SELFTEST_L2BIN=$WORK/bin/l2 SELFTEST_W_DIR=$(cat "$LOGS/worker-dir.$$" 2> /dev/null) tests/selftest.sh; }

# The slow part of L2, L3 and the self-test is `roc build` of the test apps (LLVM: 90 s each, --opt=dev: 2 to 5 s). So the builds start
# together at the start (the machine has many cores), and each build is made once: the self-test shares the L2 app.
# A build uses up to BUILD_MB of memory, so at most BUILD_JOBS run at the same time (4 with the default budget).
# build_start <name> <main.roc> adds a build to the list. build_launch starts the list in the background. wait_build <name>: wait for it, print the log of a failure.
CHECK_MB=1000 BUILD_MB=2000
declare -A BUILD_WANT
BUILD_LIST=()
BUILD_RESERVE_MB=0
build_start() { rm -f "$LOGS/build-$1.rc"; BUILD_WANT[$1]=1; BUILD_LIST+=("$1 $2"); }
build_one() { # build_one <name> <main.roc>. A name l1-<target> is an L1 target: `roc build --fuzz` in its own dir under $WORK/l1 (LLVM only, it does not follow OPT)
    if [ "${1#worker.}" != "$1" ]; then # worker.<pid of the run>: the names of the files hold the pid, so runs at the same time do not share them
        local t0
        t0=$(date +%s.%N)
        worker_build "${1#worker.}" > "$LOGS/build-$1.log" 2>&1
        local rc=$?
        awk -v a="$(date +%s.%N)" -v b="$t0" 'BEGIN { printf "%.3f\n", a - b }' > "$LOGS/build-$1.sec"
        echo $rc > "$LOGS/build-$1.rc"
        return 0
    fi
    if [ "${1#l1-}" != "$1" ]; then
        l1_build "$2" "$WORK/l1"
        cp "$WORK/l1/${1#l1-}/build.rc" "$LOGS/build-$1.rc"
        return 0
    fi
    # --no-cache: a build that reads cached objects (objects-v7) gives a bad app on this nightly (the L2 app crashed in 37 to 42 of 93 cases after any earlier build, also of the same sources
    # or of another app), and --no-cache is also faster than a build that writes the cache (research/roc-object-cache/RESULTS.md).
    "$ROC" build "$2" --no-cache --opt="$OPT" ${BUILD_THREADS:+--jobs="$BUILD_THREADS"} --output="$WORK/bin/$1" > "$LOGS/build-$1.log" 2>&1
    echo $? > "$LOGS/build-$1.rc"
}
build_launch() {
    [ ${#BUILD_LIST[@]} -gt 0 ] || return 0
    local n
    n=$(roc_jobs 0 "$BUILD_MB")
    [ "$n" -gt ${#BUILD_LIST[@]} ] && n=${#BUILD_LIST[@]}
    export -f build_one l1_build worker_build archive_build worker_stamp worker_publish worker_prune roc_build_ok
    export ROC ROC_WORKER ROC_TAG_WORKER WORKER_OPT ROOT OPT WORK LOGS BUILD_THREADS
    ( printf '%s\n' "${BUILD_LIST[@]}" | xargs -P "$n" -L1 bash -c 'build_one "$@"' _ ) &
    BUILD_PID=$!
}
wait_build() {
    [ -n "${BUILD_WANT[$1]:-}" ] || return 0
    until [ -f "$LOGS/build-$1.rc" ]; do
        kill -0 "${BUILD_PID:-}" 2> /dev/null || [ -f "$LOGS/build-$1.rc" ] || { echo "build of $1 did not run"; return 1; }
        sleep 0.05
    done
    [ "$(cat "$LOGS/build-$1.rc")" = 0 ] || { echo "build of $1 failed:"; cat "$LOGS/build-$1.log"; return 1; }
}

# The budget of each step in seconds (TW26). BUDGET_<STEP> changes one for this run.
declare -A BUDGET=([check]=10 [fmt]=5 [l0]=10 [l1]=60 [l2]=30 [l3]=60 [w0]=10 [w1]=15 [wbuild]=90 [w2]=45 [wtrap]=5 [registry-contract]=15 [selftest]=20)
for s in "${!BUDGET[@]}"; do
    v=BUDGET_${s^^}; v=${v//-/_}
    [ -n "${!v:-}" ] && BUDGET[$s]=${!v}
done
BUDGET_ALL=${BUDGET_TOTAL:-180}
over() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a > b) }'; } # over <seconds> <budget>

declare -A RESULT TIME RAW
total=0
plan_builds() {
    local s
    for s in "${STEPS[@]}"; do
        case $s in
        l2 | selftest) [ -z "${BUILD_WANT[l2]:-}" ] && build_start l2 tests/commands/main.roc ;;
        l1) rm -rf "$WORK/l1"; mkdir -p "$WORK/l1"
            while read -r t; do [ -n "$t" ] && build_start "l1-$(basename "$t" .roc)" "$t"; done < <(l1_targets) ;;
        wbuild) build_start "worker.$$" worker/main.roc ;;
        l3) [ -z "${BUILD_WANT[tln]:-}" ] && build_start tln cli/main.roc; build_start fxprobe cli/fxprobe.roc; build_start flowprobe cli/flowprobe.roc ;;
        registry-contract) [ -z "${BUILD_WANT[tln]:-}" ] && build_start tln cli/main.roc ;;
        esac
    done
    # The l0 step runs while the builds run: it keeps the memory of the n largest builds that run at the same time free.
    local n b
    n=$(roc_jobs 0 "$BUILD_MB")
    [ "$n" -gt ${#BUILD_LIST[@]} ] && n=${#BUILD_LIST[@]}
    BUILD_RESERVE_MB=$(for b in "${BUILD_LIST[@]}"; do build_mb "${b%% *}"; done | sort -rn | head -n "$n" | awk '{ s += $1 } END { print s + 0 }')
}
# build_mb <name>: the peak memory of one build (MB). With 1 thread (BUILD_THREADS=1, dev) only l2 and tln (the apps that import all of lib) reach BUILD_MB:
# measured 2026-10-27 (research/test-memory/RESULTS.md 6): l2 1.97 GB, tln 2.12 GB, flowprobe 0.67, fxprobe 0.32, l1 targets 0.32 to 1.34 GB. With all threads or LLVM, each build gets BUILD_MB.
SMALL_BUILD_MB=1400
build_mb() {
    case $1 in
    l2 | tln) echo "$BUILD_MB" ;;
    *) [ "${BUILD_THREADS:-}" = 1 ] && [ "$OPT" = dev ] && echo "$SMALL_BUILD_MB" || echo "$BUILD_MB" ;;
    esac
}
# Slice 036b3: a build gets BUILD_THREADS compile threads (`roc build --jobs`) when the run has the l0 step and OPT=dev. The builds run while l0 runs, and 6 builds with 24 threads each (the default of roc: one for each CPU)
# took the CPU of l0 (l0: 8.9 s, with 1 thread for each build: 6.5 s). Without l0, or with OPT=speed (an LLVM build is the slow step of that mode), a build keeps all threads.
case " ${STEPS[*]} " in
*" l0 "*) [ "$OPT" = dev ] && BUILD_THREADS=${BUILD_THREADS:-1} ;;
esac
plan_builds
start_builds() { build_launch; }
# The check step goes first when it is the first step: it runs alone (3 s). With the builds at the same time (the machine has all its cores busy) it took 13 s and went over its budget.
[ "${STEPS[0]}" = check ] || start_builds
for s in "${STEPS[@]}"; do
    start=$(date +%s.%N)
    "step_$s" > "$LOGS/$s.log" 2>&1
    rc=$?
    [ "$s" = check ] && [ "${STEPS[0]}" = check ] && start_builds
    RAW[$s]=$(awk -v a="$(date +%s.%N)" -v b="$start" 'BEGIN { printf "%.3f", a - b }')
    # wbuild: the time of the step is the time of the build itself (it runs in the background from the start of the run), not the wait that is left.
    [ "$s" = wbuild ] && [ -f "$LOGS/build-worker.$$.sec" ] && RAW[$s]=$(cat "$LOGS/build-worker.$$.sec")
    TIME[$s]=$(printf '%.1f' "${RAW[$s]}")
    if [ $rc -eq 0 ]; then
        RESULT[$s]=pass
        [ "${VERBOSE:-0}" = 1 ] && cat "$LOGS/$s.log"
    else
        RESULT[$s]=FAIL
        total=1
        echo "== $s: FAIL (log: $LOGS/$s.log)"
        tail -n "${TAIL:-60}" "$LOGS/$s.log"
    fi
done
echo
printf '%-10s %-6s %-8s %s\n' step result seconds budget
for s in "${STEPS[@]}"; do printf '%-10s %-6s %-8s %s\n' "$s" "${RESULT[$s]}" "${TIME[$s]}" "${BUDGET[$s]:-}"; done
# The WARN lines are for OPT=dev only (TW26): the LLVM build of OPT=speed is slow on purpose.
if [ "$OPT" = dev ]; then
    for s in "${STEPS[@]}"; do
        [ -n "${BUDGET[$s]:-}" ] && over "${RAW[$s]}" "${BUDGET[$s]}" &&
            echo "WARN $s: ${TIME[$s]} s is over the budget of ${BUDGET[$s]} s (TW20)"
    done
    run_s=$(awk -v a="$(date +%s.%N)" -v b="$RUN_START" 'BEGIN { printf "%.3f", a - b }')
    over "$run_s" "$BUDGET_ALL" && echo "WARN total: $(printf '%.1f' "$run_s") s is over $BUDGET_ALL s (TW20)"
fi
exit $total
