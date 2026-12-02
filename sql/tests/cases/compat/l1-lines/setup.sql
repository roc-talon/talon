-- Slice 267, case l1-lines (the same state as closure/c4-lines) (Registry R-IK9, R-MX16, Design Q648, Q651 D-LINE and D-ORDER, Q657). Ids from the R-IK9 table (research/release-id/idf.mjs form), not from the SQL.
-- Line 0 (nightly): N1 nightly-2026-11-26-0000001 (t 1000), N2 nightly-2026-11-27-0000002 (t 2000).
-- Line 1 (stable): 0.1.0 (t 1500), 0.2.0 (t 3000), 0.1.5 (t 4000), 0.1.0-rc1 (P 257, t 5000: after its final), 0.1.1 (t 6000: after 0.1.5).
-- Line 2 (nightly -safe twin): N2s = N2 + 2 << 59 (t 2008).
-- The R-IK9 order: N1 < N2 || 0.1.0-rc1 < 0.1.0 < 0.1.1 < 0.1.5 < 0.2.0 || N2s. The order of today (id >> 28, t, id): N1 N2 0.1.0 0.1.5 0.1.0-rc1 0.1.1 0.2.0 N2s.
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES
  (5578894082049, 'linux_x86_64', 'nightly-2026-11-26-0000001', 'a', 'ab', 1, 1000, 1),
  (5579162517506, 'linux_x86_64', 'nightly-2026-11-27-0000002', 'a', 'ab', 1, 2000, 2),
  (576460769483293183, 'linux_x86_64', '0.1.0', 'a', 'ab', 1, 1500, 3),
  (576460786663162367, 'linux_x86_64', '0.2.0', 'a', 'ab', 1, 3000, 4),
  (576460769483295743, 'linux_x86_64', '0.1.5', 'a', 'ab', 1, 4000, 5),
  (576460769483292929, 'linux_x86_64', '0.1.0-rc1', 'a', 'ab', 1, 5000, 6),
  (576460769483293695, 'linux_x86_64', '0.1.1', 'a', 'ab', 1, 6000, 7),
  (1152927083769364482, 'linux_x86_64', 'nightly-2026-11-27-0000002-safe', 'a', 'ab', 1, 2008, 8);
INSERT INTO names VALUES (10, 1, x'0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A0A'), (11, 1, x'0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B0B');
INSERT INTO artifacts VALUES (10, 1, '[]', NULL, NULL, 1), (11, 1, '[]', NULL, NULL, 1);
-- A (10): bot pass on each compiler of lines 0 and 1, an author pass on the twin. One equal result on all: only a line cut can split its runs.
INSERT INTO compat VALUES (10, 5578894082049, 0, 0, 0, NULL, 1, NULL), (10, 5579162517506, 0, 0, 0, NULL, 1, NULL),
  (10, 576460769483293183, 0, 0, 0, NULL, 1, NULL), (10, 576460786663162367, 0, 0, 0, NULL, 1, NULL), (10, 576460769483295743, 0, 0, 0, NULL, 1, NULL),
  (10, 576460769483292929, 0, 0, 0, NULL, 1, NULL), (10, 576460769483293695, 0, 0, 0, NULL, 1, NULL), (10, 1152927083769364482, 0, 1, 0, NULL, 1, 3);
-- B (11): bot pass on N1, bot fail 'dr' on 0.1.0, author fail 'ds' on the twin.
INSERT INTO compat VALUES (11, 5578894082049, 0, 0, 0, NULL, 1, NULL), (11, 576460769483293183, 0, 0, 1, 'dr', 1, NULL), (11, 1152927083769364482, 0, 1, 1, 'ds', 1, 3);
-- Flat transitions (changed 0) between the neighbours of the R-IK9 order in each line, and 2 rows across a line (0.1.0-rc1 after N2, N2s after 0.2.0),
-- as an order with no line cut would write them. A row across a line must not join 2 epochs: the first compiler of a line has no previous (R-IK9).
INSERT INTO transitions VALUES (5579162517506, 0, 5578894082049, 2, 0),
  (576460769483293183, 0, 576460769483292929, 2, 0), (576460769483293695, 0, 576460769483293183, 2, 0),
  (576460769483295743, 0, 576460769483293695, 2, 0), (576460786663162367, 0, 576460769483295743, 2, 0),
  (576460769483292929, 0, 5579162517506, 2, 0), (1152927083769364482, 0, 576460786663162367, 2, 0);
-- A hint of A on each compiler, so the order of `hints` shows the place of each compiler.
INSERT INTO compat_hints SELECT 10, nightly, 0, 1, 1, 0, 0, 1, 1 FROM toolchains;
