# Slice 327: `tln tool update talon@<version>` and the one age note (Design Q732)

Status: code (green). Tests by the test agent, approved by the human. Code agent: this file.

## 1. User decisions (Design Q732)

| # | Decision |
| --- | --- |
| 1 | A downgrade (`talon@<lower>`) is refused: exit 2, the text of R-S6 with the install script |
| 2 | The URL in that text is `roc-talon.org` (`install.sh`; Windows: `install.ps1` with `TALON_VERSION`) |
| 3 | A leading `v` is accepted (`talon@v0.0.6` is `talon@0.0.6`). The text names the version with no `v` |
| 4 | `tln tool update app@1.2.0` and `tln tool rebuild app@1.2.0` get the hint `To install a version, run: tln tool install <operand>` (`tool remove` has none) |
| 5 | One age note for all commands: `<id> <version> was released <n> ago, less than min-release-age (<m>) ago. It is used because the version is named.` The R-C16 form ends `It is not hidden by min-release-age-exclude: <pattern>` |
| 6 | `<n>` is whole hours under one day, else whole days (rounded down). `<m>` is the setting in whole days (`2d`), else whole hours (`36h`) |
| 7 | `<id>` is the alias for a package, `owner/repo` for a tool and for Talon, the own form for a compiler |
| 8 | A named version that is equal to the installed one is `current` with no age note |

## 2. Scope

| Item | Rules |
| --- | --- |
| `tool update talon@<version>`, `roc-talon/talon@<version>`, with `--from-source` (builds the tag `v<version>`) | R-S2, R-S6, R-T9, R-FL12 |
| The checks run in order, each stop is exit 2: not exact, lower than installed, not in the list, no asset for this machine | R-S2 |
| `current` for the same version, `Newer` otherwise. `min-release-age` does not hide the named release. The age note prints for `Newer` | R-S6, R-T9, R-C7 |
| The hint for `update` and `rebuild` of another tool | R-T24, R-T7 |
| One text for the age note (R-C7) and for the exclude note (R-C16) | R-C7, R-C16 |

## 3. Code

| File | Change |
| --- | --- |
| `cli/lib/Age.roc` | `note` (R-C16) in the new form. New `named_note` and `named_text` (R-C7). Private `young_text`, `age_unit`, `setting_unit` |
| `cli/lib/TalonUpdate.roc` | `check_named` (checks 1 and 2), `pick_named` (checks 1 to 4), `named_note`. `is_target` accepts a selector on `talon` |
| `cli/lib/TalonUpdateFlow.roc` | Reads the selector as typed. Checks 1 and 2 run before the release list is read (no request for a stop). `pick_named` in place of `pick` for a named run. The note `note: ...` for `Newer` |
| `cli/lib/ToolManage.roc` | `update talon@<x>` parses the name only (`Ref.parse` has no `v`). Hint for `update` and `rebuild` |
| `cli/lib/Pick.roc`, `Init.roc`, `ToolInstall.roc`, `ToolFlow.roc` | The old texts (`is <n>d old`, `was released at <time>`) use `Age.named_note` or `Age.named_text`. `ToolInstall.age_note` takes `now` and `min_age`. `Init` and `ToolFlow` print with the prefix `note: ` |

## 4. Order of the stops (R-S2)

```mermaid
flowchart TD
    A["operand talon@X"] --> B{"X is v? + 3 numbers?"}
    B -->|no| E1["exit 2: not an exact version"]
    B -->|yes| C{"X lower than installed?"}
    C -->|yes| E2["exit 2: no older tln, install script"]
    C -->|no| D["release list (GitHub, cache)"]
    D --> F{"release X in the list?"}
    F -->|no| E3["exit 2: no release X"]
    F -->|yes| G{"asset for this machine?"}
    G -->|no| E4["exit 2: X has no asset"]
    G -->|yes| H{"X equal to installed?"}
    H -->|yes| I["current, no note"]
    H -->|no| J["age note if young, then install"]
```

## 5. Tests

L0: `TalonNamedTest` (new), `ToolManageTest`, `TalonUpdateTest`, `AgeTest`, `PickTest`, `InitTest`, `ToolTest`, `OracleTest`, `ToolchainTest`. L2: `tool/ts11-named-version`, `ts12-selector-hint`, `ts13-named-source`, `add/n327-add-named-young` and the cases that changed in the age note line.

## 6. Disputes (code agent)

See the report of the code agent: `TalonUpdateTest` line 144 (old R-C16 text), `FlagtableTest` (row `tool update talon@<version>`), `ts11-named-version/expect/exit` (the entry `commands` always exits 0).
