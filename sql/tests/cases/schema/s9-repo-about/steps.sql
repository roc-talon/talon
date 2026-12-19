-- G1: a row with all texts, a row with no description and no licence (NULL), a row with a 64-bit id (above 2^53).
INSERT INTO repo_about (repo, description, tags, license, time) VALUES (1, 'A SQL toolkit', '["sql","database"]', 'MIT', 1767225600000);
INSERT INTO repo_about (repo, description, tags, license, time) VALUES (2, NULL, '[]', NULL, 1767225600001);
INSERT INTO repo_about (repo, description, tags, license, time) VALUES (-2711836427192366856, 'big id', '["a"]', 'Apache-2.0', 1767225600002);
-- G1, R-IK2: one row for each id.
-- expect-error: UNIQUE constraint failed: repo_about.repo
INSERT INTO repo_about (repo, description, tags, license, time) VALUES (1, 'again', '[]', NULL, 1767225600003);
-- G1, R-IK8: STRICT. A text for the time is an error.
-- expect-error: cannot store TEXT value in INTEGER column repo_about.time
INSERT INTO repo_about (repo, description, tags, license, time) VALUES (3, NULL, '[]', NULL, 'now');
-- G1: tags is required (`[]` is the form of no tag), and so is the time.
-- expect-error: NOT NULL constraint failed: repo_about.tags
INSERT INTO repo_about (repo, description, tags, license, time) VALUES (3, NULL, NULL, NULL, 1);
-- expect-error: NOT NULL constraint failed: repo_about.time
INSERT INTO repo_about (repo, description, tags, license, time) VALUES (3, NULL, '[]', NULL, NULL);
-- G6: a change is an UPDATE of the same row; the delete of G7 is a DELETE by repo.
UPDATE repo_about SET description = 'A SQL toolkit for Roc', time = 1767225700000 WHERE repo = 1;
DELETE FROM repo_about WHERE repo = 2;
