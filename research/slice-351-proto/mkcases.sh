#!/usr/bin/env bash
# Makes the q752-* L2 cases of slice 351 (no expect/; UPDATE=1 on the prototype writes them).
set -eu
R=$1/tests/commands/cases
SRC=$R/registry/q748-override-key
WS=$R/workspace/ws1-closure-keys
new() { # new <dir> <projects...>: the q748 world with the given projects (copies of p1)
    local d=$R/registry/$1; shift
    rm -rf "$d"; cp -a "$SRC" "$d"; rm -rf "$d/expect" "$d/rules"
    mv "$d/given/project/p1" "$d/given/project/_p"
    for p in "$@"; do cp -a "$d/given/project/_p" "$d/given/project/$p"; done
    rm -rf "$d/given/project/_p"
}
toml() { printf '%s\n' "$2" > "$CASE/given/project/$1/talon.toml"; }
cmds() { printf '%s\n' "$@" > "$CASE/fx/commands"; }

DEPS='[dependencies]
known = "acme/known@^1.1"   # wanted'
OVR='[overrides]
known = "acme/known@~1.0"   # the old raise
dep = "^1.0"'

new q752-add-key-deps dry p1 p2 p3; CASE=$R/registry/q752-add-key-deps
for p in dry p1 p2 p3; do toml $p "$DEPS"; done
cmds "add acme/known@^1.1 --no-check --dry-run --registry direct --file dry/main.roc" \
     "add acme/known@^1.1 --no-check --dry-run --file dry/main.roc" \
     "add acme/known@^1.1 --no-check --file p1/main.roc" \
     "install --no-check --dry-run --file p1/main.roc" \
     "add acme/known@^1.1 --no-check --dry-run --json --file p2/main.roc" \
     "install acme/known@^1.1 --no-check --file p3/main.roc" \
     "install --no-check --dry-run --file p3/main.roc"

new q752-add-key-short p1; CASE=$R/registry/q752-add-key-short
toml p1 '[dependencies]
known = "^1.1"'
cmds "add acme/known@^1.1 --no-check --dry-run --registry direct --file p1/main.roc" \
     "add acme/known@^1.1 --no-check --file p1/main.roc" \
     "install --no-check --dry-run --file p1/main.roc"

new q752-add-key-overrides dry p1; CASE=$R/registry/q752-add-key-overrides
for p in dry p1; do toml $p "$OVR"; done
cmds "add acme/known@^1.1 --no-check --dry-run --file dry/main.roc" \
     "add acme/known@^1.1 --no-check --file p1/main.roc" \
     "install --no-check --dry-run --file p1/main.roc"

new q752-add-key-nosel dry p1 p2; CASE=$R/registry/q752-add-key-nosel
for p in dry p1; do toml $p '[dependencies]
known = "acme/known@=1.0.0"   # held'; done
toml p2 "$OVR"
cmds "add acme/known --no-check --dry-run --registry direct --file dry/main.roc" \
     "add acme/known --no-check --file p1/main.roc" \
     "install --no-check --dry-run --file p1/main.roc" \
     "add acme/known --no-check --file p2/main.roc" \
     "install --no-check --dry-run --file p2/main.roc"

new q752-add-key-exact p1; CASE=$R/registry/q752-add-key-exact
toml p1 "$DEPS"
cmds "add acme/known@=1.0.0 --no-check --dry-run --file p1/main.roc" \
     "add acme/known@=1.0.0 --no-check --file p1/main.roc" \
     "install --no-check --dry-run --file p1/main.roc"

new q752-add-key-other-name p1; CASE=$R/registry/q752-add-key-other-name
toml p1 '[dependencies]
known = "other/known@^1"'
cmds "add acme/known --no-check --dry-run --registry direct --file p1/main.roc" \
     "add acme/known --no-check --dry-run --file p1/main.roc" \
     "add acme/known@^1.1 --no-check --file p1/main.roc" \
     "add acme/known@^1.1 --as known --no-check --file p1/main.roc"

new q752-add-as-same-group p1 p2; CASE=$R/registry/q752-add-as-same-group
toml p1 "$DEPS"
toml p2 '[overrides]
kn = "Acme/Known@^1"'
cmds "add acme/known@^1.1 --as other --no-check --dry-run --registry direct --file p1/main.roc" \
     "add acme/known@^1.1 --as other --no-check --dry-run --file p1/main.roc" \
     "add acme/known@^1.1 --as other --no-check --file p1/main.roc" \
     "add acme/known --no-check --file p2/main.roc"

d=$R/workspace/q752-ws-add-key; rm -rf "$d"; cp -a "$WS" "$d"; rm -rf "$d/expect" "$d/rules" "$d/given/project/w4" "$d/given/project/w5" "$d/given/project/solo"
CASE=$d
printf '%s\n' '[workspace]' 'members = ["apps/*/main.roc"]' '' '[dependencies]' 'util = "acme/util@^1"' > "$d/given/project/w3/talon.toml"
cmds "add acme/core --no-check --dry-run --file w3/apps/a/main.roc" \
     "add acme/util --no-check --dry-run --file w3/apps/b/main.roc" \
     "add acme/util@^1 --no-check --file w3/apps/a/main.roc" \
     "install --no-check --dry-run --file w3/apps/b/main.roc"
printf "w3\n" > "$d/fx/gitdirs"
