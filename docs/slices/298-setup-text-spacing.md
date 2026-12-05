# 298 Empty lines and a marked title in the setup texts

Phase: P2. Status: done, 2026-12-05. Design: none; the design does not give this text (TW24; R-NI16 gives only the facts that the share prompt must say, and they did not change). Requested and reviewed by the user.

## 1. Scope

| Text | Change | Where |
| --- | --- | --- |
| Share prompt title | an empty line before it; the title is `>>> Help other Roc users pick versions that work? <<<` | `FirstRun.prompt` |
| `recorded talon ...` | an empty line before it | `TalonUpdate.recorded_text` |
| `To start a project, run ...` | an empty line before it | `Setup.end_hint` |

Also: `expand_tree` in `tests/lib.sh` uses `grep --null`, because BSD grep (macOS) reads `-Z` as "decompress".

## 2. Tests

- L0: `tests/unit/ShareTest.roc`, and the unit tests of `TalonUpdate` and `Setup`.
- L2: the `share`, `setup` and `registry` cases that show the 3 texts (`calls.log`).
- L3: `share/fr1-first-run-tty`.

## 3. Verify

- Mutation check: not run (text only; each text is compared in full by L0 and L2).
- Close run, 2026-12-05: check, fmt, selftest, l0, l2, l3 and `install/test.sh` (124 passed) are green.
