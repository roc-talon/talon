# Operator rebind of a package name

Registry R-TP12: "The operator can bind the name to the new account by hand, after a check. This adds the event `operator`." This runbook is the by-hand step. The user decided the proof, the states and the event fields on 2026-11-23 (Design Q641, section 7).

Do not edit `DESIGN*.md` for this. Test of the SQL: `research/operator-rebind/` (section 8).

## 1. When to use it

| Case | Use the rebind? |
| --- | --- |
| A publisher gets 403 `repository-changed` (R-TP9 row 4: both the repository id and the owner id differ from the `repos` row), opens an issue at `ISSUES_URL` (R-TP12), and the check of section 3 passes | Yes |
| One id is equal to the row | No. R-TP9 rows 2 and 3 accept it with no operator: event `transfer` or `recreate`. |
| The repository was only renamed | No. R-TP10 follows the `repository_id`. |
| The owner wants new releases under a new repository, and keeps the old name | No. Use a move (R-AP31, `tln move`). A move changes no binding. |
| The old account is a stranger that took a deleted name | No. The binding stays: R-TP9 row 4 is the protection (R-SE14, R-TP11). |

Design Q40 rejected the operator for each rebind (it treats the owner as an attacker). So this is the rare case, not a normal path.

## 2. What the step changes

| Table | Change | Rule |
| --- | --- | --- |
| `repos` | `repository_id` and `repository_owner_id` of the row of the name get the ids of the new account | R-TP5, R-TP12 |
| `repo_events` | One new row: `action` 9 (`operator`), the ids before and after, `claims` NULL, `time` in ms | R-RE15, R-TP13, R-RE26 |
| Not changed | `state`, `successor`, `state_at`, `time` of `repos`; `repo_checks`; each release, URL, label and log leaf | See section 7 |

`repos.repo` is the id of the lower-case name: `names.id` with `kind` 3 (R-IK2). The SQL reads it from `names` with a subquery, so you compute no hash. Ids of 2^53 or more come back rounded from D1 (R-IK2): read `repo` with `CAST(repo AS TEXT)` only.

## 3. Checks before the rebind

| # | Check | Source |
| --- | --- | --- |
| 1 | The row exists and is bound to the old ids (section 4, query A) | R-TP5 |
| 2 | The new ids are the ids of a real, public repository with that name: `curl -s https://api.github.com/repos/<owner>/<repo>`, members `id` and `owner.id` | R-PU31 (public only) |
| 3 | The new ids differ from the row in both ids (else R-TP9 rows 2 and 3 accept the publish alone) | R-TP9 |
| 4 | The proof (Design Q641 (1), R-TP12): the old GitHub account, or an admin of the old repository, confirms the new binding in the issue of `ISSUES_URL`; or the old repository has a commit that names the new one. When the old account is gone: no rebind. The owner uses a new name and a move (R-AP31). | Design Q641 |
| 5 | The row has the state `active` (query A, `state` 0). A `missing` or `moved` row is refused. | Design Q641 (2) |

Check 2 proves that the ids are the ids of that repository. It does not prove that the person who asks is its owner, and it does not prove that the old owner agrees.

## 4. The batch

Run from `worker/`, with the token loaded (`docs/registry/deploy.md`, Rules for the operator). Use the real database name of `wrangler.toml`.

Query A. Read the row (read only):

```sh
wrangler d1 execute DB --remote --command "SELECT CAST(r.repo AS TEXT) AS repo, r.repository_id, r.repository_owner_id, r.state, CAST(r.successor AS TEXT) AS successor, r.state_at FROM repos r WHERE r.repo = (SELECT id FROM names WHERE kind = 3 AND value = 'owner/repo')"
```

Save the result. The undo needs the old ids.

The batch file. Copy it from `research/operator-rebind/rebind.sql.tmpl` (the test checks that this text is equal). Make a file outside the repository, replace the 5 words in capitals, and keep the quotes around `NAME`. `NAME` is lower case. The 4 ids are digits only.

```sql
-- Operator rebind (Registry R-TP12). Replace the 5 words in capitals, then run the file as one batch.
-- NAME is the lower-case owner/repo. OLD_RID and OLD_OID are the ids that the row has now. NEW_RID and NEW_OID are the ids of the new account.
-- Statement 1: the event. It reads the row and adds one row only when the row has the old ids and the state active (0).
INSERT INTO repo_events (repo, seq, action, repository_id_before, repository_id_after, owner_id_before, owner_id_after, successor, claims, time)
SELECT r.repo, (SELECT COALESCE(MAX(seq), 0) + 1 FROM repo_events e WHERE e.repo = r.repo), 9, r.repository_id, NEW_RID, r.repository_owner_id, NEW_OID, r.successor, NULL, CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)
FROM repos r WHERE r.repo = (SELECT id FROM names WHERE kind = 3 AND value = 'NAME') AND r.repository_id = OLD_RID AND r.repository_owner_id = OLD_OID AND r.state = 0;
-- Statement 2: the binding. The same guard, so it changes the row only when statement 1 added its event.
UPDATE repos SET repository_id = NEW_RID, repository_owner_id = NEW_OID
WHERE repo = (SELECT id FROM names WHERE kind = 3 AND value = 'NAME') AND repository_id = OLD_RID AND repository_owner_id = OLD_OID AND state = 0;
```

Run it once:

```sh
wrangler d1 execute DB --remote --file rebind.sql
```

How it stays safe:

| Property | How |
| --- | --- |
| A wrong old id, a row that is not `active`, or a name that is not in the table, writes nothing | Both statements have the old ids, the state `active` and the name in `WHERE` |
| A second run of the same file writes nothing | The row has the new ids after the first run, so the guard finds no row |
| No `changes()` link between the 2 statements | Both read the same guard. The event comes first, so a row cannot change with no event. |
| One batch | `wrangler d1 execute --file` runs the file in one command. This runbook did not check whether the run is atomic on remote D1 (not tested: no remote access). So read back (section 5): if the first statement ran and the second did not, the read back shows an event with a row that has the old ids. Then run the update of statement 2 alone. |

## 5. Read back

```sh
wrangler d1 execute DB --remote --command "SELECT CAST(r.repo AS TEXT) AS repo, r.repository_id, r.repository_owner_id, r.state, CAST(r.successor AS TEXT) AS successor FROM repos r WHERE r.repo = (SELECT id FROM names WHERE kind = 3 AND value = 'owner/repo')"
wrangler d1 execute DB --remote --command "SELECT e.seq, e.action, e.repository_id_before, e.repository_id_after, e.owner_id_before, e.owner_id_after, e.claims, e.time FROM repo_events e WHERE e.repo = (SELECT id FROM names WHERE kind = 3 AND value = 'owner/repo') ORDER BY e.seq"
```

| Expect | Value |
| --- | --- |
| Row of `repos` | The new ids. `state` and `successor` as before. |
| Last event | `action` 9, the ids before and after as in query A and the batch, `claims` NULL, `time` of now in ms |
| One new event only | The `seq` is the old maximum plus 1 |

Then ask the publisher to run the publish again. It must pass R-TP3 row 5. A read of the name by `GET /v1/packages/<owner>/<repo>/releases` can show the old `repos` item for up to 60 s (`max-age=60`, R-AP1), see section 7 (Q-OR5).

## 6. Undo

Rows of `repo_events` are only added (R-RE6), so an undo does not delete the event. It is a second rebind with the ids swapped and a new `operator` event. Use the same file with `OLD_*` and `NEW_*` exchanged. The first event stays as the record. The test shows this (research/operator-rebind/test.mjs, "undo").

| Step | Action |
| --- | --- |
| 1 | Take the ids from query A of section 4 (the ids before the first run) |
| 2 | Replace `OLD_RID` and `OLD_OID` with the ids now in the row, and `NEW_RID` and `NEW_OID` with the saved old ids |
| 3 | Run the file, and read back (section 5). Expect `seq` + 1 and `action` 9. |

If the old account must lose the name for good, the undo is wrong. Do a new rebind to the right ids.

## 7. Decided (Design Q641)

The user decided on 2026-11-23, all recommended answers. Text: Registry R-TP12.

| Id | Question | Answer |
| --- | --- | --- |
| Q-OR1 | Proof of ownership | The old GitHub account, or an admin of the old repository, confirms in the issue of `ISSUES_URL`; or the old repository gets a commit that names the new one. Old account gone: no rebind. A new name and a move (R-AP31). |
| Q-OR2 | Event fields | The ids before and after, the `successor` of the row, `claims` NULL. |
| Q-OR3 | Row states | Only `active`. A `missing` or `moved` row is refused (the SQL writes nothing). The reconcile sets a found repository `active` again (R-TP11). A move is undone by its owner. |
| Q-OR4 | Which ids | Both ids change. |
| Q-OR5 | `repo_checks` and cache | No reset, no cache drop. A new id is another URL. The cache entry ends in 60 s. |
| Q-OR6 | Public record | The operator also writes the rebind in the issue (`repo_events` is not a log leaf). |

## 8. Test

| Item | Value |
| --- | --- |
| Script | `research/operator-rebind/test.mjs` (30 s time limit, `:memory:`, no network, no file) |
| What it does | Applies `sql/*.sql`, seeds a `repos` row and its events, runs `rebind.sql.tmpl`, checks the rows |
| Run | `TMPDIR=$PWD/.tmp/tmp flock .tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 node research/operator-rebind/test.mjs` |
| Result | `research/operator-rebind/README.md` |

The test uses node:sqlite. D1 is SQLite, but the test is not run on D1 (`wrangler d1 execute --local` is possible and is not done here). The statements use no function that D1 lacks: `julianday`, `CAST`, `COALESCE`.
