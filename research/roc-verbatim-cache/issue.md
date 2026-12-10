# DRAFT (do not post yet)

## Title

Windows: `roc build` fails with "missing files directory" when XDG_CACHE_HOME is a verbatim path (`\\?\D:\...`)

## Version and OS

- roc nightly-2026-11-30-67e986d (windows_x86_64 zip)
- GitHub Actions `windows-latest`, commands run in Git Bash
- Platform: basic-cli 0.28.1 (public, has `targets/x64win`)

## Summary

If `XDG_CACHE_HOME` holds the verbatim form `\\?\D:\...`, `roc build` of an app with a URL
platform fails with `missing files directory`, although `targets/` exists in the cache.
The same command with the plain path `D:\...` works. A verbatim `ROC_CACHE_DIR` alone works.

## Steps

On `windows-latest`, in Git Bash, with `C` = the Windows form of an empty cache dir
(for example `D:\a\x\cache`) and an app `main.roc` that uses the platform
`https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst`:

```
XDG_CACHE_HOME='\\?\'"$C" roc build main.roc --opt=speed --output="$OUT\verbatim.exe"   # exit 1
XDG_CACHE_HOME="$C"      roc build main.roc --opt=speed --output="$OUT\plain.exe"      # exit 0
```

Not run in cmd.exe.

## Actual

```
── ✗ missing files directory ───────────────────────────────────────────────────

The platform targets configuration uses inputs directory `targets/`, but that
directory does not exist.

Platform:
..\cold-b-xdg-verbatim-only-outside\roc\packages\7brgwR8YUqfeGrkdfF1V4GPPN7DnP7f
tqub9KcrTEZtr\main.roc
Expected directory:
..\cold-b-xdg-verbatim-only-outside\roc\packages\7brgwR8YUqfeGrkdfF1V4GPPN7DnP7f
tqub9KcrTEZtr\targets

Create this directory or update the platform `targets` section. Builds cannot
proceed until declared target inputs exist.
```

The paths in the message are relative (`..\...`), not absolute.

## Measured results

One CI job, 12 runs, each `roc build main.roc --opt=speed --output=...`. "Warm" = the platform
was downloaded before by a plain-path build; "cold" = empty cache, the build downloads it.
"inside" = cwd is a sibling dir of the platform dir in the cache; "outside" = cwd is not in
the cache. Cold + inside was not run (the cwd needs a warm cache).

| XDG_CACHE_HOME | ROC_CACHE_DIR | cwd | cache | Result |
|---|---|---|---|---|
| unset | verbatim `\\?\<C>\roc` | outside | warm | OK (0) |
| unset | verbatim | inside | warm | OK (0) |
| unset | verbatim | outside | cold | OK (0) |
| verbatim `\\?\<C>` | unset | outside | warm | FAIL (1) |
| verbatim | unset | inside | warm | FAIL (1) |
| verbatim | unset | outside | cold | FAIL (1) |
| verbatim | verbatim `\\?\<C>\roc` | outside | warm | FAIL (1) |
| verbatim | verbatim | inside | warm | FAIL (1) |
| verbatim | verbatim | outside | cold | FAIL (1) |
| plain `<C>` | plain `<C>\roc` | outside | warm | OK (0) |
| plain | plain | inside | warm | OK (0) |
| plain | plain | outside | cold | OK (0) |

Result: a verbatim `XDG_CACHE_HOME` is the cause. The cwd and the warm/cold state do not
matter. A verbatim `ROC_CACHE_DIR` alone is fine. Earlier runs of the same kind in
Karakatiza666/roc-boink (run 48545178569, job x64win) failed the same way and also showed
that `--no-cache` does not change the result.

## Workaround

Strip the `\\?\` prefix before setting `XDG_CACHE_HOME`.

## Repro workflow

This file was run as is on `windows-latest`. It printed `verbatim exit 1` with the
"missing files directory" message, then `plain exit 0`. (A longer file ran the 12 cases above.)

```yaml
name: roc-verbatim-short
on:
  push:
  workflow_dispatch:
jobs:
  repro:
    runs-on: windows-latest
    defaults:
      run:
        shell: bash
    steps:
      - run: |
          set +e
          N=2026-11-30-67e986d
          PF=https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst
          curl -sSfL -o roc.zip "https://github.com/roc-lang/nightlies/releases/download/nightly-$N/roc_nightly-windows_x86_64-$N.zip"
          unzip -q roc.zip -d roc-unzip
          ROC=$(pwd)/$(find roc-unzip -name roc.exe | head -1)
          mkdir app out
          OUT=$(cygpath -w "$(pwd)/out")
          printf '%s\n' "app [main!] { pf: platform \"$PF\" }" "" "import pf.Stdout" "" \
            "main! = |_args| {" "	Stdout.line!(\"Hello, World!\")?" "	Ok({})" "}" > app/main.roc
          cd app
          for kind in verbatim plain; do
            mkdir -p "../cache-$kind"
            C=$(cygpath -w "$(pwd)/../cache-$kind")
            if [ $kind = verbatim ]; then C='\\?\'"$C"; fi
            echo "== $kind XDG_CACHE_HOME=$C"
            XDG_CACHE_HOME=$C "$ROC" build main.roc --opt=speed --output="$OUT\\$kind.exe"
            echo "$kind exit $?"
          done
```

## Guess only, not checked

A relative-path step (`..\<hash>\targets`) may be resolved against a root that differs when
the cache root is verbatim. Verbatim paths do not accept `..` or `/`. I did not read the
compiler source.

## Possible duplicates

Searched roc-lang/roc issues (open and closed) for: verbatim, `\\?\`, UNC, "missing files
directory", "Expected directory", "inputs directory", ROC_CACHE_DIR, XDG_CACHE_HOME.
No exact duplicate found. Related, not the same:

- https://github.com/roc-lang/roc/issues/11900 (closed): platform targets paths can escape the platform dir with `..`.
- https://github.com/roc-lang/roc/issues/13458 (open): Windows watch / LSP UNC handling.
- https://github.com/roc-lang/roc/issues/12429 (closed): Windows nightly, default cache vs `--no-cache` differ.
- https://github.com/roc-lang/roc/issues/12067 (open): targets section warnings for platform authors.
