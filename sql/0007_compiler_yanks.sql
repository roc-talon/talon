-- Slices 268 and 271 (Design Q670, yank Y2; Registry R-AP5): the yanked compilers. Each page of GET /v1/toolchains has the member `yanked`: the tags of this table.
-- nightly: the compiler id (R-IK9, STRICT, 64-bit, R-IK2). tag: the text of the wire. reason: for the operator, not on the wire. at: the time of the yank (ms).
-- The operator yanks with an INSERT and unyanks with a DELETE (docs/registry/compiler-yanks.md). There is no route.
CREATE TABLE compiler_yanks (
  nightly INTEGER PRIMARY KEY,
  tag TEXT NOT NULL,
  reason TEXT NOT NULL,
  at INTEGER NOT NULL
) STRICT;
