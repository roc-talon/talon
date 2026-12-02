-- R-AP4 (slice 115b): the hints of one artifact (?1), summed over talon_version. Order: the place of the compiler (R-MX16, R-IK9), the target name.
WITH d0 AS (SELECT nightly, MIN(tag) AS tag, MIN(published_at) AS t FROM toolchains GROUP BY nightly),
d1 AS (SELECT nightly, tag, t, CASE WHEN nightly >> 59 = 14 THEN nightly >> 47 ELSE nightly >> 59 END AS line, CASE WHEN (nightly >> 59) & 1 THEN nightly ELSE nightly >> 28 END AS k FROM d0),
d AS MATERIALIZED (SELECT nightly, tag, ROW_NUMBER() OVER (ORDER BY line, k, t, nightly) + DENSE_RANK() OVER (ORDER BY line) AS ord FROM d1)
SELECT hn.value AS hash, d.tag AS nightly, tn.name AS target, SUM(x.pass_count) AS pass_count, SUM(x.fail_count) AS fail_count, SUM(x.crash_count) AS crash_count
FROM compat_hints x JOIN d ON d.nightly = x.nightly JOIN names hn ON hn.id = x.artifact JOIN targets tn ON tn.target = x.target
WHERE x.artifact = CAST(?1 AS INTEGER)
GROUP BY x.artifact, x.nightly, x.target ORDER BY d.ord, tn.name
