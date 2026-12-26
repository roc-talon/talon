# Slice 351 prototype (throwaway)

The test agent of slice 351 made the expected files of the `q752-*` L2 cases with `UPDATE=1` on this prototype (TW22). It is not the code of the slice: the code agent writes its own.

| File | What |
| --- | --- |
| `proto.diff` | The prototype change of `cli/` (Vars.wants_of_add, PickFlow.prepare!, PickAsk.replaced_key_range, ResolveLoad.prepared!) against 8b0f5172c |
| `mkcases.sh` | Makes the `q752-*` case inputs (no `expect/`) in a tree: `mkcases.sh <repo root>`. The `rules` files were written after it |

With the prototype: check, fmt, L0, L2 (all cases) and L3 pass.
