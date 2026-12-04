# 286 compat.db records the Talon version and the user channel

Phase: P2. Status: done, 2026-12-04. Design: Q680 (from F2 and F7 of the state upgrade audit), Q685 (rulings on the test questions). The slice number and the Q ids come from TalonRegistry.

## 1. Scope

| Table | New column | Value |
| --- | --- | --- |
| `facts` | `talon_version TEXT NOT NULL DEFAULT ''` | `Help.version` on each insert and each replace (also over an old `''` row) |
| `smoke` | `talon_version TEXT NOT NULL DEFAULT ''` | `Help.version` on each insert |
| `pinned` | `channel`, `channel_source` (both `TEXT NOT NULL DEFAULT ''`) | The name and owner/repo of a user-channel build (`Db.GithubChannel`); `''` `''` for other rows. `pinned.source` keeps its R-CV5 meaning. The first-seen row stays. |

- `user_version` stays 1, so 0.0.2 can still read and write the file (it uses named columns).
- An old table gets its columns by `ALTER TABLE ... ADD COLUMN` at the first write to that table only, in the same transaction. A read never changes the file. A `duplicate column name` error is ignored. Another ALTER failure is a failed write (R-CC8).
- Reads do not filter on `talon_version`.

## 2. Tests

| Test | What | Rules |
| --- | --- | --- |
| L3 new `fx/tv1-real-fx-talon-version` | Shape of a new file; versions on facts and smoke; user-channel pin; a read leaves a 0.0.2 file unchanged; the first write adds the columns of that table only; a replace writes the version; a duplicate column; a 0.0.2 client on the upgraded file | R-TF7, R-TF2, R-TF1, R-CV6, R-CH13, R-SM4, Q680, Q685 |
| L3 new `probe/pc2-probe-talon-version` | `tln probe` records the running version | R-TF7, R-P4, R-PB1, R-PB2 |
| Test tool `tests/tools/dumpdb.py` (approved by the user) | Shows the new columns; the running version prints as `<tln-version>`; a missing column reads `''` | |
| 30 `expect/facts.tsv` files | The new columns | |

## 3. Verify

- Mutation check: 8 of 8 killed (empty version, replace keeps the old version, ALTER of other tables, duplicate column as failure, swapped channel fields, empty channel fields, ALTER on a read, empty smoke version). Six of them are caught only by tv1.
- Close run, 2026-12-04: check fmt selftest l0 l2 l3 all pass (the selftest fixture FACTS_TSV in tests/selftest.sh was updated for the new dump by TalonRegistry).
