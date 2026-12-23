# 340 The test results of a package are kept in the Cache API

Phase: site. Status: tests approved and code written (2026-12-22). Live on roc-talon.org since 2026-12-22. The user approved the slice on 2026-12-22 ("start the slice for the compatibility cache bug").

## The fault

`Registry.compat!` (`site/Registry.roc`) says that the results stay in the Cache API for 5 minutes. It calls `Cache.default.put_after!` and drops the response that it gives. The put is attached to that response (`after`), so it runs only when the Worker sends that response. The Worker sends the page, so the put never runs, and each view of a package page asks the registry again: one GET for `/v1/toolchains` (kept 5 minutes in the isolate) and one GET for each tested version. Found by slice 325 (F16), where the same pattern never kept a README.

## Rules

| Id | Rule |
| --- | --- |
| CC1 | After an answer of the registry, `compat!` writes the results with `Cache.put!`, `max-age=300`, before it returns. The key does not change |
| CC2 | A second view in 5 minutes sends no `GET /v1/artifacts/{hash}/compat` |
| CC3 | `NoAnswer` is not kept: the next view asks again |
| CC4 | A put that fails is logged, and the page has the results |
| CC5 | A kept text that does not decode is a miss (as now) |

Effect for a visitor: a new test result can show up to 5 minutes later than now. The comment in the code promised this from the start.

## Tests

`Cache.put!` is an effect of the platform, so there is no unit test for it. The e2e section `compat_cache` in `site/tests/e2e/e2e.mjs` runs against a local `wrangler dev` and a fake registry that counts the GETs for each path:

| # | Check | Rule |
| --- | --- | --- |
| K1 | View 1 asks for each tested version one time. View 2 asks for none, and shows the same results | CC1, CC2 |
| K2 | The registry gives 500 for a version: the page is 200 with no results. The registry is good again: the next view asks again and shows the results. The view after it asks for none | CC3 |
| K3 | Client navigation (`/api/packages/...`) after a page view asks for none | CC2 |

CC4 and CC5 have no test: nothing in a local run makes the put fail, and CC5 does not change.

Red today: K1, the last step of K2, K3.
