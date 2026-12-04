# 293 Fewer prompts (first-run plan W3)

Phase: P2. Status: done, 2026-12-04. Design: Q692 D1 to D6, D10 (user answer), Q694, Q696. Plan: `docs/first-run-plan.md` W3. The user approved that our agents edit `install/install.sh` and `install/install.ps1` in this slice.

## 1. Scope

| Before | After | Rules |
| --- | --- | --- |
| install.sh / install.ps1 ask `Proceed? [Y/n]` | No question; `--yes`, `-Yes`, `TALON_YES=1` still pass `--yes` to setup | R-IS4, R-NI15 (removed), R-IS6 |
| setup: 2 prompts (profile lines, foreign roc) | 1 prompt `tln setup will:` with the items, default yes; no item, no prompt; a declined item prints its manual line | R-NI14 (R-NI13 merged), R-ST2, R-ST4 |
| share question only at the first normal run | with a terminal and no `--yes`, setup asks it after its prompt, before the writes | R-SH11, R-NI16, Q696 |
| prompts for named or obvious downloads | no prompt, the R-NM6 answer line (progress comes in 294) | R-NI6, R-NI12, R-IN3, R-DL3 |
| R-NI5 interactive prompt (default No) | no prompt; non-interactive still exit 13 | R-NI5 |
| roc proxy prompt (default Yes) | no prompt | R-DL8 |

Prompts that stay: R-NI4 (optional), R-NI8 and R-NI17 (tools). Code: `Consent.required_want` (no prompt) and `Consent.tool_want` (the tool prompts), `Consent.setup_items`, `Proxy.want`, SetupFlow step 9, `FirstRunFlow.wanted` and `setup_ask!`.

Moved out: the registry facts in R-T30 step 2 for tools (the user's D10 answer) are slice 296.

## 2. Tests

- L0: ConsentTest, ProxyTest, SafeRocTest (the safe twin, a lead ruling on a missed row).
- L2: new `setup/st21-one-prompt` (9 runs); 58 changed cases in consent, fetch, init, logproof, proxy, registry, roc, setup, share, upgrade, zig. A person's n to a named download now downloads; 3 runs that became the same as others were removed.
- L3: `compilers/dl2-consent-tty`.
- Install: `install/test.sh`, `install/test.ps1` (not run here).

## 3. Verify

- Mutation check: 14 of 14 killed.
- Close run, 2026-12-04: check fmt selftest l0 l2 l3 and install/test.sh pass.
