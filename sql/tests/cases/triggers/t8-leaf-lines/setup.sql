-- Slice 267, case t8-leaf-lines (Q267-T3, R-SG3). Ids from the R-IK9 table, not from the SQL:
-- 0.1.0 576460769483293183, 0.1.1 576460769483293695 (code 1); N1 nightly-2026-11-26-0000001 5578894082049, N2 nightly-2026-11-27-0000002 5579162517506 (code 0);
-- N1s 1152927083500929025, N2s 1152927083769364482 (code 2, the -safe twins).
INSERT INTO log (idx, grp, version, hash, time) VALUES
  (1, 'roc-lang/roc:linux_x86_64', '0.1.0', 'sha256:s', 1790000000000),
  (2, 'roc-lang/nightlies:linux_x86_64', '0.1.1', 'sha256:s', 1790000000000),
  (3, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-26-0000001', 'sha256:s', 1790000000000),
  (4, 'roc-lang/roc:linux_x86_64', 'nightly-2026-11-27-0000002', 'sha256:s', 1790000000000),
  (5, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-27-0000002-safe', 'sha256:s', 1790000000000),
  (6, 'roc-lang/roc:linux_x86_64', 'nightly-2026-11-26-0000001-safe', 'sha256:s', 1790000000000);
-- Code 3 (release twins, Q267-T5): 0.1.0-safe 1729382274090140159, 0.1.1-safe 1729382274090140671. Every twin id has the group roc-lang/nightlies (R-SG3, Q657).
INSERT INTO log (idx, grp, version, hash, time) VALUES
  (7, 'roc-lang/nightlies:linux_x86_64', '0.1.0-safe', 'sha256:s', 1790000000000),
  (8, 'roc-lang/roc:linux_x86_64', '0.1.1-safe', 'sha256:s', 1790000000000);
