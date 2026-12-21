import lib.Reads

Q738Test :: [].{}

# W0 tests of slice 333 (Design Q738) on the Worker side: the registry reads `yanked_by` (R-AP49, R-RE10) in the same statement as the reason of the last yank (R-AP41: no new D1 call). The wire codec is in packages/records/tests/YankedByTest.roc, the answers are in the W2 case reads/q738-yanked-by.

# R-AP49, R-RE10: the statement of the reasons reads the `by` of the last `yanks` row (the same ORDER BY seq DESC LIMIT 1 as the reason).
expect Reads.reasons_select("page").contains("y.by")

# R-AP41: it is still one statement and one table read for the last row: the reason and the `by` are not read by a second statement.
expect Reads.reasons_select("page").split_on("SELECT r.log_index").len() == 2

# R-AP49: the statement still gives a row only for a yanked release that has a `yanks` row (a release with `yanked` = 1 and no row is a broken database, Q627).
expect Reads.reasons_select("page").contains("r.yanked = 1") and Reads.reasons_select("page").contains("EXISTS (SELECT 1 FROM yanks z WHERE z.release = r.log_index)")
