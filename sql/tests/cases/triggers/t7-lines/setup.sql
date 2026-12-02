-- Slice 267, case t7-lines. Ids from the R-IK9 table (research/release-id/idf.mjs form), not from the SQL.
-- R-SG3 (Q267-T3): each toolchains row has its leaf. A release id (odd code) has the group `roc-lang/roc:<target>`, a nightly id `roc-lang/nightlies:<target>`.
INSERT INTO log (idx, grp, version, hash, time) VALUES
  (1, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-26-0000001', 'sha256:s', 1790000000000),
  (2, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-27-0000002', 'sha256:s', 1790000000000),
  (3, 'roc-lang/roc:linux_x86_64', '0.1.0', 'sha256:s', 1790000000000),
  (4, 'roc-lang/roc:linux_x86_64', '0.2.0', 'sha256:s', 1790000000000),
  (5, 'roc-lang/roc:linux_x86_64', '0.1.5', 'sha256:s', 1790000000000),
  (6, 'roc-lang/roc:linux_x86_64', '0.1.0-rc1', 'sha256:s', 1790000000000),
  (7, 'roc-lang/roc:linux_x86_64', '0.1.1', 'sha256:s', 1790000000000);
-- Line 0: N1 nightly-2026-11-26-0000001 (t 1000), N2 nightly-2026-11-27-0000002 (t 2000).
-- Line 1: 0.1.0 (t 1500), 0.2.0 (t 3000), 0.1.5 (t 4000), 0.1.0-rc1 (P 257, t 5000), 0.1.1 (t 6000).
-- The R-IK9 order: N1 < N2 || 0.1.0-rc1 < 0.1.0 < 0.1.1 < 0.1.5 < 0.2.0. Today (id >> 28, t, id): N1 N2 0.1.0 0.1.5 0.1.0-rc1 0.1.1 0.2.0.
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES
  (5578894082049, 'linux_x86_64', 'nightly-2026-11-26-0000001', 'a', 's', 1, 1000, 1),
  (5579162517506, 'linux_x86_64', 'nightly-2026-11-27-0000002', 'a', 's', 1, 2000, 2),
  (576460769483293183, 'linux_x86_64', '0.1.0', 'a', 's', 1, 1500, 3),
  (576460786663162367, 'linux_x86_64', '0.2.0', 'a', 's', 1, 3000, 4),
  (576460769483295743, 'linux_x86_64', '0.1.5', 'a', 's', 1, 4000, 5),
  (576460769483292929, 'linux_x86_64', '0.1.0-rc1', 'a', 's', 1, 5000, 6),
  (576460769483293695, 'linux_x86_64', '0.1.1', 'a', 's', 1, 6000, 7);
-- Artifact 1 is a package with a release (log 15), so it is the newest of its group and a member of the bot set at bound 15 on each compiler (R-MX11), as in t3.
INSERT INTO log (idx, grp, version, hash, time) VALUES (15, 'g1', '1.0.0', 'H1', 1790000000000);
INSERT INTO names (id, kind, value) VALUES (1, 2, 'g1');
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (1, 1, '[]', NULL, NULL, 1);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES
  (15, 1, -9223090561877999617, '', 1, NULL, 'u', NULL, NULL, 100, 0, NULL, NULL);
-- Bot results (0 pass, 1 fail) of A1, A2, A3 on target 0. Each pair of neighbours in the R-IK9 order compares 3 hashes:
--   N1 0,0,0  N2 0,0,1 | rc 0,1,1  0.1.0 0,1,0  0.1.1 0,0,0  0.1.5 0,0,1  0.2.0 0,1,0
INSERT INTO compat (artifact, nightly, target, source, result, error_digest, time, log_index)
SELECT json_extract(value, '$[0]'), json_extract(value, '$[1]'), 0, 0, json_extract(value, '$[2]'), NULL, 1790000000000, NULL FROM json_each('[
  [1,5578894082049,0],[2,5578894082049,0],[3,5578894082049,0],
  [1,5579162517506,0],[2,5579162517506,0],[3,5579162517506,1],
  [1,576460769483292929,0],[2,576460769483292929,1],[3,576460769483292929,1],
  [1,576460769483293183,0],[2,576460769483293183,1],[3,576460769483293183,0],
  [1,576460769483293695,0],[2,576460769483293695,0],[3,576460769483293695,0],
  [1,576460769483295743,0],[2,576460769483295743,0],[3,576460769483295743,1],
  [1,576460786663162367,0],[2,576460786663162367,1],[3,576460786663162367,0]]');
