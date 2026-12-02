#!/bin/bash
# Slice 269c2 mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-269c2. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds a shared heavy lock.
# Order for a mutant: L0 drivers l0-3 l0-4 l0-5 l0-16; if all pass, one L2 build and the covering cases (targeted + plain groups); L3 verify/vf1-verify only for the outside_failure mutants (L3=1 in `run`).
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
# The 3 cases that another agent re-bakes (upgrade/ur1-roc, gaps/g1-slice009, resolve/rs-failures) are left out of the copy.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269c2
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
cap() { local n rc; while :; do for n in heavy heavy2 heavy3; do flock -n -E 200 $ROOT/.tmp/$n.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; rc=$?; [ $rc -ne 200 ] && return $rc; done; sleep 5; done; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
rm -rf $M/tests/commands/cases/upgrade/ur1-roc $M/tests/commands/cases/gaps/g1-slice009 $M/tests/commands/cases/resolve/rs-failures
GAP_DIR=${GAP_DIR:-}   # a dir with extra L0 rows / cases to copy into the copy (gap tests): GAP=name makes `gapcheck`
WANT=" $* "
want() { [ "$WANT" = "  " ] || case "$WANT" in *" $1 "*) return 0;; *) return 1;; esac; }
rep() { # file old new (old must occur exactly once)
  O1="$2" N1="$3" python3 -I -c '
import os,sys
p=sys.argv[1]; s=open(p).read()
o,n=os.environ["O1"],os.environ["N1"]
if s.count(o)!=1: sys.exit(1)
open(p,"w").write(s.replace(o,n))' "$1"
}
L0S="l0-3 l0-4 l0-5 l0-16"
unit() { # tag drivers...: all must pass
  tag=$1; shift; local d rc
  for d in "$@"; do
    cap "$ROC" test $M/tests/unit/$d.roc --no-cache > $M/unit-$tag-$d.log 2>&1; rc=$?
    if [ $rc -ne 0 ]; then echo "FAIL[$d](exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:|^FAIL|Failed' $M/unit-$tag-$d.log | tr -s ' ' | tr '\n' ';' | cut -c1-400)"; return; fi
  done
  echo "PASS"
}
L2F="upgrade/ probe/ tool/ install/"
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(tail -3 $M/l2-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" 2>&1)
  echo "$(echo "$out" | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' ')"
  rm -f $M/l2-$tag
}
l3() { # tag: build tln and run verify/vf1-verify
  tag=$1
  mkdir -p $M/bin-$tag; cap "$ROC" build $M/cli/main.roc --no-cache --opt=dev --output=$M/bin-$tag/tln > $M/tln-$tag.build.log 2>&1
  [ -x $M/bin-$tag/tln ] || { echo "BUILD FAILED $(tail -3 $M/tln-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && TLN=$M/bin-$tag/tln CASE_TIMEOUT=120 cap tests/run.sh verify/vf1-verify 2>&1)
  echo "$(echo "$out" | grep -E '^(FAIL|PASS|tests|scenarios|[0-9]+ )' | tr '\n' ' ' | cut -c1-300) [$(echo "$out" | tail -1 | cut -c1-120)]"
  rm -rf $M/bin-$tag
}
if want base; then
  echo "base L0 [$L0S]: $(unit base $L0S)"
  echo "base L2 ($L2F): $(l2 base $L2F)"
  echo "base L3 vf1-verify: $(l3 base)"
fi
run() { # name file old new [L3]   (L0S all drivers; L2 groups; L3=1 adds vf1)
  n=$1; f=$M/$2; o=$3; nw=$4; l3f=${5:-}
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $L0S)
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0: $r"; [ -n "$l3f" ] && echo "$n: L3 vf1-verify: $(l3 $n)"; mv $f.orig $f; return; fi
  r2=$(l2 $n $L2F)
  echo "$n: L0 PASS; L2 [$L2F]: $r2"
  if [ -n "$l3f" ]; then echo "$n: L3 vf1-verify: $(l3 $n)"; fi
  mv $f.orig $f
}
PI=cli/lib/Pin.roc; NP=cli/lib/NightlyPlan.roc; NF=cli/lib/NightlyFlow.roc; CR=cli/lib/ClosureRequest.roc; TC=cli/lib/ToolCompiler.roc; PS=cli/lib/ProbeSearch.roc; PF=cli/lib/ProbeFlow.roc
# M1 Pin.same_line: an id of no line is in a line with itself
run M1 $PI '!key.starts_with("other:") and key == line_key(b)' 'key == line_key(b)'
# M2 Pin.two_lines: one line is enough (or, not and)
run M2 $PI 'lines.contains("nightly") and lines.contains("stable")' 'lines.contains("nightly") or lines.contains("stable")'
# M3 Pin.decide: pins of 2 lines are not a conflict of its own (the old text and exit)
run M3 $PI 'if Pin.two_lines(texts) {' 'if Pin.two_lines(texts) and texts.len() > 99 {'
# M4 outside_failure: the switch off in config or env still names `tln upgrade roc`
run M4 $PI 'Config | Env => "Run tln roc use <id>."' 'Env => "Run tln roc use <id>."
				Config => follow' 1
# M5 outside_failure: the other-line text is never used
run M5 $PI 'Ok(text) if other_line(facts.pin, text) =>' 'Ok(text) if other_line(facts.pin, text) and facts.pin == "" =>' 1
# M6 NightlyPlan.in_line Own: all lines stay (no line filter)
run M6 $NP 'Own => Pin.same_line(f.held, id)' 'Own => Bool.True'
# M7 NightlyPlan.optional_in: the optional ids are not in the line of H
run M7 $NP 'f = in_line(whole, line)' 'f = whole'
# M8 NightlyPlan.switch_line: talon.toml gives Stays (not Releases)
run M8 $NP 'Toml => Releases' 'Toml => Stays'
# M9 NightlyPlan.switch_line: the environment gives Releases (not Stays)
run M9 $NP 'Config | Env | Default => Stays' 'Config | Default => Stays
			Env => Releases'
# M10 NightlyPlan.unify: pins of 2 lines are unified
run M10 $NP 'differ = f.free and texts.len() >= 2 and !Pin.two_lines(texts)' 'differ = f.free and texts.len() >= 2'
# M11 NightlyFlow.plan!: H with no line reads a list
run M11 $NF 'if (!Pin.same_line(facts.held, facts.held)) return held_plan(Err(None))' 'if (!Pin.same_line(facts.held, facts.held) and facts.held == "") return held_plan(Err(None))'
# M12 NightlyFlow.plan!: a release H reads the nightly list
run M12 $NF 'stable = pick_line == Releases or Pin.same_line(facts.held, "0.0.0")' 'stable = pick_line == Releases'
# M13 NightlyFlow.plan!: Stays reads the list (falls through to the pick)
run M13 $NF 'Stays => return stays!(fx, request, { held: facts.held, note: NightlyPlan.switch_note(switch).map_ok(|text| text.drop_prefix("note: ")) })' 'Stays => {}'
# M14 ClosureRequest.staying: rows of the other line stay
run M14 $CR 'in_held_line(domain, r.id)
					and (!Pin.is_nightly' '(!Pin.is_nightly'
# M15 ClosureRequest.open_release: a release H with no release row is not an open window
run M15 $CR 'and !domain.rows.any(|r| Pin.same_line(held, r.id)) => Ok(held)' 'and Bool.False => Ok(held)'
# M16 ToolCompiler.candidates_for: the line of the pin is not first
run M16 $TC 'if (pin_first) others.concat(stable) else stable.concat(others)' 'if (pin_first and facts.installed.len() > 99) others.concat(stable) else stable.concat(others)'
# M17 ToolCompiler.candidates_for: no pin gives the nightlies first
run M17 $TC 'Err(NoPin) => Bool.False
		}
		if (pin_first)' 'Err(NoPin) => Bool.True
		}
		if (pin_first)'
# M18 ProbeSearch: a release pin reads the nightly list
run M18 $PS 'Ok(pin) => Pin.same_line(pin, "0.0.0")' 'Ok(pin) => Bool.False'
# M19 ProbeFlow: the range pin is not given
run M19 $PF 'pin: range_pin(loaded, request.project),' 'pin: Err(NoPin),'
# Gap tests (research/slice-269c2-revert/gap/): `mutate.sh gap` runs LineGapTest on the unchanged copy (must pass) and on M1 (must fail).
if want gap; then
  cp $ROOT/research/slice-269c2-revert/gap/LineGapTest.roc $M/tests/unit/LineGapTest.roc
  sed 's#../../cli/lib/main.roc#../../cli/lib/main.roc#' $ROOT/research/slice-269c2-revert/gap/l0-gap.roc > $M/tests/unit/l0-gap.roc
  echo "gap on unchanged copy: $(unit gapbase l0-gap)"
  cp $M/$PI $M/$PI.orig
  rep $M/$PI '!key.starts_with("other:") and key == line_key(b)' 'key == line_key(b)' || echo "M1 DID NOT APPLY"
  echo "gap on M1: $(unit gapm1 l0-gap)"
  mv $M/$PI.orig $M/$PI
fi
# Gap L2 case (gap/cases/upgrade/gap-m11-*): `mutate.sh gap11` bakes it on the unchanged copy (UPDATE=1; the baked files go back to gap/), then runs it on the unchanged copy and on M11.
gapcase() { # tag [filter]: run the gap case on the current copy
  rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $ROOT/research/slice-269c2-revert/gap/cases/upgrade $M/gapcases/
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$1 > $M/l2-$1.build.log 2>&1
  [ -x $M/l2-$1 ] || { echo "BUILD FAILED"; return; }
  (cd $M && CASES=$M/gapcases L2BIN=$M/l2-$1 cap tests/commands/run.sh > $M/gap-run-$1.log 2>&1; grep -E '^(FAIL|commands:)' $M/gap-run-$1.log | tr '\n' ' '; [ -n "${SHOW:-}" ] && head -40 $M/gap-run-$1.log)
  rm -f $M/l2-$1
}
if want gap11; then
  [ -n "${BAKE:-}" ] && { UPDATE=1 gapcase gu > /dev/null; cp -a $M/gapcases/upgrade/. $ROOT/research/slice-269c2-revert/gap/cases/upgrade/; }
  echo "gap11 on unchanged copy: $(gapcase g0)"
  cp $M/$NF $M/$NF.orig
  rep $M/$NF 'if (!Pin.same_line(facts.held, facts.held)) return held_plan(Err(None))' 'if (!Pin.same_line(facts.held, facts.held) and facts.held == "") return held_plan(Err(None))' || echo "M11 DID NOT APPLY"
  echo "gap11 on M11: $(gapcase g1)"
  mv $M/$NF.orig $M/$NF
fi
