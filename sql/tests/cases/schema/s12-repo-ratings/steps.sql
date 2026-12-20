-- A3: two providers of one repository, a count of 0, a 64-bit id (above 2^53).
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (1, 'github', 12, 1767225600000);
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (1, 'gitlab', 7, 1767225600001);
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (2, 'github', 0, 1767225600002);
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (-2711836427192366856, 'github', 4294967295, 1767225600003);
-- A3: one row for each repository and provider.
-- expect-error: UNIQUE constraint failed: repo_ratings.repo, repo_ratings.provider
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (1, 'github', 13, 1767225600004);
-- A3: a count is 0 or more.
-- expect-error: CHECK constraint failed
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (3, 'github', -1, 1);
-- R-IK8: STRICT. A text is not a count.
-- expect-error: cannot store TEXT value in INTEGER column repo_ratings.count
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (3, 'github', 'many', 1);
-- A3: the provider, the count and the time are required.
-- expect-error: NOT NULL constraint failed: repo_ratings.provider
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (3, NULL, 1, 1);
-- expect-error: NOT NULL constraint failed: repo_ratings.count
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (3, 'github', NULL, 1);
-- expect-error: NOT NULL constraint failed: repo_ratings.time
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (3, 'github', 1, NULL);
-- A4: the write of the Worker: an equal count (the time stays), a changed count, a new row. The other provider does not change.
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (2, 'github', 0, 1767225700000) ON CONFLICT (repo, provider) DO UPDATE SET count = excluded.count, time = excluded.time WHERE repo_ratings.count <> excluded.count;
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (1, 'github', 11, 1767225700000) ON CONFLICT (repo, provider) DO UPDATE SET count = excluded.count, time = excluded.time WHERE repo_ratings.count <> excluded.count;
INSERT INTO repo_ratings (repo, provider, count, time) VALUES (4, 'github', 5, 1767225700000) ON CONFLICT (repo, provider) DO UPDATE SET count = excluded.count, time = excluded.time WHERE repo_ratings.count <> excluded.count;
