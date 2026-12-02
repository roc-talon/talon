# Staged L2-A2 of slice 279a (waits for Q279-2)

Done (slice 279b test agent, 2026-12-02): Q279-2 is answered (A) (Design Q664 (2)). The case is `tests/commands/cases/install/ht2-padded-entry/` (the pf entry is `acme/pfx` 0.1.0 with its package in the cache). The plan below is kept as the record.

Not active: the behavior (a warning, an exit, or nothing) is question Q279-2, and the text is the TW24 proposal P2. When Q279-2 is answered (A), the test agent makes the case
`tests/commands/cases/install/ht2-padded-entry/` from this plan and fixes the expected files with `UPDATE=1` on the green code, then reads each file.

| Item | Value |
| --- | --- |
| Rules | R-H4 R-ID5 R-OUT2 Q658 (1) TW24 |
| Project | `p1/main.roc`: an app with `pf: platform "https://github.com/acme/pf/releases/download/0.1.0/<real 44-char hash>.tar.zst"` and `sat: "https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/13vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu.tar.zst"` |
| Cache | `packages/<pf hash>/main.roc` (a platform). No dir for the padded entry. |
| Command | `install --no-check --file p1/main.roc` |
| Expect stderr | the line P2 once: `warning: $PROJECT/p1/main.roc: sat: the hash 13vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu has leading 1 characters that roc does not write; the text of this hash is 3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu. Talon does not change this entry.` |
| Expect | exit 0; the header is not changed (tree.diff has no line of `p1/main.roc`); no `http_get` and no download for `rocsat` (the entry is foreign, R-H4); the `pf` entry runs as before |
| Red reason before 279a | no warning; the padded entry is a release, so install tries to fetch `packages/13vAU...` |

Option (B) of Q279-2 (exit 19) or (C) (silent) changes the expected stderr and exit only.
