# m <label> <cmd...>: run capped in the cwd, then show which roc builds ran (roc-calls.log) and clear it.
. /home/george/dev/Karakatiza666/talon/research/reify-own-pin-e2e/env2.sh
m() { r "$@"; if [ -s "$E/roc-calls.log" ]; then echo "--- roc calls:"; sed "s#$E#\$E#g" "$E/roc-calls.log" | awk '{print $1, $3, $4, $5}' | sort | uniq -c; else echo "--- roc calls: none"; fi; : > "$E/roc-calls.log"; echo; }
