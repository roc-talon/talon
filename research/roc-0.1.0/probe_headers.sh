#!/usr/bin/env bash
# Runs `roc check` on apps whose header pins a compiler version, with the downloaded 0.1.0 compiler.
# Run from the repo root. Writes the apps to .tmp/roc-0.1.0/t/h_<pin>/main.roc.
set -u
export TMPDIR=$PWD/.tmp/tmp
B=$PWD/.tmp/roc-0.1.0/x86/roc-linux_x86_64-0.1.0/roc
for v in 0.1.0 0.1.1 1.0.0 banana nightly-2026-11-30-67e986d nightly-2026-July-31-123c5d7; do
  d=.tmp/roc-0.1.0/t/h_$v; mkdir -p "$d"
  printf 'app [main!] { roc: "%s" }\n\nmain! = |_args| {\n    echo!("Hello, World!")\n    Ok({})\n}\n' "$v" > "$d/main.roc"
  echo "######## pin $v"
  flock .tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 120 \
    research/roc-0.1.0/run_roc.sh "$B" check "$d/main.roc" 2>&1 | head -25
  echo "exit=${PIPESTATUS[0]}"
done
