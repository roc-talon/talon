#!/bin/sh
# Sends https://github.com/acme/... to the fake server; every other URL is unchanged.
base=http://127.0.0.1:$(cat "$FAKE_STATE/http.port")/dl/
for a in "$@"; do shift; case $a in https://github.com/acme/*) a=$base${a#https://github.com/} ;; esac; set -- "$@" "$a"; done
exec /usr/bin/curl "$@"
