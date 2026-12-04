# 292 Share question wording (first-run plan W2)

Phase: P2. Status: done, 2026-12-04. Design: Q692 D7, Q693, rule R-NI16 (rewritten), R-SH8. Plan: `docs/first-run-plan.md` W2. The texts were approved by the user at the test review.

## 1. Scope

- The share question (R-NI16) in plain words, with no "compatibility" and no "probe". It names the host of the configured registry (`FirstRun.host_of`, default `registry.roc-talon.org`), says what is sent and that nothing else is sent, and names `tln share on | tln share off` and `tln help share`. Subject: "sharing test results".
- Every human `tln share` run ends with 2 policy lines (the keep time with the machine id and `tln share forget`; reading needs no sharing). Not in `--json`.
- `tln help share` gets a 4-line body. The one-line help says "test results".

## 2. Tests

| Test | Where |
| --- | --- |
| L0 | `tests/unit/ShareTest.roc` (`l0-8`): the prompt text with 2 hosts, `host_of`, `policy_lines`, subject; `HelpTest.roc` (`l0-5`): the help body and the one-line help |
| L2 | share/sh3, sh4, sh5, sh6, sh37, sh38, sh40, sh41; registry/rg7-firstrun-bad-registry; help/hp1-command-help, sy14-synonym-help |
| L3 | share/fr1-first-run-tty; help/q7-help, q7-no-command |

## 3. Verify

- Mutation check: 10 of 10 killed.
- Close run of 291 and 292, 2026-12-04: check fmt selftest l0 l2 l3 and install/test.sh (118) pass.
