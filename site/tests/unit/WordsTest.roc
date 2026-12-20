import lib.Words

WordsTest :: [].{}

# Tests of site/lib/Words.roc: rules S-50 to S-59.

day = 86400000

now = 1797681600000

ago = |ms| Words.age({ now, then: now - ms })

# S-50: under one day (also 23 h 59 min 59.999 s) is `today`. A time in the future is `today`.
expect ago(0) == "today"
expect ago(day - 1) == "today"
expect Words.age({ now, then: now + 5 * day }) == "today"
expect Words.age({ now, then: now + 1 }) == "today"

# S-50: one day is `yesterday`, 2 to 29 days are `N days ago`.
expect ago(day) == "yesterday"
expect ago(2 * day - 1) == "yesterday"
expect ago(2 * day) == "2 days ago"
expect ago(3 * day) == "3 days ago"
expect ago(29 * day) == "29 days ago"

# S-50: 30 days is `1 month ago`, months are days // 30 up to 11, from 360 days it is years.
expect ago(30 * day) == "1 month ago"
expect ago(59 * day) == "1 month ago"
expect ago(60 * day) == "2 months ago"
expect ago(359 * day) == "11 months ago"
expect ago(360 * day) == "1 year ago"
expect ago(365 * day) == "1 year ago"
expect ago(729 * day) == "1 year ago"
expect ago(730 * day) == "2 years ago"

# S-51: the UTC date.
expect Words.date(0) == "1970-01-01"
expect Words.date(1797656014000) == "2026-12-19"
expect Words.date(1709164800000) == "2024-02-29"
expect Words.date(1798761599999) == "2026-12-31"
expect Words.date(1798761600000) == "2027-01-01"

# S-52: bytes, one decimal, decimal units.
expect Words.size(0) == "0 B"
expect Words.size(999) == "999 B"
expect Words.size(1000) == "1.0 KB"
expect Words.size(3789) == "3.8 KB"
expect Words.size(124795) == "124.8 KB"
expect Words.size(4500000) == "4.5 MB"
expect Words.size(15119334) == "15.1 MB"
expect Words.size(23916789) == "23.9 MB"
expect Words.size(1000000000) == "1.0 GB"

# S-52: the unit is chosen after the rounding: 999_949 is 999.9 KB, 999_950 would be 1000.0 KB so it is 1.0 MB.
expect Words.size(999949) == "999.9 KB"
expect Words.size(999950) == "1.0 MB"
expect Words.size(999999) == "1.0 MB"

# S-53: the 15 target names of prod.
expect Words.target_name("arm64mac") == "macOS, Apple silicon"
expect Words.target_name("x64mac") == "macOS, Intel"
expect Words.target_name("x64musl") == "Linux, x64"
expect Words.target_name("arm64musl") == "Linux, ARM64"
expect Words.target_name("x64glibc") == "Linux, x64, glibc"
expect Words.target_name("arm64glibc") == "Linux, ARM64, glibc"
expect Words.target_name("x64v1musl") == "Linux, x64, older processors"
expect Words.target_name("arm64v1musl") == "Linux, ARM64, older processors"
expect Words.target_name("x64v1glibc") == "Linux, x64, glibc, older processors"
expect Words.target_name("x64win") == "Windows, x64"
expect Words.target_name("x64mingw") == "Windows, x64, MinGW"
expect Words.target_name("x64v1mingw") == "Windows, x64, MinGW, older processors"
expect Words.target_name("x64openbsd") == "OpenBSD, x64"
expect Words.target_name("x64v1openbsd") == "OpenBSD, x64, older processors"
expect Words.target_name("wasm32") == "WebAssembly"

# S-53: the system of a target.
expect Words.target_system("arm64mac") == Ok("macOS")
expect Words.target_system("x64v1glibc") == Ok("Linux")
expect Words.target_system("x64mingw") == Ok("Windows")
expect Words.target_system("x64v1openbsd") == Ok("OpenBSD")
expect Words.target_system("wasm32") == Ok("WebAssembly")

# S-54: an unknown target is shown as it is, with no system. The compare is exact (no case fold).
expect Words.target_name("riscv64gc") == "riscv64gc"
expect Words.target_name("") == ""
expect Words.target_name("X64MAC") == "X64MAC"
expect Words.target_system("riscv64gc") == Err(NoSystem)

# S-57: the systems of the targets, each once, in the fixed order. An unknown target is left out.
expect Words.systems(["x64win", "x64mac", "arm64mac", "x64musl"]) == ["macOS", "Linux", "Windows"]
expect Words.systems(["wasm32", "x64openbsd", "riscv64gc"]) == ["OpenBSD", "WebAssembly"]
expect Words.systems([]) == []

# S-58: the card text of the modules.
expect Words.exposes_text({ hits: [], total: 0 }) == Err(None)
# S-58: no hit gives `Err(None)`, also when the package has modules.
expect Words.exposes_text({ hits: [], total: 5 }) == Err(None)

# S-58: all modules are hits (rest 0): the list, `and` before the last.
expect Words.exposes_text({ hits: ["A"], total: 1 }) == Ok("Exposes A.")
expect Words.exposes_text({ hits: ["A", "B"], total: 2 }) == Ok("Exposes A and B.")
expect Words.exposes_text({ hits: ["A", "B", "C"], total: 3 }) == Ok("Exposes A, B and C.")
expect Words.exposes_text({ hits: ["A", "B", "C", "D"], total: 4 }) == Ok("Exposes A, B, C and D.")

# S-58: rest above 0: the hits, then ` and N more` (N = total - named).
expect Words.exposes_text({ hits: ["Sqlite", "SqlMigration"], total: 22 }) == Ok("Exposes Sqlite, SqlMigration and 20 more.")
expect Words.exposes_text({ hits: ["Sqlite"], total: 33 }) == Ok("Exposes Sqlite and 32 more.")
expect Words.exposes_text({ hits: ["A"], total: 2 }) == Ok("Exposes A and 1 more.")

# S-58: more than 4 hits: the first 4 are named, the other hits count in the rest.
expect Words.exposes_text({ hits: ["A", "B", "C", "D", "E", "F"], total: 10 }) == Ok("Exposes A, B, C, D and 6 more.")
expect Words.exposes_text({ hits: ["A", "B", "C", "D", "E"], total: 5 }) == Ok("Exposes A, B, C, D and 1 more.")
expect Words.exposes_text({ hits: ["A", "B", "C", "D"], total: 5 }) == Ok("Exposes A, B, C, D and 1 more.")

# S-59: the fact line of a card.
expect Words.kind_fact({ kind: Package, modules: ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J"], target_names: [] }) == "Package, 10 modules"
expect Words.kind_fact({ kind: Package, modules: ["A"], target_names: [] }) == "Package, 1 module"
expect Words.kind_fact({ kind: Package, modules: [], target_names: [] }) == "Package, 0 modules"
expect Words.kind_fact({ kind: Platform, modules: ["A"], target_names: ["x64win", "arm64mac", "x64musl", "x64mac"] }) == "Platform for macOS, Linux and Windows"
expect Words.kind_fact({ kind: Platform, modules: [], target_names: ["wasm32"] }) == "Platform for WebAssembly"
expect Words.kind_fact({ kind: Platform, modules: [], target_names: ["x64mac", "x64win"] }) == "Platform for macOS and Windows"
expect Words.kind_fact({ kind: Platform, modules: [], target_names: [] }) == "Platform"
expect Words.kind_fact({ kind: App, modules: [], target_names: [] }) == "Tool"
expect Words.kind_fact({ kind: Unknown, modules: [], target_names: [] }) == "Unknown"

# S-55: the install command of each kind. A platform needs `--platform` (R-AD33). A prefixed name has the shown part.
expect Words.install_command(Package, "roc-lang/path") == Ok("tln add roc-lang/path")
expect Words.install_command(Platform, "roc-lang/basic-cli") == Ok("tln add --platform roc-lang/basic-cli")
expect Words.install_command(App, "lukewilliamboswell/roc-blueprint/blueprint-sbom") == Ok("tln tool install lukewilliamboswell/roc-blueprint/blueprint-sbom")
expect Words.install_command(Package, "lukewilliamboswell/roc-signals/engine") == Ok("tln add lukewilliamboswell/roc-signals/engine")
expect Words.install_command(Platform, "karakatiza666/roc-boink/boink-web") == Ok("tln add --platform karakatiza666/roc-boink/boink-web")
expect Words.install_command(Unknown, "a/b") == Err(UnknownKind)

# S-56: the words for the kinds. An app is a Tool.
expect Words.kind_label(App) == "Tool"
expect Words.kind_label(Package) == "Package"
expect Words.kind_label(Platform) == "Platform"
expect Words.kind_label(Unknown) == "Unknown"

# S-79 (slice 321): the rating with the name of its provider.
expect Words.rating_text([{ provider: "github", count: 12 }]) == Ok("12 GitHub stars")
expect Words.rating_text([{ provider: "github", count: 1 }]) == Ok("1 GitHub star")
expect Words.rating_text([{ provider: "github", count: 0 }]) == Err(None)
expect Words.rating_text([]) == Err(None)

# S-79: a provider that the site has no words for is not shown (a newer registry can send it).
expect Words.rating_text([{ provider: "other", count: 7 }]) == Err(None)
expect Words.rating_text([{ provider: "github", count: 12 }, { provider: "other", count: 7 }]) == Ok("12 GitHub stars")
