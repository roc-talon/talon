# 297 An old gh must not stop the install

Phase: P2. Status: done, 2026-12-05. Design: Q703 (R-IS3, R-S2; the pattern of Q169 and R-PT20). Reported by the user: `curl -fsSL https://roc-talon.org/install.sh | sh` stopped with exit 16 on Ubuntu 24.04, whose gh 2.46.0 has no `gh attestation` (it came in 2.49.0). The user approved the tests and the install edits.

## 1. Scope

| Step | Behavior |
| --- | --- |
| Usable gh | on PATH, then the probe `gh attestation verify --repo roc-talon/talon --help` exits 0, then `gh auth status` exits 0 |
| Usable | verify the file; a failed verify is exit 16 |
| Not usable | one note: `note: attestation not checked (needs gh 2.49.0 or later, logged in)`; the install or update goes on |

Where: `install/install.sh`, `install/install.ps1`, `tln tool update talon` (`TalonUpdate.gh_state`, `gh_probe_argv`, `attestation_note`; `TalonUpdateFlow.attested!`).

## 2. Tests

- L0: `tests/unit/TalonUpdateTest.roc` (gh_state table, probe argv, note).
- L2 new: `tool/ts8b-attest-old-gh` (old gh, new gh with a failed verify, not logged in). Changed: `tool/ts8-attest` (the probe), 14 cases with the old note text.
- L3: `tools/ts1-update-talon`.
- Install: `install/test.sh` (old gh; the call order), `install/test.ps1` (not run here).

## 3. Verify

- Mutation check: 9 of 9 killed.
- Close run, 2026-12-05: with the version-token change, see the plan row.
- Workaround for 0.0.1 to 0.0.3: `curl -fsSL https://roc-talon.org/install.sh | GH_CONFIG_DIR=/nonexistent sh`.
