#!/usr/bin/env bash
# Slice 269c1 (test agent): makes the fixtures of the L2 cases tests/commands/cases/roc/rc*. Run from the repo root. It writes the given/ and fx/ trees; the rules, commands and expect files are written by hand.
set -eu
R=tests/commands/cases/roc
BASE=$R/ri14-direct-release-list
SHA=sha256:b5d54c39e66671c9731b9f471e585d8262cd4f54963f0c93082d8dcf334d4c78

# rel <tag> <published_at>: one release row of roc-lang/roc for the host linux_x86_64.
rel() { printf '{"tag_name":"%s","draft":false,"prerelease":false,"published_at":"%s","assets":[{"name":"roc-linux_x86_64-%s.tar.gz","size":95000001,"digest":"%s","browser_download_url":"https://github.com/roc-lang/roc/releases/download/%s/roc-linux_x86_64-%s.tar.gz"}]}' "$1" "$2" "$1" "$SHA" "$1" "$1"; }
# list <row>...: a JSON array of rows.
list() { local out="[" sep=""; for r in "$@"; do out="$out$sep
$r"; sep=","; done; printf '%s\n]\n' "$out"; }
# new_case <id>: the common fx of the cases (direct registry, the clock of 2026-12-02, a person, the fake downloads of a release and of a nightly).
new_case() {
  local d=$R/$1
  rm -rf "$d"; mkdir -p "$d/fx/http/api.github.com/repos/roc-lang/nightlies" "$d/fx/http/api.github.com/repos/roc-lang/roc" "$d/given" "$d/expect"
  echo commands > "$d/entry"
  printf 'HOME={w}/home\nTALON_NOW=2026-12-02T12:00:00Z\nTALON_INTERACTIVE=1\nTALON_REGISTRY=direct\n' > "$d/fx/env"
  cp $BASE/fx/jobs $BASE/fx/programs $BASE/fx/tty "$d/fx/"
  cp "$BASE/fx/http/api.github.com/repos/roc-lang/nightlies/releases%3Fper_page=100" "$d/fx/http/api.github.com/repos/roc-lang/nightlies/"
}
# put_releases <id> <row>...: the list of roc-lang/roc.
put_releases() { local id=$1; shift; list "$@" > "$R/$id/fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100"; }
# toolchain <id> <home> <compiler id> <published_at>: an installed compiler (a `roc` file and its .talon.json).
toolchain() {
  local d=$R/$1/given/$2/.cache/roc/toolchains/$3
  mkdir -p "$d"; cp $R/up1-update/given/home8/.cache/roc/toolchains/nightly-2026-10-18-5349569/roc "$d/roc"
  printf '{"format":1,"id":"%s","url":"http://127.0.0.1:1/dl/%s","sha256":"00","sha256_source":"github-digest","typed":"%s","compat":null,"installed_at":"2026-12-01T12:00:00Z","published_at":"%s"}\n' "$3" "$3" "$3" "$4" > "$d/.talon.json"
}
# default <id> <home> <compiler id>
default() { mkdir -p "$R/$1/given/$2/.config/talon"; printf 'default-roc = "%s"\n' "$3" > "$R/$1/given/$2/.config/talon/config.toml"; }

R010=2026-11-30T02:25:48Z
P010=$R010
# rc1: default 0.1.0, 0.1.1 is younger than 2 days (R-C7), so the newest allowed release is 0.1.0.
new_case rc1-update-release-newest
put_releases rc1-update-release-newest "$(rel 0.1.1 2026-12-02T06:00:00Z)" "$(rel 0.1.0 $R010)"
toolchain rc1-update-release-newest home 0.1.0 $P010; default rc1-update-release-newest home 0.1.0
# rc2: the release list answers 500 (D7 (a): the nightlies only); the default 0.1.0 stays.
new_case rc2-update-no-release-list
printf '{"message":"Server Error"}' > "$R/rc2-update-no-release-list/fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100"
printf 'status 500\n' > "$R/rc2-update-no-release-list/fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100.meta"
toolchain rc2-update-no-release-list home 0.1.0 $P010; default rc2-update-no-release-list home 0.1.0
# rc3: the default 0.1.5 is installed and is not in the list (a release branch): the newest of the list is 0.1.1. No move back.
new_case rc3-update-never-back
put_releases rc3-update-never-back "$(rel 0.1.1 2026-11-29T20:00:00Z)" "$(rel 0.1.0 $R010)"
toolchain rc3-update-never-back home 0.1.5 2026-11-20T12:00:00Z; default rc3-update-never-back home 0.1.5
# rc4: a nightly default that is newer than the whole list (a stale list). No move back.
new_case rc4-update-nightly-never-back
toolchain rc4-update-nightly-never-back home nightly-2026-10-20-abcdef0 2026-10-20T15:00:00Z; default rc4-update-nightly-never-back home nightly-2026-10-20-abcdef0
# rc5: the newest nightly is the default, and the release list has 0.1.0: a nightly default stays in its line (R-RU1, Q648). The release list is never read.
new_case rc5-update-nightly-default
put_releases rc5-update-nightly-default "$(rel 0.1.0 $R010)"
toolchain rc5-update-nightly-default home nightly-2026-10-18-5349569 2026-10-18T15:00:00Z; default rc5-update-nightly-default home nightly-2026-10-18-5349569
# rc6: 2 homes. home: default 0.1.0, 0.1.1 is old enough: it is installed and the default moves. home2: no default, nothing installed: the newest release first (RQ1 (a), RQ3 (a)).
new_case rc6-update-release-moves
put_releases rc6-update-release-moves "$(rel 0.1.1 2026-11-29T20:00:00Z)" "$(rel 0.1.0 $R010)"
toolchain rc6-update-release-moves home 0.1.0 $P010; default rc6-update-release-moves home 0.1.0
mkdir -p $R/rc6-update-release-moves/given/home2
# rc7: steps in the release line. 0.1.0 and 0.1.1 are installed, the default is 0.1.1; the nightlies are in the list.
new_case rc7-steps-in-line
put_releases rc7-steps-in-line "$(rel 0.1.1 2026-11-29T20:00:00Z)" "$(rel 0.1.0 $R010)"
toolchain rc7-steps-in-line home 0.1.0 $P010; toolchain rc7-steps-in-line home 0.1.1 2026-11-29T20:00:00Z; default rc7-steps-in-line home 0.1.1
mkdir -p $R/rc7-steps-in-line/given/home2; cp -a $R/rc7-steps-in-line/given/home/. $R/rc7-steps-in-line/given/home2/; default rc7-steps-in-line home2 0.1.0
# rc8: R-RR1 in the line. The default 0.1.1 is removed: the default moves to 0.1.0, not to a nightly. No network.
new_case rc8-remove-default-in-line
toolchain rc8-remove-default-in-line home 0.1.0 $P010; toolchain rc8-remove-default-in-line home 0.1.1 2026-11-29T20:00:00Z
toolchain rc8-remove-default-in-line home nightly-2026-10-18-5349569 2026-10-18T15:00:00Z; default rc8-remove-default-in-line home 0.1.1
rm -rf $R/rc8-remove-default-in-line/fx/http
# rc9: 2 homes. home: default 0.1.0 (a release), `roc update nightly` installs the newest nightly, the default stays (Q269c1-2). home2: default is the newest nightly, `roc update stable` installs 0.1.1, the default stays.
new_case rc9-update-named-other-line
put_releases rc9-update-named-other-line "$(rel 0.1.1 2026-11-29T20:00:00Z)" "$(rel 0.1.0 $R010)"
toolchain rc9-update-named-other-line home 0.1.0 $P010; default rc9-update-named-other-line home 0.1.0
toolchain rc9-update-named-other-line home2 nightly-2026-10-18-5349569 2026-10-18T15:00:00Z; default rc9-update-named-other-line home2 nightly-2026-10-18-5349569
# rc10: the hint guard under two lines (Q269c1-1): a project with a nightly pin, the default 0.1.0 is the newest. The hint is printed.
new_case rc10-update-newest-hint
put_releases rc10-update-newest-hint "$(rel 0.1.0 $R010)"
toolchain rc10-update-newest-hint home 0.1.0 $P010; default rc10-update-newest-hint home 0.1.0
cp -a $R/up1-update/given/project $R/rc10-update-newest-hint/given/
