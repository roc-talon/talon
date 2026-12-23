import ../../Load

## Slice 341 (`docs/slices/341-342-readme-after-page.md`, 2.7): the loop guard of the automatic load (S-115) and the problems that do not change (S-117).
## They run with `roc test checks.roc`.
LoadTest :: [].{}

# S-115: no time is stored: a load is allowed.
expect Load.may_reload(Err(None), 1_000_000)

# S-115: the last load was 59,999 ms ago: no load.
expect !Load.may_reload(Ok(1_000_000), 1_059_999)

# S-115: the last load was 60,000 ms ago: a load is allowed.
expect Load.may_reload(Ok(1_000_000), 1_060_000)

# S-115: the stored time is later than now (the clock went back): a load is allowed.
expect Load.may_reload(Ok(1_000_001), 1_000_000)

# S-117: the problems of the other errors are as before.
expect Load.problem(HttpErr(Status({ status: 404, url: "", headers: [], body: [] }))) == Absent

expect Load.problem(HttpErr(Status({ status: 503, url: "", headers: [], body: [] }))) == Broken

expect Load.problem(HttpErr(Network("failed"))) == Offline

expect Load.problem(HttpErr(Timeout)) == Offline
