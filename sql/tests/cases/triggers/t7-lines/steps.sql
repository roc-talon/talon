-- The sweeps in an order that writes rows on both sides (the previous and the next neighbour). Each id goes as text (R-IK2).
-- 0.2.0
-- params: ["576460786663162367", 0, 15]
INSERT INTO sweeps (nightly, target, upto_log_index, time) VALUES (CAST(?1 AS INTEGER), ?2, ?3, 1790000000000)
ON CONFLICT (nightly, target) DO UPDATE SET upto_log_index = excluded.upto_log_index, time = excluded.time
WHERE excluded.upto_log_index > sweeps.upto_log_index;
-- N2
-- params: ["5579162517506", 0, 15]
INSERT INTO sweeps (nightly, target, upto_log_index, time) VALUES (CAST(?1 AS INTEGER), ?2, ?3, 1790000000000)
ON CONFLICT (nightly, target) DO UPDATE SET upto_log_index = excluded.upto_log_index, time = excluded.time
WHERE excluded.upto_log_index > sweeps.upto_log_index;
-- 0.1.0
-- params: ["576460769483293183", 0, 15]
INSERT INTO sweeps (nightly, target, upto_log_index, time) VALUES (CAST(?1 AS INTEGER), ?2, ?3, 1790000000000)
ON CONFLICT (nightly, target) DO UPDATE SET upto_log_index = excluded.upto_log_index, time = excluded.time
WHERE excluded.upto_log_index > sweeps.upto_log_index;
-- N1
-- params: ["5578894082049", 0, 15]
INSERT INTO sweeps (nightly, target, upto_log_index, time) VALUES (CAST(?1 AS INTEGER), ?2, ?3, 1790000000000)
ON CONFLICT (nightly, target) DO UPDATE SET upto_log_index = excluded.upto_log_index, time = excluded.time
WHERE excluded.upto_log_index > sweeps.upto_log_index;
-- 0.1.5
-- params: ["576460769483295743", 0, 15]
INSERT INTO sweeps (nightly, target, upto_log_index, time) VALUES (CAST(?1 AS INTEGER), ?2, ?3, 1790000000000)
ON CONFLICT (nightly, target) DO UPDATE SET upto_log_index = excluded.upto_log_index, time = excluded.time
WHERE excluded.upto_log_index > sweeps.upto_log_index;
-- 0.1.0-rc1
-- params: ["576460769483292929", 0, 15]
INSERT INTO sweeps (nightly, target, upto_log_index, time) VALUES (CAST(?1 AS INTEGER), ?2, ?3, 1790000000000)
ON CONFLICT (nightly, target) DO UPDATE SET upto_log_index = excluded.upto_log_index, time = excluded.time
WHERE excluded.upto_log_index > sweeps.upto_log_index;
-- 0.1.1
-- params: ["576460769483293695", 0, 15]
INSERT INTO sweeps (nightly, target, upto_log_index, time) VALUES (CAST(?1 AS INTEGER), ?2, ?3, 1790000000000)
ON CONFLICT (nightly, target) DO UPDATE SET upto_log_index = excluded.upto_log_index, time = excluded.time
WHERE excluded.upto_log_index > sweeps.upto_log_index;
