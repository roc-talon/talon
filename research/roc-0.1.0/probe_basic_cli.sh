#!/usr/bin/env bash
# Runs roc check / build / run of the two probe apps with the downloaded 0.1.0 compiler.
# Run from the repo root. Apps are in .tmp/roc-0.1.0/t/{bc,pk}/main.roc (see RELEASE.md section 7).
set -u
mkdir -p .tmp/roc-0.1.0/t/bc .tmp/roc-0.1.0/t/pk
cp research/roc-0.1.0/apps/basic_cli_hello.roc .tmp/roc-0.1.0/t/bc/main.roc
cp research/roc-0.1.0/apps/packages_probe.roc .tmp/roc-0.1.0/t/pk/main.roc
export TMPDIR=$PWD/.tmp/tmp
B=$PWD/.tmp/roc-0.1.0/x86/roc-linux_x86_64-0.1.0/roc
for d in bc pk; do for c in check build; do
  echo "######## $d: roc $c"
  flock .tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 \
    research/roc-0.1.0/run_roc.sh $B $c .tmp/roc-0.1.0/t/$d/main.roc 2>&1 | head -60
  echo "exit=${PIPESTATUS[0]}"
done; done
