-- Reference only (test agent, slices 268 and 271): a table that the W1 case schema/s8-compiler-yanks and the W2 yank cases accept. Not the product: the code agent writes sql/0007_*.sql.
CREATE TABLE compiler_yanks (
  nightly INTEGER PRIMARY KEY,
  tag TEXT NOT NULL,
  reason TEXT NOT NULL,
  at INTEGER NOT NULL
) STRICT;
