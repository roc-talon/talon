# The time of the optimized Worker build

Question: why did `roc build --opt=speed` of the registry Worker become much slower from slice 313 to slice 316? Date: 2026-12-20. Compiler: nightly-2026-11-27-f79ae91.

## Cause

A record that the code reads from a D1 row (`result.all()` with a record type) gets a derived CBOR decoder. With `--opt=speed` the compiler makes one nested function for each field of the record.
The phase "Shared Lambda-Set Solving" then compares the uses ("occurrences") of these functions. **The number of occurrences doubles for each field.** One more field in the largest record makes this part about 2 times slower or more.

| Record | Fields in 313 | 314b | 314c1 and 316 | Now |
| --- | --- | --- | --- | --- |
| `IngestRoutes.LabelSqlRow` | 14 | 14 | 15 (`is_app`) | removed |
| `Reads.ReleaseRow`, as read from a row | 13 | 14 (`kind`) | 14 | 7 and 7 |
| `ReconcileCron.Claimed` (the largest now) | 10 | 10 | 10 | 10 |

Slice 316 added no field. It added a second place that reads `LabelSqlRow` (the pre-read). That this is the cause of its extra time is probable, not proved.

The size of the code is not the cause: an `--opt=dev` build grows 1 % from 314b to 314c1, and `--opt=size` takes the same time for both. These modes do not have the problem, so they do not show it.

## Change

| Part | Content |
| --- | --- |
| `Reads.ReleaseHead`, `Reads.ReleaseRest`, `Reads.release_row` | The 2 parts of a release row, and the function that joins them |
| `ReadRoutes.release_rows` | Reads the parts from the same result and joins them. The decoder skips the columns that a part does not have. All readers of release rows use it |
| `IngestRoutes.label_rows` | Uses `release_rows`, and reads `has_ingest` and `is_app` as a third small record |

The SQL, the D1 calls and the GitHub calls did not change. The Worker now decodes the bytes of a release result 2 times (3 times for a label read). The CPU time of this at run time was not measured.

## Measures

`--opt=speed`, this machine, 2026-12-20:

| Source | Wall | User | Lambda-set solving | LLVM | Largest occurrences | wasm |
| --- | --- | --- | --- | --- | --- | --- |
| 314b (08da17ae) | 538 s | 558 s | 432.8 s | 95.9 s | 24574 or more (stopped) | 6.63 MB |
| 316 (e84ea544) | did not end here (CI: 1331 s) | | not ended | | 49150 or more (stopped) | |
| 316 with the change | 212 s | 232 s | 5.9 s | 180.7 s | 5116 (complete) | 6.72 MB |

The load of the machine was 8 to 12 in the last build, from other programs. All LLVM passes were slower by the same factor (1.9) than in the 314b build, and the code is only 1.3 % larger. So the LLVM difference is probably the machine and not the source.

## Rules for later slices

| # | Rule |
| --- | --- |
| 1 | A record that is read from a D1 row has 10 fields or less. Split a larger one as `ReleaseHead` and `ReleaseRest`. This is also for a record that gets one more column |
| 2 | Use one function for each row type to read it. Each other place can make its own copy of the decoder |
| 3 | Look at "Shared Lambda-Set Solving" when the build gets slower. If it is more than about 10 s, look for the record with `lambda-groups.sh` |
| 4 | An `--opt=dev` build does not show the problem |

The Roc compiler has a change for this comparison (roc-lang/roc PR 13927, issue 13412, merged 2026-12-15). The compiler of the Worker does not have it. If it removes the problem, rule 1 is not necessary after a compiler update. This was not tested.

## Scripts

Run each one in a capped scope (16 GB, 600 s).

| Script | Use |
| --- | --- |
| `speed-build.sh <dir> <out.wasm>` | One optimized build with the time of the solver, the time of LLVM and the load. `ROC_WORKER` is the compiler |
| `lambda-groups.sh <dir> <log>` | The groups with the most occurrences and their source lines, from a Debug build of the compiler in gdb (`ROC_DEBUG`). It stops after 170 s, before a slow build ends: the numbers are then a lower limit. `Cbor:1788` is the field reader of a record |
| `lambda-groups.py` | The gdb part of `lambda-groups.sh` |
| `wasm-stats.mjs <a.wasm> [--top N]` | The size of the code and of the largest functions |

In the log, a chain such as 10, 22, 46, 94, 190 in groups that follow each other is one record. The next number of the chain is one more field.
