#!/bin/sh
echo "PATH-1208 $(pwd) $*" >> /home/george/dev/Karakatiza666/talon/.tmp/reify-e2e/roc-calls.log
exec /home/george/dev/Karakatiza666/talon/.tmp/reify-artifact/roc_nightly-reify-linux_x86_64-2026-12-08-2ceefc5/roc "$@"
