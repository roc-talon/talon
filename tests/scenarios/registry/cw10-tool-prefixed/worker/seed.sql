-- Made by worker/tests/tools/mk-l3w-seed.mjs (slice 224). Do not edit by hand: change the spec and make it again.
INSERT INTO names (id, kind, value) VALUES
  (-899385849186371589, 1, X'abdc48aed17e018da3d1a8537c1e7909431e03330f336e90e3651fb24d8d2b71'),
  (-3820043714939828336, 2, 'github.com/acme/qux/releases/download/{v}/'),
  (-2149644802594350734, 3, 'acme/qux'),
  (7968779381163676878, 1, X'db559df4d0e7104d137643988e82b8fb84b02083c197946ee5beab5310c4139c'),
  (-6902507679637126803, 2, 'github.com/acme/qux/releases/download/{v}/engine-');
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-899385849186371589, 2, '[]', NULL, NULL, 1000);
INSERT INTO log (idx, grp, version, hash, time) VALUES (1, 'github.com/acme/qux/releases/download/{v}/', '1.1.0', 'CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA', 1792062000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (1, -3820043714939828336, -9223090557583032321, '', -899385849186371589, -2149644802594350734, 'https://github.com/acme/qux/releases/download/1.1.0/CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA.tar.zst', '1.1.0', NULL, 1788264000000, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (1, 3, NULL, 1792062000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (7968779381163676878, 0, '[]', NULL, NULL, 1000);
INSERT INTO log (idx, grp, version, hash, time) VALUES (2, 'github.com/acme/qux/releases/download/{v}/engine-', '1.1.0', 'FmC1Lxgigk5cTAemXQfaApV6KUAW4bziBt3v3JMaMVMu', 1792062000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (2, -6902507679637126803, -9223090557583032321, '', 7968779381163676878, -2149644802594350734, 'https://github.com/acme/qux/releases/download/1.1.0/engine-FmC1Lxgigk5cTAemXQfaApV6KUAW4bziBt3v3JMaMVMu.tar.zst', '1.1.0', NULL, 1788264000000, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (2, 3, NULL, 1792062000000);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-2149644802594350734, 1, 9001, 0, NULL, 1792062000000, 1792062000000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-2149644802594350734, NULL, 1792062000000, 1792065600000, 0, 0);
