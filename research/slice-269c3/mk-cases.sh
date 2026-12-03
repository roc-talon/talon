#!/usr/bin/env bash
# Slice 269c3 (test agent): makes the given and fx trees of the L2 cases tests/commands/cases/*/rc3*. Run from the repo root. The rules, the commands and the expect files are written by hand or baked (see docs/slices/269c-release-selection.md, "269c3 tests").
set -eu
C=tests/commands/cases
ROC_FILE=$C/upgrade/ur11-real-clock-nightlies/given/home/.cache/roc/toolchains/nightly-2026-10-10-0e0e0e0/roc
SHA=sha256:b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78
rel() { printf '{"tag_name":"%s","draft":false,"prerelease":false,"published_at":"%s","assets":[{"name":"roc-linux_x86_64-%s.tar.gz","size":95000001,"digest":"%s","browser_download_url":"https://github.com/roc-lang/roc/releases/download/%s/roc-linux_x86_64-%s.tar.gz"}]}' "$1" "$2" "$1" "$SHA" "$1" "$1"; }
nrel() { printf '{"tag_name":"%s","draft":false,"prerelease":false,"published_at":"%s","assets":[{"name":"roc_nightly-linux_x86_64-%s.tar.gz","size":95000001,"digest":"%s","browser_download_url":"https://github.com/roc-lang/nightlies/releases/download/%s/roc_nightly-linux_x86_64-%s.tar.gz"}]}' "$1" "$2" "${1#nightly-}" "$SHA" "$1" "${1#nightly-}"; }
list() { local out="[" sep=""; for r in "$@"; do out="$out$sep
$r"; sep=","; done; printf '%s\n]\n' "$out"; }
# toolchain <case dir> <home> <id> <published_at>: an installed compiler (the `.talon.json` has the time).
toolchain() {
  local t=$1/given/$2/.cache/roc/toolchains/$3
  mkdir -p "$t"; cp $ROC_FILE "$t/roc"
  printf '{"format":1,"id":"%s","url":"http://127.0.0.1:1/dl/%s","sha256":"00","sha256_source":"github-digest","typed":"%s","compat":null,"installed_at":"2026-10-01T12:00:00Z","published_at":"%s"}\n' "$3" "$3" "$3" "$4" > "$t/.talon.json"
}
# The same-day pair: by the tag text FFFFFFF is the later, by the time AAAAAAA is (15:00 against 10:00).
EARLY=nightly-2026-10-18-fffffff; LATE=nightly-2026-10-18-aaaaaaa
# The 2 lines: the release 0.1.0 is older by date than the nightly (RQ1 (a): the release is first).
N_NEW=nightly-2026-10-20-bbbbbbb

# rc30 (proxy): B12, R-SO24 rank 6 with no default-roc and no pin. 3 homes. home: the same-day pair. home2: a release and a later nightly. home3: the same-day pair and a release.
D=$C/proxy/rc30-newest-same-day
rm -rf "$D/fx" "$D/given" "$D/entry"; mkdir -p "$D/fx" "$D/given/home" "$D/given/home2" "$D/given/home3" "$D/given/project" "$D/expect"
echo commands > "$D/entry"
P=$C/proxy/px1-flow
cp $P/fx/jobs $P/fx/exec $P/fx/gitdirs $P/fx/path-roc "$D/fx/"
printf 'HOME={w}/home\nTALON_NOW=2026-10-22T12:00:00Z\nTALON_REGISTRY=direct\n' > "$D/fx/env"
toolchain $D home $EARLY 2026-10-18T10:00:00Z; toolchain $D home $LATE 2026-10-18T15:00:00Z
toolchain $D home2 0.1.0 2026-10-02T12:00:00Z; toolchain $D home2 $N_NEW 2026-10-20T09:00:00Z
toolchain $D home3 $EARLY 2026-10-18T10:00:00Z; toolchain $D home3 $LATE 2026-10-18T15:00:00Z; toolchain $D home3 0.1.0 2026-10-02T12:00:00Z
cat > $D/fx/commands <<'EOT'
@roc version
@roc version env:HOME={w}/home2
@roc version env:HOME={w}/home3
EOT

# rc31 (setup): B12, R-ST16 (13a2) with no default-roc. 2 homes. home: the same-day pair. home2: a release and a later nightly.
D=$C/setup/rc31-newest-same-day
S=$C/setup/st8-first-default
rm -rf "$D/fx" "$D/given" "$D/entry"; mkdir -p "$D/fx" "$D/given/project" "$D/expect"
echo commands > "$D/entry"
cp $S/fx/env $S/fx/platform "$D/fx/"
for h in home home2; do mkdir -p $D/given/$h/.local/bin; done
cp -a $S/given/home5/.local/. $D/given/home/.local/ 2>/dev/null || true
cp -a $S/given/home5/.local/. $D/given/home2/.local/ 2>/dev/null || true
toolchain $D home $EARLY 2026-10-18T10:00:00Z; toolchain $D home $LATE 2026-10-18T15:00:00Z
toolchain $D home2 0.1.0 2026-10-02T12:00:00Z; toolchain $D home2 $N_NEW 2026-10-20T09:00:00Z
cat > $D/fx/commands <<'EOT'
setup --json env:HOME={w}/home env:PATH={w}/home/.local/bin:/usr/bin
setup --json env:HOME={w}/home2 env:PATH={w}/home2/.local/bin:/usr/bin
EOT

# rc33 (consent, rank 4): B13, RQ1 (a), RQ2 (a). `[toolchain] roc = "*"`, no installed compiler, the lists have 2 lines (the release 0.1.0, 95.0 MB, is older by date than each nightly, 73.0 MB for the newest). CI, no consent: the run stops with exit 13, and the size in the text is the size of the pick.
# Run 1 (home, no default): the release (RQ1 (a)), 95.0 MB. Run 2 (home2, default-roc a nightly): the newest nightly, 73.0 MB (RQ2 (a): the line of the held compiler). Run 3 (home3, default-roc 0.1.0): the release, 95.0 MB.
D=$C/consent/rc33-range-star-two-lines
S=$C/consent/dl3-rank4
rm -rf "$D/fx" "$D/given" "$D/entry"; mkdir -p "$D/fx" "$D/given/home" "$D/given/home2/.config/talon" "$D/given/home3/.config/talon" "$D/given/project/p3" "$D/expect"
echo commands > "$D/entry"
cp $S/fx/env $S/fx/gitdirs $S/fx/jobs $S/fx/programs $S/fx/tty $S/fx/answers "$D/fx/"
cp -a $S/fx/http "$D/fx/http"
mkdir -p "$D/fx/http/api.github.com/repos/roc-lang/roc"
list "$(rel 0.1.0 2026-10-02T12:00:00Z)" | sed 's/"size":95000001/"size":95000001/' > "$D/fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100"
printf 'app [main!] {\n}\n\nmain! = |_args| Ok({})\n' > "$D/given/project/p3/main.roc"
printf '[toolchain]\nroc = "*"\n\n[dependencies]\n' > "$D/given/project/p3/talon.toml"
printf 'default-roc = "nightly-2026-10-09-258ab27"\n' > "$D/given/home2/.config/talon/config.toml"
printf 'default-roc = "0.1.0"\n' > "$D/given/home3/.config/talon/config.toml"
touch "$D/given/home/.keep"
cat > $D/fx/commands <<'EOT'
env:CI=true verify --file p3/main.roc
env:CI=true verify --file p3/main.roc env:HOME={w}/home2
env:CI=true verify --file p3/main.roc env:HOME={w}/home3
EOT

# rc34 (outdated): B14, F25, Q648. The header pin is the release 0.1.0 (H). The compiler lists: 6 nightlies (od1-table) and the releases 0.1.0 and 0.1.1. The facts of the current json (2.1.0): pass on both releases and on 2 nightlies, fail on one nightly. The column counts the line of H only: `0.1.0 .. 0.1.1`.
# One run: H the release. The release list is read (and not the nightly list: it cannot be used for H), and the facts of the nightlies do not count. The mirror (H a nightly) is the old case od1-table and `NewestLineTest`.
D=$C/outdated/rc34-outdated-release-line
S=$C/outdated/od1-table
rm -rf "$D/fx" "$D/given" "$D/entry"; mkdir -p "$D/fx" "$D/given/home/.cache/roc/talon" "$D/given/home/.config/talon" "$D/given/project/p1" "$D/expect"
echo commands > "$D/entry"
cp $S/fx/env $S/fx/programs $S/fx/gitdirs "$D/fx/"
mkdir -p "$D/fx/http/api.github.com/repos/roc-lang/roc" "$D/fx/http/api.github.com/repos/acme/json" "$D/fx/http/api.github.com/repos/roc-lang/nightlies"
cp "$S/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100" "$D/fx/http/api.github.com/repos/roc-lang/nightlies/"
cp "$S/fx/http/api.github.com/repos/acme/json/releases%3Fper_page=100" "$D/fx/http/api.github.com/repos/acme/json/"
list "$(rel 0.1.1 2026-10-09T12:00:00Z)" "$(rel 0.1.0 2026-10-02T12:00:00Z)" > "$D/fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100"
cp $S/given/home/.config/talon/config.toml "$D/given/home/.config/talon/config.toml"
J=F816SmTdWDgJo2qBVGLZ7vj6Kvz5woHpovB99Jbw7fgt
{
  printf 'format\t1\n'
  for id in 0.1.0 0.1.1; do printf 'fact\t%s\t%s\tany\tpass\t\t\n' $J $id; done
  printf 'fact\t%s\tnightly-2026-10-08-8c8c8c8\tany\tfail\t\t\n' $J
  for id in nightly-2026-10-09-9d9d9d9 nightly-2026-10-10-0e0e0e0; do printf 'fact\t%s\t%s\tany\tpass\t\t\n' $J $id; done
} > "$D/given/home/.cache/roc/talon/compat.tsv"
cat > $D/given/project/p1/main.roc <<'EOT'
app [main!] {
	json: "https://github.com/acme/json/releases/download/2.1.0/F816SmTdWDgJo2qBVGLZ7vj6Kvz5woHpovB99Jbw7fgt.tar.zst",
	roc: "0.1.0",
}

main! = |_args| Ok({})
EOT
printf '[dependencies]\njson = "^2.1"\n' > $D/given/project/p1/talon.toml
echo 'outdated --file p1/main.roc' > $D/fx/commands
