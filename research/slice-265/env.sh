# usage: . env.sh <runname>   (run dir under .tmp/slice-265/<runname>). Isolated home; tln runs with PATH2 (no roc, no gh).
R=$(git rev-parse --show-toplevel)
B=$R/.tmp/slice-265/$1
mkdir -p $B/home $B/cache $B/data $B/config $B/work $R/.tmp/tmp
export HOME=$B/home XDG_CACHE_HOME=$B/cache XDG_DATA_HOME=$B/data XDG_CONFIG_HOME=$B/config TMPDIR=$R/.tmp/tmp
unset GITHUB_TOKEN GH_TOKEN ROC_CACHE_DIR
PATH2=$R/.tmp/smoke-0.0.2/bin:$R/.tmp/smoke-0.0.2/sysbin
