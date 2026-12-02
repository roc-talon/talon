#!/usr/bin/env bash
# Caches the GitHub API answers used in RELEASE.md under .tmp/roc-0.1.0/api (no token, 60 requests/hour).
# Run from the repo root. Existing files are not fetched again.
set -eu
D=.tmp/roc-0.1.0/api; mkdir -p "$D"
get() { [ -s "$D/$2" ] || curl -sS -H 'User-Agent: curl' "https://api.github.com/$1" -o "$D/$2"; }
get "repos/roc-lang/roc/releases?per_page=10" roc_releases.json
get "repos/roc-lang/roc/releases/latest" roc_latest.json
get "repos/roc-lang/roc/git/ref/tags/0.1.0" tag_0.1.0.json
get "repos/roc-lang/roc/git/ref/tags/0.1.0-RC2" tag_rc2.json
get "repos/roc-lang/roc/git/ref/tags/0.1.0_RC1" tag_rc1.json
get "repos/roc-lang/roc/compare/ee835686f9eae076bee7422c26e7cf8deb20aa0e...main" cmp_main.json
get "repos/roc-lang/roc/compare/15177e91f62cafddf5336c455e00e9f05427ac16...ee835686f9eae076bee7422c26e7cf8deb20aa0e" rc1_rc2.json
get "repos/roc-lang/nightlies/releases?per_page=100&page=1" nightlies_p1.json
get "repos/roc-lang/roc/attestations/sha256:40f3e43f762dbf18597201739a6f645badcd05edbf9ea353805c5453a9336cfd" att_roc.json
get "repos/roc-lang/basic-cli/releases?per_page=8" basic-cli.json
