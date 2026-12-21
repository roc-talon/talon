# Shared settings of the test scripts. Source it: `. "$(dirname "$0")/env.sh"` (from scripts/)
# or `. "$ROOT/scripts/env.sh"`. It sets ROOT, ROC, WORK and the roc cache variables.
# The cache paths are absolute with no `..` (TESTING.md 3.2).
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# The pinned compilers (docs/slices/PLAN.md, TW28): ROC_TAG (the CLI, the packages; a release of roc-lang/roc such as 0.1.0, or a nightly-<date>-<sha> tag) and ROC_TAG_WORKER are the one place of each tag. A caller can set ROC_TAG or ROC.
ROC_TAG=${ROC_TAG:-0.1.0}
# The compiler of the registry Worker (worker/, its roc: pin): nightly-2026-12-16-0107675, the nightly of the website too, with the platform release cloudflare-workers 0.0.13 (TESTING.md TW28, Design Q59).
ROC_TAG_WORKER=${ROC_TAG_WORKER:-nightly-2026-12-16-0107675}
# A caller can set WORK (the self-test runs the scripts in its own dir).
WORK=${WORK:-$ROOT/.work}
# The default roc is where scripts/get-roc.sh installs ROC_TAG ($WORK/nightlies/$ROC_TAG, for a release and for a nightly).
ROC=${ROC:-$WORK/nightlies/$ROC_TAG/roc}
export XDG_CACHE_HOME=$WORK/cache
export ROC_CACHE_DIR=$WORK/cache/roc
mkdir -p "$XDG_CACHE_HOME" "$WORK/bin"
# Git Bash on Windows: roc.exe is a native program and does not read the MSYS form of a path (`/d/a/talon/talon/.work/cache`) in a variable, and `roc test` fails with no text.
# `cygpath -w` gives `D:\a\talon\talon\.work\cache`, which `roc test` reads (`cygpath -m`, `D:/a/...`, does not: tried on the runner). check and fmt read the cache either way.
case $(uname -s) in
MINGW* | MSYS* | CYGWIN*)
    XDG_CACHE_HOME=$(cygpath -w "$XDG_CACHE_HOME")
    ROC_CACHE_DIR=$(cygpath -w "$ROC_CACHE_DIR")
    ;;
esac
export ROOT ROC ROC_TAG ROC_TAG_WORKER WORK
