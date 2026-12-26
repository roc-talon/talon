# Slice 347 prototype (Design Q748)

| File | Use |
| --- | --- |
| `hybrid.py` | Builds `expect/calls.log` of the q748 L2 cases: the registry runs from the `install <name>@<range>` equivalent, the `direct` and `--offline` runs from the code of be07062df |
| `WantProto.roc`, `proto-driver.roc` | A prototype of `PickIndex.want_candidates` and `Index.want_prefixed`, with the rows of `tests/unit/WantslotTest.roc`. Run: `cd research/q748-want-query && $ROC test proto-driver.roc` (capped). Not the code of the slice |
