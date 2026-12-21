INSERT INTO names (id, kind, value) VALUES (261373930947811203, 3, 'acme/lib');
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (261373930947811203, 500, 50, 0, NULL, 1767000000000, 1767000000000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed, repo_etag) VALUES (261373930947811203, NULL, NULL, 1767225420000, 0, 0, NULL);
INSERT INTO names (id, kind, value) VALUES (-2711836427192366856, 3, 'acme/two');
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-2711836427192366856, 600, 60, 0, NULL, 1767000000000, 1767000000000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed, repo_etag) VALUES (-2711836427192366856, NULL, NULL, 1767225420000, 0, 0, NULL);
INSERT INTO repo_about (repo, description, tags, license, time, homepage) VALUES (261373930947811203, 'same', '["sql"]', 'MIT', 1767000000000, 'https://acme.github.io/lib/');
INSERT INTO repo_about (repo, description, tags, license, time, homepage) VALUES (-2711836427192366856, 'same', '["sql"]', 'MIT', 1767000000000, NULL);
