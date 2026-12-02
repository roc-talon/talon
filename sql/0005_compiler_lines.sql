-- Slice 267 (Registry R-IK9, R-MX16, R-SG3; Design Q651, Q657, Q660): the compiler lines. 0002_triggers.sql stays as it is (D1 has it).
-- The line of an id: CASE WHEN id >> 59 = 14 THEN id >> 47 ELSE id >> 59 END. In a line, the order is the key
-- (the id for an odd code, else the date id >> 28), then t, then the id. A transitions row joins 2 adjacent compilers of one line only.

-- R-MX12, R-RE23, R-MX16, R-IK9: as 0002, but the neighbour of the swept compiler is in its own line.
DROP TRIGGER sweeps_transitions_insert;
DROP TRIGGER sweeps_transitions_update;

CREATE TRIGGER sweeps_transitions_insert AFTER INSERT ON sweeps
BEGIN
  INSERT INTO transitions (nightly, target, previous, compared, changed)
  SELECT NEW.nightly, NEW.target, p.nightly,
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = NEW.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = p.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1)),
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = NEW.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = p.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1) AND a.result <> b.result)
  FROM (
    SELECT (SELECT x.nightly FROM (SELECT nightly, MIN(published_at) AS t FROM toolchains GROUP BY nightly) x
      WHERE (CASE WHEN x.nightly >> 59 = 14 THEN x.nightly >> 47 ELSE x.nightly >> 59 END) = (CASE WHEN NEW.nightly >> 59 = 14 THEN NEW.nightly >> 47 ELSE NEW.nightly >> 59 END)
        AND (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END, x.t, x.nightly) < (CASE WHEN (NEW.nightly >> 59) & 1 THEN NEW.nightly ELSE NEW.nightly >> 28 END, (SELECT MIN(published_at) FROM toolchains WHERE nightly = NEW.nightly), NEW.nightly)
      ORDER BY (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END) DESC, x.t DESC, x.nightly DESC LIMIT 1) AS nightly
    WHERE EXISTS (SELECT 1 FROM toolchains WHERE nightly = NEW.nightly)) p
  WHERE p.nightly IS NOT NULL AND EXISTS (SELECT 1 FROM sweeps s WHERE s.nightly = p.nightly AND s.target = NEW.target)
  ON CONFLICT (nightly, target) DO UPDATE SET
    previous = excluded.previous, compared = excluded.compared, changed = excluded.changed;
  INSERT INTO transitions (nightly, target, previous, compared, changed)
  SELECT q.nightly, NEW.target, NEW.nightly,
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = q.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = NEW.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1)),
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = q.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = NEW.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1) AND a.result <> b.result)
  FROM (
    SELECT (SELECT x.nightly FROM (SELECT nightly, MIN(published_at) AS t FROM toolchains GROUP BY nightly) x
      WHERE (CASE WHEN x.nightly >> 59 = 14 THEN x.nightly >> 47 ELSE x.nightly >> 59 END) = (CASE WHEN NEW.nightly >> 59 = 14 THEN NEW.nightly >> 47 ELSE NEW.nightly >> 59 END)
        AND (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END, x.t, x.nightly) > (CASE WHEN (NEW.nightly >> 59) & 1 THEN NEW.nightly ELSE NEW.nightly >> 28 END, (SELECT MIN(published_at) FROM toolchains WHERE nightly = NEW.nightly), NEW.nightly)
      ORDER BY (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END), x.t, x.nightly LIMIT 1) AS nightly
    WHERE EXISTS (SELECT 1 FROM toolchains WHERE nightly = NEW.nightly)) q
  WHERE q.nightly IS NOT NULL AND EXISTS (SELECT 1 FROM sweeps s WHERE s.nightly = q.nightly AND s.target = NEW.target)
  ON CONFLICT (nightly, target) DO UPDATE SET
    previous = excluded.previous, compared = excluded.compared, changed = excluded.changed;
END;

CREATE TRIGGER sweeps_transitions_update AFTER UPDATE ON sweeps
BEGIN
  INSERT INTO transitions (nightly, target, previous, compared, changed)
  SELECT NEW.nightly, NEW.target, p.nightly,
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = NEW.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = p.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1)),
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = NEW.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = p.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1) AND a.result <> b.result)
  FROM (
    SELECT (SELECT x.nightly FROM (SELECT nightly, MIN(published_at) AS t FROM toolchains GROUP BY nightly) x
      WHERE (CASE WHEN x.nightly >> 59 = 14 THEN x.nightly >> 47 ELSE x.nightly >> 59 END) = (CASE WHEN NEW.nightly >> 59 = 14 THEN NEW.nightly >> 47 ELSE NEW.nightly >> 59 END)
        AND (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END, x.t, x.nightly) < (CASE WHEN (NEW.nightly >> 59) & 1 THEN NEW.nightly ELSE NEW.nightly >> 28 END, (SELECT MIN(published_at) FROM toolchains WHERE nightly = NEW.nightly), NEW.nightly)
      ORDER BY (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END) DESC, x.t DESC, x.nightly DESC LIMIT 1) AS nightly
    WHERE EXISTS (SELECT 1 FROM toolchains WHERE nightly = NEW.nightly)) p
  WHERE p.nightly IS NOT NULL AND EXISTS (SELECT 1 FROM sweeps s WHERE s.nightly = p.nightly AND s.target = NEW.target)
  ON CONFLICT (nightly, target) DO UPDATE SET
    previous = excluded.previous, compared = excluded.compared, changed = excluded.changed;
  INSERT INTO transitions (nightly, target, previous, compared, changed)
  SELECT q.nightly, NEW.target, NEW.nightly,
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = q.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = NEW.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1)),
    (SELECT COUNT(*) FROM compat a JOIN compat b
       ON b.artifact = a.artifact AND b.nightly = q.nightly AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1)
     WHERE a.nightly = NEW.nightly AND a.target = NEW.target AND a.source = 0 AND a.result IN (0, 1) AND a.result <> b.result)
  FROM (
    SELECT (SELECT x.nightly FROM (SELECT nightly, MIN(published_at) AS t FROM toolchains GROUP BY nightly) x
      WHERE (CASE WHEN x.nightly >> 59 = 14 THEN x.nightly >> 47 ELSE x.nightly >> 59 END) = (CASE WHEN NEW.nightly >> 59 = 14 THEN NEW.nightly >> 47 ELSE NEW.nightly >> 59 END)
        AND (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END, x.t, x.nightly) > (CASE WHEN (NEW.nightly >> 59) & 1 THEN NEW.nightly ELSE NEW.nightly >> 28 END, (SELECT MIN(published_at) FROM toolchains WHERE nightly = NEW.nightly), NEW.nightly)
      ORDER BY (CASE WHEN (x.nightly >> 59) & 1 THEN x.nightly ELSE x.nightly >> 28 END), x.t, x.nightly LIMIT 1) AS nightly
    WHERE EXISTS (SELECT 1 FROM toolchains WHERE nightly = NEW.nightly)) q
  WHERE q.nightly IS NOT NULL AND EXISTS (SELECT 1 FROM sweeps s WHERE s.nightly = q.nightly AND s.target = NEW.target)
  ON CONFLICT (nightly, target) DO UPDATE SET
    previous = excluded.previous, compared = excluded.compared, changed = excluded.changed;
END;

-- R-SG3, R-IK9 (Q267-T3, Q267-T5): the group of a compiler leaf. A release id (odd code, not a twin) has roc-lang/roc:<target>.
-- A nightly id and each twin id (codes 2 and 3) have roc-lang/nightlies:<target>.
DROP TRIGGER toolchains_leaf_check;

CREATE TRIGGER toolchains_leaf_check AFTER INSERT ON toolchains
BEGIN
  SELECT RAISE(ABORT, 'leaf-missing') WHERE NOT EXISTS (
    SELECT 1 FROM log
    WHERE idx = NEW.log_index
      AND grp = CASE WHEN (NEW.nightly >> 59) IN (2, 3) THEN 'roc-lang/nightlies:' WHEN (NEW.nightly >> 59) & 1 THEN 'roc-lang/roc:' ELSE 'roc-lang/nightlies:' END || NEW.target
      AND version = NEW.tag AND hash = 'sha256:' || NEW.sha256);
END;
