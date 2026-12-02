# Staged L2 cases of slice 279b

Not active: each case needs a fact of the call order that the design does not give (the order of the calls of 2 publish requests, the closure request of the registry with 2 groups of one repo). The test agent makes each case when the code is green: `UPDATE=1` on the green code, then the test agent reads every expected file against the rows below (TW21: no `/home/` or `/tmp` path, no baked failure). A row that the green code does not give is a dispute, not an update.

## L2-B10 `publish/pf6-multi-package` (Q279-8 (A), Q664 (6))

| Item | Value |
| --- | --- |
| Rules | R-PUB2 R-DI4 R-AP75 R-TP2 R-OUT2 Q658 part 2 Q664 (6) |
| Template | `tests/commands/cases/publish/pu1-publish-ok` (same env: tag 2.1.0 of acme/json, registry `http://127.0.0.1:9`) |
| Release (`fx/http/api.github.com/repos/acme/json/releases/tags/2.1.0`) | assets in this order: `engine-AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU.tar.zst`, `runtime.mjs`, `4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq.tar.zst` |
| Routes | one token route (`127.0.0.1:8/token`, answers once: a second token request gets the `.2` file with status 500, so a second request fails the case); `v1/releases.POST` 201 (the engine body) and `v1/releases.POST.2` 201 (the bare body); the 2 group queries of `roc bump` (`group=github.com%2Facme%2Fjson%2Freleases%2Fdownload%2F%7Bv%7D%2Fengine-` and the bare form), each `{"releases":[],"checked":null,"repos":[]}` |
| Command | `publish` |
| Expect stdout | 2 result lines in the order of the assets: `published acme/json 2.1.0: AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU, 0 facts sent`, then the line of `4gAv...` (the text of each line as `Publish.lines` gives it today; the shown name of the engine line is a proposal: `acme/json/engine 2.1.0`) |
| Expect calls | exactly 1 `http_get` of the token URL; 2 `http_send POST http://127.0.0.1:9/v1/releases`, the first with the body URL `.../2.1.0/engine-AEVC....tar.zst`, the second with `.../2.1.0/4gAv....tar.zst`; no request after a failure |
| Second run (same case) | `.POST.2` answers 422: the engine line is printed, then the failure with its exit code (Q279-8: "a failure stops with its exit code after the earlier ones") |
| Red before 279b | one package (the `engine-` asset is no package asset): 1 POST, 1 line |

## L2-B5 `registry/pf7-closure-prefix` (R-AP15, R-AP16)

| Item | Value |
| --- | --- |
| Rules | R-AP15 R-AP16 R-DI6 R-ID2 Q658 part 2 |
| Template | `tests/commands/cases/registry/sp24-update-held-move` (fake registry, `TALON_REGISTRY=http://127.0.0.1:9`) |
| Header | `base` = roc-signals 0.7.0 bare (`9LY5...`), `engine` = `engine-J3fd...` of 0.7.0 |
| Closure answer | rows of 0.7.1 with `group` `github.com/lukewilliamboswell/roc-signals/releases/download/{v}/` (hash `G8My...`, url bare) and `group` `.../{v}/engine-` (hash `AEVC...`, url `.../0.7.1/engine-AEVC....tar.zst`) |
| Command | `update --no-check --file u1/main.roc` |
| Expect | the request asks the 2 groups (the form of `engine` ends with `engine-`, `IndexQuery.roc:77`); `base` moves to `G8My...`, `engine` moves to `engine-AEVC...`; the engine entry never gets the bare row and the reverse |
| Red before 279b | the `engine` entry is foreign: one group asked, `engine` not moved |
