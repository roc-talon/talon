-- P1: a row with all 4 texts, a row with the tags only (NULL for the others), a row with a 64-bit id (above 2^53).
INSERT INTO artifact_about (artifact, description, tags, license, docs) VALUES (1, 'Typed SQL query builder', '["sql","query-builder"]', 'UPL-1.0', 'https://karakatiza666.github.io/roc-reify-squealbee/');
INSERT INTO artifact_about (artifact, description, tags, license, docs) VALUES (2, NULL, '["a"]', NULL, NULL);
INSERT INTO artifact_about (artifact, description, tags, license, docs) VALUES (-2711836427192366856, 'big id', '[]', 'MIT', NULL);
-- P1, R-IK2: one row for each artifact.
-- expect-error: UNIQUE constraint failed: artifact_about.artifact
INSERT INTO artifact_about (artifact, description, tags, license, docs) VALUES (1, 'again', '[]', NULL, NULL);
-- R-IK8: STRICT. A text for the integer key is an error.
-- expect-error: datatype mismatch
INSERT INTO artifact_about (artifact, description, tags, license, docs) VALUES ('x', NULL, '[]', NULL, NULL);
-- P1: tags is required (`[]` is the form of no tag).
-- expect-error: NOT NULL constraint failed: artifact_about.tags
INSERT INTO artifact_about (artifact, description, tags, license, docs) VALUES (3, NULL, NULL, NULL, NULL);
-- P14: the write of the Worker. A second write for the same artifact is no change (the first row stays).
INSERT INTO artifact_about (artifact, description, tags, license, docs) SELECT 1, 'other text', '["x"]', 'GPL', NULL WHERE NOT EXISTS (SELECT 1 FROM artifact_about WHERE artifact = 1);
INSERT INTO artifact_about (artifact, description, tags, license, docs) SELECT 4, 'new', '["n"]', NULL, 'https://a.org' WHERE NOT EXISTS (SELECT 1 FROM artifact_about WHERE artifact = 4);
