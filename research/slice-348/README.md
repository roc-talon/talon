# Slice 348 prototype (Design Q749)

| File | Use |
| --- | --- |
| `dup-scan.py` | Lists the expected calls.log bodies of the L2 cases whose closure body has one group text 2 or more times: `research/slice-348/dup-scan.py tests/commands/cases` |
| `mk-cases.py` | Writes `given/`, `fx/`, `entry`, `rules` of the L2 cases `registry/q749-*` (never `expect/`). The texts of `rules` are in `rules/` |
| `merge-bodies.py` | A reference of the merge rule in Python. Rewrites the closure bodies of the given calls.log files (`--check`: prints only). It made the expected bodies of the q749 cases |
| `MergeProto.roc`, `GroupmergeProto.roc`, `proto-driver.roc` | A prototype of `ClosureRequest.merge_groups` with the rows of expects 1 to 3 of `tests/unit/GroupmergeTest.roc` (`GroupmergeProto.roc` is a copy made with `sed`, then `roc fmt`). Run: `cd research/slice-348 && $ROC test proto-driver.roc` (capped). Not the code of the slice |
