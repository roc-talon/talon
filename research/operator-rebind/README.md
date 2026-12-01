# Operator rebind: SQL test

Runbook: `docs/registry/operator-rebind.md` (Registry R-TP12, R-RE15).

| File | Use |
| --- | --- |
| `rebind.sql.tmpl` | The batch of the runbook (2 statements, 5 words to replace) |
| `test.mjs` | Test on node:sqlite `:memory:` with `sql/*.sql`. Time limit 30 s. No network, no file written. |

Run: `TMPDIR=$PWD/.tmp/tmp flock .tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 node research/operator-rebind/test.mjs`

## Result (2026-11-23, node 26.7.0)

19 checks, all PASS (after Design Q641: the SQL has `state = 0` in both statements).

| Check | Result |
| --- | --- |
| Rebind: new ids, `state`, `successor`, `state_at`, `time` stay, one event (seq 2, action 9, ids before and after, `claims` NULL, `time` in ms) | PASS |
| Same file twice | No second write |
| Undo (ids swapped) | Ids restored, a new event seq 3; the first event stays |
| Wrong old repository id or owner id; unknown name; name with capitals | No change, no event |
| A `moved` row with a successor | Refused: no change, no event, other rows stay |
| A `missing` row | Refused: no change, no event. After it is `active`, the same file works |
| Triggers | None on `repos`, `repo_events`, `names` (0002 has none for them) |

Not tested: remote D1 (`--file` atomicity), local D1 (Miniflare), the effect on the reconcile and on the R-AP1 cache (runbook section 7, Q-OR5).
