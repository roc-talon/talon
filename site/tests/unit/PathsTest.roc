import lib.Paths

PathsTest :: [].{}

# Tests of site/lib/Paths.roc: rules S-40 to S-43.

t = |owner, repo, shown| { owner, repo, shown }

# S-40: the path of a package with no shown part, and with one. The letter case is kept.
expect Paths.package_path(t("roc-lang", "basic-cli", Err(None))) == Ok("/packages/roc-lang/basic-cli")
expect Paths.package_path(t("lukewilliamboswell", "roc-signals", Ok("engine"))) == Ok("/packages/lukewilliamboswell/roc-signals/engine")
expect Paths.package_path(t("Karakatiza666", "roc-semver", Err(None))) == Ok("/packages/Karakatiza666/roc-semver")

# S-40: parse reads both forms.
expect Paths.parse("/packages/roc-lang/basic-cli") == Ok(t("roc-lang", "basic-cli", Err(None)))
expect Paths.parse("/packages/lukewilliamboswell/roc-signals/engine") == Ok(t("lukewilliamboswell", "roc-signals", Ok("engine")))
expect Paths.parse("/packages/Karakatiza666/roc-semver") == Ok(t("Karakatiza666", "roc-semver", Err(None)))

# S-41: another path, too few or too many parts, an empty part, a trailing slash: no match.
expect Paths.parse("/") == Err(NoMatch)
expect Paths.parse("/packages") == Err(NoMatch)
expect Paths.parse("/packages/roc-lang") == Err(NoMatch)
expect Paths.parse("/package/roc-lang/basic-cli") == Err(NoMatch)
expect Paths.parse("/packages/a/b/c/d") == Err(NoMatch)
expect Paths.parse("/packages//basic-cli") == Err(NoMatch)
expect Paths.parse("/packages/roc-lang/basic-cli/") == Err(NoMatch)
expect Paths.parse("packages/roc-lang/basic-cli") == Err(NoMatch)

# S-42: an unsafe part is refused when printing: empty, `.`, `..`, a slash, a backslash, a NUL byte.
expect Paths.package_path(t("", "r", Err(None))) == Err(Unsafe)
expect Paths.package_path(t(".", "r", Err(None))) == Err(Unsafe)
expect Paths.package_path(t("o", "..", Err(None))) == Err(Unsafe)
expect Paths.package_path(t("o", "a/b", Err(None))) == Err(Unsafe)
expect Paths.package_path(t("o", "r", Ok(""))) == Err(Unsafe)
expect Paths.package_path(t("o", "r", Ok("a\\b"))) == Err(Unsafe)
expect Paths.package_path(t("o", "r", Ok("a\u(0)b"))) == Err(Unsafe)

# S-42: parts that look odd but are safe: `v1..2`, `.hidden`, `a.b`.
expect Paths.package_path(t("o", "v1..2", Ok(".hidden"))) == Ok("/packages/o/v1..2/.hidden")
expect Paths.parse("/packages/o/a.b") == Ok(t("o", "a.b", Err(None)))

# S-42: parse refuses an unsafe part.
expect Paths.parse("/packages/o/..") == Err(NoMatch)
expect Paths.parse("/packages/./r") == Err(NoMatch)
expect Paths.parse("/packages/o/r/..") == Err(NoMatch)

# S-43: a part is percent-encoded when printed (space, non-ASCII); parse decodes it.
expect Paths.package_path(t("o", "a b", Err(None))) == Ok("/packages/o/a%20b")
expect Paths.package_path(t("o", "\u(e9)", Err(None))) == Ok("/packages/o/%C3%A9")
expect Paths.parse("/packages/o/a%20b") == Ok(t("o", "a b", Err(None)))
expect Paths.parse("/packages/o/r/%C3%A9") == Ok(t("o", "r", Ok("\u(e9)")))

# S-43: the decoded part is checked: `%2F` is a slash, `%2e%2e` is `..`. A bad escape is no match.
expect Paths.parse("/packages/o/r%2Fx") == Err(NoMatch)
expect Paths.parse("/packages/o/%2e%2e") == Err(NoMatch)
expect Paths.parse("/packages/o/%zz") == Err(NoMatch)
expect Paths.parse("/packages/o/%2") == Err(NoMatch)
