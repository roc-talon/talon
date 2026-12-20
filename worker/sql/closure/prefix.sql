-- The closure query (Registry R-AP16 to R-AP18, slice 110): the CTEs of the 12 statements. Each statement is this text, a newline, and its file.
-- ?1 the groups [{form, lo, hi}], a github.com group also with {repo, head, tail} (slice 319), ?2 the artifact ids, ?3 the windows [{from, to}]: compiler ids or null (slice 283, Design Q667, docs/slices/283-compilers-windows.md).
-- g0: the groups of ?1. miss: those with a repo, no release of the form, and a name of the repo. rf: the forms of these repositories with their oldest release;
-- the CROSS JOIN makes the scan of releases only when miss has a row. sp: for each form of miss, the oldest form that is equal without ASCII letter case in head (lower() changes only
-- ASCII letters), and by exact text in tail (Design Q726, docs/slices/319-closure-spelling.md). MIN(rf.first) also selects the row of the bare column rf.form.
-- grp: g0, and the forms of sp with the lo and the hi of the ask. hx: the ids of ?2 with their 0-based index. cl: the closure (R-RE19), UNION so that a cycle ends. art: the ids of cl with an artifacts row.
-- d1: the line and the key of each compiler (R-IK9). d: the compilers in the order of R-MX16 (the line, the key, t, the id): ord is global with a gap
-- between lines, prev is in the line (R-IK9, R-AP83). ep: the epoch number of each compiler on each target (R-MX12).
-- wj: the windows of ?3, wk is the index. w: the places of the ends of each window (R-AP60, R-AP61), a missing end is the end of the domain.
-- e0: each window made larger to the ends of each epoch that it touches (one row for each target and window). e1, e2: the gaps and islands of e0.
-- e: the parts of e0 that overlap or touch are joined, so e has disjoint parts (Q283-2, Q283-9); a part never touches across a line (the gap in ord). r: the compat rows in e.
WITH RECURSIVE
g0 AS (SELECT CAST(json_extract(g.value, '$.form') AS INTEGER) AS form, CAST(json_extract(g.value, '$.lo') AS INTEGER) AS lo,
    CAST(json_extract(g.value, '$.hi') AS INTEGER) AS hi, json_extract(g.value, '$.repo') AS repo, json_extract(g.value, '$.head') AS head,
    json_extract(g.value, '$.tail') AS tail FROM json_each(?1) g),
miss AS MATERIALIZED (SELECT DISTINCT form, repo, head, tail FROM g0 WHERE repo IS NOT NULL AND NOT EXISTS (SELECT 1 FROM releases x WHERE x.form = g0.form)
    AND EXISTS (SELECT 1 FROM names n WHERE n.id = g0.repo)),
rf AS MATERIALIZED (SELECT r.repo, r.form, MIN(r.log_index) AS first FROM (SELECT 1 FROM miss LIMIT 1) CROSS JOIN releases r
    WHERE r.repo IN (SELECT repo FROM miss) GROUP BY r.repo, r.form),
sp AS MATERIALIZED (SELECT m.form AS asked, rf.form AS form, MIN(rf.first) AS first FROM miss m JOIN rf ON rf.repo = m.repo JOIN names n ON n.id = rf.form
    WHERE lower(substr(n.value, 1, length(m.head))) = m.head AND substr(n.value, length(m.head) + 1) = m.tail GROUP BY m.form),
grp AS (SELECT form, lo, hi FROM g0 UNION ALL SELECT sp.form, g0.lo, g0.hi FROM sp JOIN g0 ON g0.form = sp.asked),
hx AS (SELECT CAST(h.key AS INTEGER) AS idx, h.value AS id FROM json_each(?2) h),
cl(id) AS (SELECT r.artifact FROM releases r JOIN grp g ON r.form = g.form AND r.version BETWEEN g.lo AND g.hi
    UNION SELECT id FROM hx
    UNION SELECT dp.dep FROM deps dp JOIN cl ON dp.artifact = cl.id),
art AS (SELECT a.* FROM artifacts a WHERE a.artifact IN (SELECT id FROM cl)),
d0 AS (SELECT nightly, MIN(tag) AS tag, MIN(published_at) AS t FROM toolchains GROUP BY nightly),
d1 AS (SELECT nightly, tag, t, CASE WHEN nightly >> 59 = 14 THEN nightly >> 47 ELSE nightly >> 59 END AS line, CASE WHEN (nightly >> 59) & 1 THEN nightly ELSE nightly >> 28 END AS k FROM d0),
d AS MATERIALIZED (SELECT nightly, tag, line, ROW_NUMBER() OVER (ORDER BY line, k, t, nightly) + DENSE_RANK() OVER (ORDER BY line) AS ord,
    LAG(nightly) OVER (PARTITION BY line ORDER BY k, t, nightly) AS prev FROM d1),
tg AS (SELECT DISTINCT target FROM compat WHERE artifact IN (SELECT artifact FROM art)),
ep AS MATERIALIZED (SELECT t.target, d.nightly, d.ord, SUM(CASE WHEN EXISTS (SELECT 1 FROM transitions x
    WHERE x.nightly = d.nightly AND x.target = t.target AND x.previous = d.prev AND x.changed = 0) THEN 0 ELSE 1 END)
    OVER (PARTITION BY t.target ORDER BY d.ord) AS epoch FROM d, tg t),
wj AS (SELECT CAST(x.key AS INTEGER) AS wk, CAST(json_extract(x.value, '$.from') AS INTEGER) AS f, CAST(json_extract(x.value, '$.to') AS INTEGER) AS t
    FROM json_each(?3) x),
w AS (SELECT wj.wk, COALESCE((SELECT ord FROM d WHERE nightly = wj.f), 1) AS lo,
    COALESCE((SELECT ord FROM d WHERE nightly = wj.t), (SELECT MAX(ord) FROM d)) AS hi FROM wj),
e0 AS (SELECT ep.target, MIN(ep.ord) AS lo, MAX(ep.ord) AS hi
    FROM ep JOIN (SELECT ep.target, w.wk, MIN(ep.epoch) AS e0, MAX(ep.epoch) AS e1 FROM ep JOIN w ON ep.ord BETWEEN w.lo AND w.hi GROUP BY ep.target, w.wk) z
    ON z.target = ep.target WHERE ep.epoch BETWEEN z.e0 AND z.e1 GROUP BY ep.target, z.wk),
e1 AS (SELECT target, lo, hi, CASE WHEN lo <= MAX(hi) OVER (PARTITION BY target ORDER BY lo, hi ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) + 1
    THEN 0 ELSE 1 END AS brk FROM e0),
e2 AS (SELECT target, lo, hi, SUM(brk) OVER (PARTITION BY target ORDER BY lo, hi ROWS UNBOUNDED PRECEDING) AS g FROM e1),
e AS (SELECT target, MIN(lo) AS lo, MAX(hi) AS hi FROM e2 GROUP BY target, g),
r AS (SELECT c.artifact, c.target, c.source, c.result, c.error_digest, d.ord FROM compat c JOIN d ON d.nightly = c.nightly
    JOIN e ON e.target = c.target AND d.ord BETWEEN e.lo AND e.hi WHERE c.artifact IN (SELECT artifact FROM art)),
rel AS (SELECT * FROM releases WHERE artifact IN (SELECT artifact FROM art))
