# Package metadata: `package.toml`

Talon shows a description, tags, a licence and a docs link for each package. By default they come from the GitHub repository. A repository with more than one package has one GitHub text for all of them, so give each package its own `package.toml`.

## 1. Write one file for each package

Put `package.toml` in the folder of the package's `main.roc`:

```
my-repo/
  core/main.roc
  core/package.toml
  adapters/basic-cli/main.roc
  adapters/basic-cli/package.toml
```

```toml
description = "Runs my-lib queries in basic-cli apps. Needs basic-cli 0.20 or later"
tags = ["database", "basic-cli", "sqlite"]
license = "UPL-1.0"
docs = "https://example.github.io/my-repo/"
```

| Key | Rules |
| --- | --- |
| `description` | One line of plain text, 1 to 200 characters. Say what is different about this package, not about the repository. |
| `tags` | At most 8. Lower case `a-z`, `0-9` and `-`, at most 30 characters each. Talon drops `roc`, `roc-lang`, `package`, `library` and `platform`. |
| `license` | An SPDX id, for example `MIT` or `UPL-1.0`. |
| `docs` | A URL that starts with `https://`. |

All keys are optional. A key that is missing or not valid comes from GitHub (the description, the topics, the licence; `docs` has no GitHub source). A file that is not valid TOML or is larger than 16 KiB is ignored. A fault never stops the release.

## 2. Put the file in the bundle

Give the file to `roc bundle` after `main.roc`, so that it is at the root of the archive, next to `main.roc`:

```sh
roc bundle core/main.roc core/package.toml --output-dir dist
roc bundle adapters/basic-cli/main.roc adapters/basic-cli/package.toml --output-dir dist
```

Check: `zstd -dc dist/<hash>.tar.zst | tar -t` lists `main.roc` and `package.toml`. The name must be exactly `package.toml`, in lower case, at the root.

## 3. Release

The registry reads the file when it indexes a new release. A release that is already published keeps the GitHub text, because its archive cannot change. Normally there is no need for a release only for metadata: the text comes with the next one.

Icons are not supported yet.
