-- Made by worker/tests/tools/mk-l3w-seed.mjs (slice 224). Do not edit by hand: change the spec and make it again.
INSERT INTO names (id, kind, value) VALUES
  (925780742037623613, 1, X'4db4bb55a79b063713c0db6dc1c94449ab5ebfcc1f645be163e1e2e1f281542f'),
  (4721356375230720841, 2, 'github.com/acme/pfx/releases/download/{v}/'),
  (-7458353753673059558, 3, 'acme/pfx'),
  (-2787512950907822140, 1, X'369befbdb4131bb3b399fa7b648dfb2eb18beede097d9c1ae41d2355b5057dba'),
  (-2973837854817876902, 2, 'github.com/Acme/Json/releases/download/{v}/'),
  (-4825025842431960071, 3, 'acme/json'),
  (6865158908634077841, 1, X'7bdead319b7400fac4fd366fbd96dd1e950654d9e5de4ab9436b986267adf26a'),
  (-2349678476273464142, 1, X'6697d2936eae66b21157c0492fe30e8a4f6ada5fa57206a695bdea58cc73c20f'),
  (1380288254213736979, 2, 'github.com/Evil/Json/releases/download/{v}/'),
  (-5521617285247006968, 3, 'evil/json');
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (925780742037623613, 2, '[]', NULL, NULL, 1000);
INSERT INTO log (idx, grp, version, hash, time) VALUES (1, 'github.com/acme/pfx/releases/download/{v}/', '0.1.0', '6ELEWECd4np7xs4pF1M2Acyy9ZXcKsJN36LKrNFDuoBL', 1793530800000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (1, 4721356375230720841, -9223372032559742977, '', 925780742037623613, -7458353753673059558, 'https://github.com/acme/pfx/releases/download/0.1.0/6ELEWECd4np7xs4pF1M2Acyy9ZXcKsJN36LKrNFDuoBL.tar.zst', '0.1.0', NULL, 1782907200000, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (1, 3, NULL, 1793530800000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-2787512950907822140, 1, '["Json"]', NULL, NULL, 1000);
INSERT INTO log (idx, grp, version, hash, time) VALUES (2, 'github.com/Acme/Json/releases/download/{v}/', '2.1.0', '4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq', 1793530800000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (2, -2973837854817876902, -9222809082606321665, '', -2787512950907822140, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/2.1.0/4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq.tar.zst', '2.1.0', NULL, 1782993600000, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (2, 3, NULL, 1793530800000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (6865158908634077841, 1, '["Json"]', NULL, NULL, 1000);
INSERT INTO log (idx, grp, version, hash, time) VALUES (3, 'github.com/Acme/Json/releases/download/{v}/', '2.1.1', '9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17', 1793530800000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (3, -2973837854817876902, -9222809082606256129, '', 6865158908634077841, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/2.1.1/9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17.tar.zst', '2.1.1', NULL, 1783080000000, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (3, 3, NULL, 1793530800000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-2349678476273464142, 1, '["Json"]', NULL, NULL, 1000);
INSERT INTO log (idx, grp, version, hash, time) VALUES (4, 'github.com/Evil/Json/releases/download/{v}/', '9.0.0', '7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y', 1793530800000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (4, 1380288254213736979, -9220838762064314369, '', -2349678476273464142, -5521617285247006968, 'https://github.com/Evil/Json/releases/download/9.0.0/7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y.tar.zst', '9.0.0', NULL, 1783166400000, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (4, 3, NULL, 1793530800000);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-7458353753673059558, 2, 9001, 0, NULL, 1793530800000, 1793530800000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-7458353753673059558, NULL, 1793530800000, 1793534400000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-4825025842431960071, 1, 9001, 0, NULL, 1793530800000, 1793530800000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-4825025842431960071, NULL, 1793530800000, 1793534400000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-5521617285247006968, 4, 9009, 0, NULL, 1793530800000, 1793530800000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-5521617285247006968, NULL, 1793530800000, 1793534400000, 0, 0);
-- The yank of Acme/Json 2.1.0 (log index 2), as the yank route writes it: the flag of the release and the row with the reason (R-YK7). The seed tool has no member for a yank.
UPDATE releases SET yanked = 1 WHERE log_index = 2;
INSERT INTO yanks (release, seq, action, by, claims, reason, time) VALUES (2, 1, 0, 1, NULL, 'parse bug', 1793530800000);
