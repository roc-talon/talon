#!/usr/bin/env bash
# Slice 275 (docs/slices/275-login-shell-path.md, section 5.3, the "Container" row): R-ST17, R-ST18, R-ST19.
# Run it after the code of slice 275 exists. It is not a part of scripts/test.sh (it needs docker and a built Linux tln).
#
# For each image and each case, a fresh HOME gets Talon by install.sh (from a fake release on a file:// URL, with no network), then each shell start
# below must find tln in <HOME>/.local/bin, and an interactive login bash must have the bin dir one time in PATH.
#
# | Image | SHELL at install | Shell starts checked |
# | --- | --- | --- |
# | ubuntu:24.04 | /bin/bash | bash -lc, bash -ic, sh -lc (dash), bash -lic (the dir one time) |
# | ubuntu:24.04 | /usr/bin/zsh | zsh -lc, zsh -ic, sh -lc |
# | ubuntu:24.04 | /usr/bin/fish | fish -lc, fish -ic, sh -lc |
# | alpine:3 | /bin/ash | sh -lc (busybox ash) |
# | alpine:3 | /bin/bash | bash -lc, bash -ic, sh -lc |
#
# Each row runs as root (HOME=/root, the files of the image) and as a user made with useradd -m (Ubuntu: the /etc/skel files) or adduser -D (Alpine: no skel),
# and in 2 forms: fresh (no Talon line before) and upgrade (the profile of the shell has the unguarded line of 0.0.1, and the bin dir is on PATH when install.sh runs,
# as in a shell that read that file: R-ST17 must add the other files, Q655-c must rewrite the old line in its place).
#
# Usage: TLN=<tln for linux x86_64 (the asset tln-x64musl)> research/login-shell-path/container-check.sh [ubuntu] [alpine]
# Machine rules: the containers have --memory 4g and --network none (the packages come in the image step), each docker command has a time limit,
# and the temp dir is <repo>/.tmp (never /tmp). Run the whole script in a capped scope, for example:
#   flock .tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 research/login-shell-path/container-check.sh
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
: "${TLN:?set TLN to a tln binary for linux x86_64 (musl)}"
IMAGES=("$@")
[ ${#IMAGES[@]} -eq 0 ] && IMAGES=(ubuntu alpine)
mkdir -p "$ROOT/.tmp"
W=$(TMPDIR=$ROOT/.tmp mktemp -d "$ROOT/.tmp/275-container.XXXXXX")
chmod 755 "$W" # mktemp -d gives mode 700: the non-root users in the container must read /work
trap 'rm -rf "$W"' EXIT

# The fake release: latest/download/tln-x64musl and its sha256sums.txt (install/test.sh has the same layout).
mkdir -p "$W/rel/latest/download"
cp "$TLN" "$W/rel/latest/download/tln-x64musl"
(cd "$W/rel/latest/download" && sha256sum tln-x64musl > sha256sums.txt)
cp "$ROOT/install/install.sh" "$W/install.sh"

# The script that runs in the container. Arguments: <SHELL at install> <shell starts ...>. It prints one line per check: `ok ...` or `FAIL ...`.
cat > "$W/inner.sh" <<'INNER'
#!/bin/sh
set -u
install_shell=$1; shift
starts="$*"
OLDLINE='export PATH="%s/.local/bin:$PATH" # talon: added by tln setup'
user_home() { if [ "$1" = root ]; then echo /root; else echo "/home/$1"; fi; }
as_user() { u=$1; shift; if [ "$u" = root ]; then sh -c "$*"; else su "$u" -s /bin/sh -c "$*"; fi; }
rc_of() { case "$1" in */bash) echo .bashrc ;; */zsh) echo .zshrc ;; */fish) echo .config/fish/conf.d/talon.fish ;; *) echo .profile ;; esac; }
for user in root u1 u2; do
	for form in fresh upgrade; do
		# u1 is the fresh form of a user, u2 the upgrade form; root runs both (its home is reset between them from a copy).
		case "$user/$form" in u1/upgrade|u2/fresh) continue ;; esac
		if [ "$user" = root ]; then
			[ -d /root.orig ] || cp -a /root /root.orig
			rm -rf /root && cp -a /root.orig /root
		elif ! id "$user" > /dev/null 2>&1; then
			if command -v useradd > /dev/null 2>&1; then useradd -m -s /bin/sh "$user"; else adduser -D -s /bin/sh "$user"; fi
		fi
		H=$(user_home "$user")
		path=/usr/local/bin:/usr/bin:/bin
		if [ "$form" = upgrade ]; then
			rc=$(rc_of "$install_shell")
			[ "$rc" = .config/fish/conf.d/talon.fish ] && OLD="fish_add_path \"$H/.local/bin\" # talon: added by tln setup" || OLD=$(printf "$OLDLINE" "$H")
			as_user "$user" "mkdir -p \"\$(dirname '$H/$rc')\" && printf '%s\n' '$OLD' >> '$H/$rc'"
			path=$H/.local/bin:$path
		fi
		as_user "$user" "env -i HOME='$H' USER='$user' SHELL='$install_shell' PATH='$path' CI=true TALON_DOWNLOAD_BASE=file:///rel sh /work/install.sh > '$H/install.out' 2>&1" \
			|| { echo "FAIL $user/$form: install.sh failed:"; sed 's/^/    /' "$H/install.out"; continue; }
		for start in $starts; do
			sh_name=${start%%:*}; flags=${start#*:}
			case "$start" in
				*:count)
					n=$(as_user "$user" "env -i HOME='$H' PATH=/usr/bin:/bin $sh_name -lic 'echo \$PATH' 2> /dev/null < /dev/null" | tr ':' '\n' | grep -cx "$H/.local/bin")
					# Design Q655 (user decision 2026-12-02): on stock Ubuntu the skel ~/.profile adds ~/.local/bin with its own unguarded line after it
					# sources ~/.bashrc, so a skel user may have the dir 2 times. That is accepted. Talon's marker line must still be there once per file (checked below).
					max=1
					if grep -v 'talon: added by tln setup' "$H/.profile" 2> /dev/null | grep -q '\.local/bin'; then max=2; fi
					[ "$n" -ge 1 ] && [ "$n" -le "$max" ] && echo "ok   $user/$form $sh_name -lic: the bin dir is in PATH $n time(s) (at most $max)" || echo "FAIL $user/$form $sh_name -lic: the bin dir is in PATH $n times (at most $max)" ;;
				*)
					got=$(as_user "$user" "env -i HOME='$H' PATH=/usr/bin:/bin $sh_name $flags 'command -v tln' 2> /dev/null < /dev/null")
					[ "$got" = "$H/.local/bin/tln" ] && echo "ok   $user/$form $sh_name $flags" || echo "FAIL $user/$form $sh_name $flags: got '${got}'" ;;
			esac
		done
		# R-ST19 and Q655-c: one marker line in each file that has one, and no unguarded line of 0.0.1 is left.
		for f in .profile .bash_profile .bash_login .bashrc .zprofile .zshrc .config/fish/conf.d/talon.fish; do
			[ -f "$H/$f" ] || continue
			n=$(grep -c 'talon: added by tln setup' "$H/$f")
			[ "$n" -le 1 ] && echo "ok   $user/$form $f has $n marker line(s)" || echo "FAIL $user/$form $f has $n marker lines"
			if grep -q '^export PATH=.* # talon: added by tln setup$' "$H/$f"; then echo "FAIL $user/$form $f still has the old line"; fi
		done
		[ -e "$H/.bash_profile" ] && [ ! -e /root.orig/.bash_profile ] && [ "$user" = root ] && echo "FAIL root/$form: .bash_profile was made"
		[ "$user" != root ] && [ -e "$H/.bash_profile" ] && echo "FAIL $user/$form: .bash_profile was made"
	done
done
INNER

status=0
run_image() { # run_image <tag> <base image> <package line> <rows: "SHELL|starts">...
	local tag=$1 base=$2 packages=$3; shift 3
	printf 'FROM %s\nRUN %s\n' "$base" "$packages" | timeout 600 docker build --memory 4g -q -t "talon-275-$tag" - > /dev/null || { echo "FAIL $tag: the image build failed"; status=1; return; }
	local row install starts
	for row in "$@"; do
		install=${row%%|*}; starts=${row#*|}
		echo "== $tag, SHELL=$install"
		timeout 600 docker run --rm --memory 4g --network none -v "$W:/work:ro" -v "$W/rel:/rel:ro" "talon-275-$tag" sh /work/inner.sh "$install" $starts > "$W/out" 2>&1
		cat "$W/out"
		grep -q '^FAIL' "$W/out" && status=1
	done
}
for image in "${IMAGES[@]}"; do
	case $image in
		ubuntu) run_image ubuntu ubuntu:24.04 "apt-get update && apt-get install -y --no-install-recommends zsh fish curl ca-certificates && rm -rf /var/lib/apt/lists/*" \
			"/bin/bash|bash:-lc bash:-ic sh:-lc bash:count" \
			"/usr/bin/zsh|zsh:-lc zsh:-ic sh:-lc" \
			"/usr/bin/fish|fish:-lc fish:-ic sh:-lc" ;;
		alpine) run_image alpine alpine:3 "apk add --no-cache bash curl shadow" \
			"/bin/ash|sh:-lc" \
			"/bin/bash|bash:-lc bash:-ic sh:-lc" ;;
		*) echo "unknown image: $image (ubuntu, alpine)"; exit 2 ;;
	esac
done
[ $status = 0 ] && echo "all checks passed" || echo "some checks failed"
exit $status
