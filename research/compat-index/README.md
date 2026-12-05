# compat index check (Design Q704)

`plan.mjs` gives the query plan and the time of each statement that reads `compat`, with both secondary indexes and with each one dropped. It reads `sql/*.sql` and `worker/sql/`, and writes nothing.

Run from the repo root, in a capped scope:

| Command | Output |
|---|---|
| `node research/compat-index/plan.mjs plan` | The plans with no table statistics |
| `node research/compat-index/plan.mjs plan-stats` | The plans after `ANALYZE` on 2.4 M synthetic rows |
| `node research/compat-index/plan.mjs time` | The size after `VACUUM` and the best time of 25 runs |

Result of 2026-12-06 (3000 artifacts, 400 compilers, 2 targets, each artifact on each compiler):

| Setup | Size | `closure/nearest` | `closure/runs` | Transitions count |
|---|---|---|---|---|
| Both indexes | 195.8 MB | 2.2 ms | 37.4 ms | 1.5 ms |
| No `compat_artifact_target` | 142.6 MB | 7.3 ms | 36.6 ms | 1.6 ms |
| No `compat_nightly` | 142.6 MB | 2.2 ms | 37.7 ms | 2.4 ms |

Limits: the data is dense, which is the best case for a drop of `compat_nightly`. With no statistics, a drop of `compat_nightly` gives a full scan of `compat` in the transitions triggers.
