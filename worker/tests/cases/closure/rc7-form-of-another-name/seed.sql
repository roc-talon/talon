-- Made by research/slice-319/gen_w2.py (slice 319). Do not edit by hand.
INSERT INTO names (id, kind, value) VALUES
  (-1184073073951003756, 1, X'7f7415ab0995de8b06ccee13941307f214e26cc49532ff6d73a8ce1d026d4777'),
  (-7672417257555712281, 2, 'github.com/Old/Lib/releases/download/{v}/'),
  (5377884358298970306, 3, 'new/lib'),
  (7451457277125261770, 1, X'41b2afb6b92bc5cc6dc58adfcd23462c5ef996b5197097a6c3fc6d5c8ff9204a'),
  (4347360420616596199, 3, 'old/lib'),
  (1235443787849919600, 1, X'6426cbd5b7164593ebca1b4a20a80b03b79c9149598ef8bded4f86f807747440'),
  (-2973837854817876902, 2, 'github.com/Acme/Json/releases/download/{v}/'),
  (-4825025842431960071, 3, 'acme/json');
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-1184073073951003756, 1, '[]', NULL, NULL, 101);
INSERT INTO log (idx, grp, version, hash, time) VALUES (1, 'github.com/Old/Lib/releases/download/{v}/', '1.0.0', '9aXSioWV4dFU1zoaAzGybkWW366QmA3eC8P1ZZ2qNqpi', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (1, -7672417257555712281, -9223090561877999617, '', -1184073073951003756, 5377884358298970306, 'https://github.com/Old/Lib/releases/download/1.0.0/9aXSioWV4dFU1zoaAzGybkWW366QmA3eC8P1ZZ2qNqpi.tar.zst', '1.0.0', NULL, 1760000000001, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (1, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (7451457277125261770, 1, '[]', NULL, NULL, 102);
INSERT INTO log (idx, grp, version, hash, time) VALUES (2, 'github.com/Old/Lib/releases/download/{v}/', '1.1.0', '5RTXpxLTgUy9pN1az6J9V7oo5hghCDaHgb5s5P8dQBd3', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (2, -7672417257555712281, -9223090557583032321, '', 7451457277125261770, 4347360420616596199, 'https://github.com/Old/Lib/releases/download/1.1.0/5RTXpxLTgUy9pN1az6J9V7oo5hghCDaHgb5s5P8dQBd3.tar.zst', '1.1.0', NULL, 1760000000002, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (2, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (1235443787849919600, 1, '[]', NULL, NULL, 103);
INSERT INTO log (idx, grp, version, hash, time) VALUES (3, 'github.com/Acme/Json/releases/download/{v}/', '1.1.0', '7jx5ih1EDnpMWroXkazV5XgWQTFbkV3PRRBS6pSJ8wRq', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (3, -2973837854817876902, -9223090557583032321, '', 1235443787849919600, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/1.1.0/7jx5ih1EDnpMWroXkazV5XgWQTFbkV3PRRBS6pSJ8wRq.tar.zst', '1.1.0', NULL, 1760000000003, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (3, 3, NULL, 1767000000000);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (5377884358298970306, 500, 900, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (5377884358298970306, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (4347360420616596199, 501, 901, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (4347360420616596199, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-4825025842431960071, 502, 902, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-4825025842431960071, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO log (idx, grp, version, hash, time) VALUES (4, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-01-01-0000001', 'sha256:abababababababababababababababababababababababababababababababab', 1767000000000);
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (5490578817025, 'linux_x86_64', 'nightly-2026-01-01-0000001', 'a', 'abababababababababababababababababababababababababababababababab', 1, 1, 4);
INSERT INTO compat (artifact, nightly, target, source, result, error_digest, time, log_index) VALUES (1235443787849919600, 5490578817025, 0, 0, 0, NULL, 1, NULL);
INSERT INTO compat_hints (artifact, nightly, target, talon_version, pass_count, fail_count, crash_count, first_time, last_time) VALUES (1235443787849919600, 5490578817025, 0, 1, 3, 1, 0, 1, 1);
