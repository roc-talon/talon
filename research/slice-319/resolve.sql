WITH g0 AS (SELECT CAST(json_extract(g.value, '$.form') AS INTEGER) AS form, CAST(json_extract(g.value, '$.lo') AS INTEGER) AS lo,
    CAST(json_extract(g.value, '$.hi') AS INTEGER) AS hi, json_extract(g.value, '$.repo') AS repo, json_extract(g.value, '$.head') AS head,
    json_extract(g.value, '$.tail') AS tail FROM json_each(?1) g),
miss AS MATERIALIZED (SELECT DISTINCT form, repo, head, tail FROM g0 WHERE repo IS NOT NULL AND NOT EXISTS (SELECT 1 FROM releases x WHERE x.form = g0.form)
    AND EXISTS (SELECT 1 FROM names n WHERE n.id = g0.repo)),
rf AS MATERIALIZED (SELECT r.repo, r.form, MIN(r.log_index) AS first FROM (SELECT 1 FROM miss LIMIT 1) CROSS JOIN releases r
    WHERE r.repo IN (SELECT repo FROM miss) GROUP BY r.repo, r.form),
sp AS MATERIALIZED (SELECT m.form AS asked, rf.form AS form, MIN(rf.first) AS first FROM miss m JOIN rf ON rf.repo = m.repo JOIN names n ON n.id = rf.form
    WHERE substr(n.value, -length(m.tail)) = m.tail AND lower(substr(n.value, 1, length(n.value) - length(m.tail))) = m.head GROUP BY m.form)
SELECT asked, form FROM sp
