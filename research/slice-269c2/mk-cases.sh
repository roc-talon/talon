#!/usr/bin/env bash
# Slice 269c2 (test agent): makes the fixtures of the L2 cases tests/commands/cases/*/rc2*. Run from the repo root. It writes the given/ and fx/ trees; the rules, commands and expect files are written by hand (and some baked, see the slice doc).
set -eu
C=tests/commands/cases
UR=$C/upgrade/ur1-roc
SHA=sha256:b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78
# rel <tag> <published_at>: one release row of roc-lang/roc for the host linux_x86_64.
rel() { printf '{"tag_name":"%s","draft":false,"prerelease":false,"published_at":"%s","assets":[{"name":"roc-linux_x86_64-%s.tar.gz","size":95000001,"digest":"%s","browser_download_url":"https://github.com/roc-lang/roc/releases/download/%s/roc-linux_x86_64-%s.tar.gz"}]}' "$1" "$2" "$1" "$SHA" "$1" "$1"; }
list() { local out="[" sep=""; for r in "$@"; do out="$out$sep
$r"; sep=","; done; printf '%s\n]\n' "$out"; }
# up_case <dir>: the common world of the upgrade cases: the fx of upgrade/ur1-roc (the nightlies n08 to n14 of its list, the fake units, the fake downloads), the packages of its home. No project, no toolchain.
up_case() {
  local d=$1
  rm -rf "$d/fx" "$d/given" "$d/entry"; mkdir -p "$d/fx" "$d/given/home" "$d/given/project" "$d/expect"
  echo commands > "$d/entry"
  cp -a $UR/fx/. "$d/fx/"; rm -f "$d/fx/commands"
  cp -a $UR/given/home/. "$d/given/home/"
}
# put_releases <dir> <row>...: the list of roc-lang/roc.
put_releases() { local d=$1; shift; mkdir -p "$d/fx/http/api.github.com/repos/roc-lang/roc"; list "$@" > "$d/fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100"; }
# toolchain <dir> <home> <id> <published_at>: an installed compiler.
toolchain() {
  local t=$1/given/$2/.cache/roc/toolchains/$3
  mkdir -p "$t"; cp $C/upgrade/ur11-real-clock-nightlies/given/home/.cache/roc/toolchains/nightly-2026-10-10-0e0e0e0/roc "$t/roc"
  printf '{"format":1,"id":"%s","url":"http://127.0.0.1:1/dl/%s","sha256":"00","sha256_source":"github-digest","typed":"%s","compat":null,"installed_at":"2026-10-01T12:00:00Z","published_at":"%s"}\n' "$3" "$3" "$3" "$4" > "$t/.talon.json"
}
config() { mkdir -p "$1/given/$2/.config/talon"; printf 'default-roc = "%s"\n' "$3" > "$1/given/$2/.config/talon/config.toml"; }
# header <file> <roc pin>: the app header of ur1 p1 with another pin.
header() { mkdir -p "$(dirname "$1")"; sed "s#roc: \"[^\"]*\"#roc: \"$2\"#" $UR/given/project/p1/main.roc > "$1"; }

# rc20: B6, B9 (F5). The header pin is the release 0.1.0 (installed). The nightly list has n08 to n14 (all newer by date than 0.1.0). The release list has 0.1.0 and 0.1.1 (1 day old, hidden by min-release-age). `upgrade roc` stays in the release line: no N, no download, no move.
D=$C/upgrade/rc20-upgrade-release-stays
up_case $D
put_releases $D "$(rel 0.1.1 2026-10-14T12:00:00Z)" "$(rel 0.1.0 2026-09-20T12:00:00Z)"
toolchain $D home 0.1.0 2026-09-20T12:00:00Z; config $D home 0.1.0
header $D/given/project/p1/main.roc 0.1.0
echo 'upgrade roc --file p1/main.roc' > $D/fx/commands

# rc21: B6, B9 guard (D7: the release list is read only where it can be used). The header pin is the nightly of ur1 run 1 (H). The release list is in the world (0.1.0 is dated after every nightly of the list), and the command does not ask for it: the run is run 1 of upgrade/ur1-roc, with the same calls.
D=$C/upgrade/rc21-upgrade-nightly-no-release
up_case $D
put_releases $D "$(rel 0.1.0 2026-10-13T12:00:00Z)"
mkdir -p $D/given/project/p1; cp $UR/given/project/p1/main.roc $D/given/project/p1/main.roc
sed -n 1p $UR/fx/commands > $D/fx/commands

# rc22: B7, RQ7 (a). The workspace ws2 of ur1: member a has the nightly pin of ur1, member b has the release 0.1.0 (2 lines). 3 runs: `install`, `upgrade json` (the nightly is held), `upgrade roc` (the nightly is free: today the nightly wins and both members get it; this run is the last, because today it writes the pins and the runs after it would see one pin). Each stops with exit 10 and the text names both pins and `tln roc use <id>`. No write.
D=$C/upgrade/rc22-pins-two-lines
up_case $D
put_releases $D "$(rel 0.1.0 2026-09-20T12:00:00Z)"
mkdir -p $D/given/project; cp -a $UR/given/project/ws2 $D/given/project/ws2
header $D/given/project/ws2/apps/b/main.roc 0.1.0
cat > $D/fx/commands <<'EOT'
install --file ws2/apps/a/main.roc
upgrade json --file ws2/apps/a/main.roc
upgrade roc --file ws2/apps/a/main.roc
EOT

# rc23: B8, RQ2 (c), R-RP2, R-LF1 (guards). `[toolchain] roc = ">=0.1.0"` and a nightly pin; `[toolchain] roc = ">=<nightly>"` and a release pin. A `>=` bound admits its own line only, so the pin is outside: `install` exit 10, `install --frozen` exit 14.
D=$C/install/rc23-frozen-outside-line
up_case $D
mkdir -p $D/given/project/p1 $D/given/project/p2
cp $UR/given/project/p1/main.roc $D/given/project/p1/main.roc; printf '[toolchain]\nroc = ">=0.1.0"\n' > $D/given/project/p1/talon.toml
header $D/given/project/p2/main.roc 0.1.0; printf '[toolchain]\nroc = ">=nightly-2026-10-08-8c8c8c8"\n' > $D/given/project/p2/talon.toml
cat > $D/fx/commands <<'EOT'
install --file p1/main.roc
install --frozen --file p1/main.roc
install --file p2/main.roc
install --frozen --file p2/main.roc
EOT

# rc24: B9 (F5, F13), R-NS3, R-PB3. `probe json --range` with the header pin 0.1.0 (a release). Installed: 0.1.0, 0.1.1, and 2 nightlies (the other line). The nightly list (n09, n10) and the release list (0.1.0, 0.1.1) are both in the world. The unit probe of json passes everywhere (no row in fx/units). The search is over the
# line of the pin: D = the releases, so the range is 0.1.0 .. 0.1.1 (both ends are the ends of D, so real, exit 0) and no nightly is asked. The mirror case (a nightly pin, the same world) is `rc25`: it is baked from today's code (it is green) and the expected files of rc24 are made from it by `mk-expect-rc24.sh`.
PC=$C/probe/pc2-range
probe_world() {
  local d=$1 pin=$2
  rm -rf "$d/fx" "$d/given" "$d/entry"; mkdir -p "$d/fx/http/api.github.com/repos/roc-lang/nightlies" "$d/given/project/p1" "$d/given/home/.config/talon" "$d/expect"
  echo commands > "$d/entry"
  cp $PC/fx/env $PC/fx/jobs $PC/fx/programs $PC/fx/mtimes $PC/fx/gitdirs $PC/fx/path-roc "$d/fx/" 2> /dev/null || true
  cp -a $PC/fx/pkgs "$d/fx/" 2> /dev/null || true
  printf '# <hash>:<compiler> <code> <stdout> <stderr>: the answer of a unit probe. No row: it passes.\n' > "$d/fx/units"
  cp -a $PC/fx/http/api.github.com/repos/acme "$d/fx/http/api.github.com/repos/" 2> /dev/null || true
  printf '[\n%s,\n%s\n]\n' "$(grep -F 'nightly-2026-10-10-0e0e0e0","draft' "$PC/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100" | sed 's/,$//')" "$(grep -F 'nightly-2026-10-09-9d9d9d9","draft' "$PC/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100" | sed 's/,$//')" > "$d/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100"
  put_releases "$d" "$(rel 0.1.1 2026-10-08T12:00:00Z)" "$(rel 0.1.0 2026-09-20T12:00:00Z)"
  cp -a $PC/given/home/.cache "$d/given/home/"
  rm -rf "$d/given/home/.cache/roc/toolchains" "$d/given/home/.cache/roc/talon"
  for t in "nightly-2026-10-09-9d9d9d9 2026-10-09T15:00:00Z" "nightly-2026-10-10-0e0e0e0 2026-10-10T15:00:00Z" "0.1.0 2026-09-20T12:00:00Z" "0.1.1 2026-10-08T12:00:00Z"; do
    set -- $t; local x=$d/given/home/.cache/roc/toolchains/$1; mkdir -p "$x"; cp $PC/given/home/.cache/roc/toolchains/nightly-2026-10-10-0e0e0e0/roc "$x/roc"
    printf '{"format":1,"id":"%s","url":"http://127.0.0.1:1/dl/%s","sha256":"00","sha256_source":"github-digest","typed":"%s","compat":null,"installed_at":"2026-10-12T12:00:00Z","published_at":"%s"}\n' "$1" "$1" "$1" "$2" > "$x/.talon.json"
  done
  printf 'default-roc = "%s"\n[probe]\ntimeout = 9\n' "$pin" > "$d/given/home/.config/talon/config.toml"
  sed -e "s#roc: \"[^\"]*\",##" $PC/given/project/p1/main.roc | sed -e '/parser:/d' -e "s#^}#\troc: \"$pin\",\n}#" > "$d/given/project/p1/main.roc"
  echo 'probe json --range --file p1/main.roc' > "$d/fx/commands"
}
probe_world $C/probe/rc24-probe-range-release 0.1.0
probe_world $C/probe/rc25-probe-range-nightly-line nightly-2026-10-09-9d9d9d9

# rc26: B6, Q269c2-3 (the user, split by where the switch is set). `nightly = false` in the global config.toml and a nightly pin (installed, the default): `upgrade roc` stays, a note names `tln roc use <release>`, exit 0. The nightly list and the release list are in the world.
for v in rc26-upgrade-switch-config; do
  D=$C/upgrade/$v
  up_case $D
  put_releases $D "$(rel 0.1.0 2026-09-20T12:00:00Z)"
  toolchain $D home nightly-2026-10-12-2a2a2a2 2026-10-12T15:00:00Z; config $D home nightly-2026-10-12-2a2a2a2
  header $D/given/project/p1/main.roc nightly-2026-10-12-2a2a2a2
  echo 'upgrade roc --file p1/main.roc' > $D/fx/commands
done
printf 'nightly = false\n' >> $C/upgrade/rc26-upgrade-switch-config/given/home/.config/talon/config.toml
