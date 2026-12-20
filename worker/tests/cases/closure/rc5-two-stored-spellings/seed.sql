-- Made by research/slice-319/gen_w2.py (slice 319). Do not edit by hand.
INSERT INTO names (id, kind, value) VALUES
  (-1134194697161025938, 1, X'b63d5dd51fb69a288cdf80609adf15c4de7ea41e07e5404d6219dcdc11912d93'),
  (-2973837854817876902, 2, 'github.com/Acme/Json/releases/download/{v}/'),
  (-4825025842431960071, 3, 'acme/json'),
  (1235443787849919600, 1, X'6426cbd5b7164593ebca1b4a20a80b03b79c9149598ef8bded4f86f807747440'),
  (-3263746634366333430, 1, X'2b58cbe9a9a81d7b14b08b5bd5130e8192ea1c7ffbda453a5f52e3e4ee2bd563'),
  (1638537009529810301, 1, X'1c2c2a14f8f8b49ab3f31085491cc6fa66a7626622e4a6044496d584db4327af'),
  (-3449731223208966168, 2, 'github.com/Acme/Json/releases/download/v{v}/'),
  (-58171069121170287, 1, X'6ae7ea8eace2155b2e6fa53b8d39faddc586b5298b936ccd6c315a4094986b5b'),
  (7299493540936133609, 2, 'github.com/Acme/Json/releases/download/{v}/Engine-'),
  (-2842829334177243018, 1, X'3b6c0718858fab72e5d7d2b8c4531912443b9f59b100099bdfe561cd9849af5c'),
  (1198535048006862334, 2, 'github.com/Acme/Json/releases/download/{v}/json-'),
  (-2767972263894748115, 1, X'4f48c6c666852229fcd8cc4422ed75db4cc1387cb2151e97d148507082e4e41f'),
  (1380288254213736979, 2, 'github.com/Evil/Json/releases/download/{v}/'),
  (-5521617285247006968, 3, 'evil/json'),
  (983805897429172623, 1, X'7775ded789ee9769302b70f7edad9ff06fd60c406dea763d75dc17a53097a39f'),
  (-2832570837968069150, 2, 'github.com/Acme/Jsonx/releases/download/{v}/'),
  (1356254512546875642, 3, 'acme/jsonx'),
  (-254021542951363871, 1, X'810279780d0a851bbe608a8d20c6f6c4b14d7357d9baf4eb7c064ce0d26097d4'),
  (2279757252043878584, 2, 'github.com/old/lib/releases/download/{v}/'),
  (4347360420616596199, 3, 'old/lib'),
  (-2381221000541146043, 1, X'8d41d555fa527974dd09e486da00a8f0f17a51f90c0aff0e85a81330e8460558'),
  (2361021406092508777, 2, 'github.com/Two/Dup/releases/download/{v}/'),
  (-825001363109048095, 3, 'two/dup'),
  (-2200802423711393140, 1, X'c23d6e70339aafb32a6cb88119f91fa591b824d03b8af13c3f7fd405e958f8ac'),
  (-9155944833324761573, 2, 'github.com/two/dup/releases/download/{v}/'),
  (-2947934448632420630, 1, X'8aa7fab27dcacf88f95231a1b22f97d26a9761f1c017d5f880eaba06d366f479'),
  (7616023648832401560, 1, X'74611c1d6455b534323a21f8133a6f43dc3a8188e7b946f96dcc28dde932fcb2'),
  (-4075819315441366798, 2, 'github.com/Deep/Json/releases/download/x/releases/download/{v}/'),
  (4102346609539111704, 3, 'deep/json'),
  (6663557470388373712, 1, X'4ca5c7e415d13fee35010a41755862ef78144eaa63244edba0dc67d39fa06643'),
  (3083823493877848101, 2, 'example.com/Acme/Json/releases/download/{v}/');
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-1134194697161025938, 1, '[]', NULL, NULL, 101);
INSERT INTO log (idx, grp, version, hash, time) VALUES (1, 'github.com/Acme/Json/releases/download/{v}/', '1.0.0', 'DGPUV5snZ6XXcSqXPQ1NCpFPAFkuXdbDhLTNjLNUhspN', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (1, -2973837854817876902, -9223090561877999617, '', -1134194697161025938, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/1.0.0/DGPUV5snZ6XXcSqXPQ1NCpFPAFkuXdbDhLTNjLNUhspN.tar.zst', '1.0.0', NULL, 1760000000001, 1, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (1, 3, NULL, 1767000000000);
INSERT INTO yanks (release, seq, action, by, claims, reason, time) VALUES (1, 1, 0, 1, NULL, 'parse bug', 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (1235443787849919600, 1, '[]', NULL, NULL, 102);
INSERT INTO log (idx, grp, version, hash, time) VALUES (2, 'github.com/Acme/Json/releases/download/{v}/', '1.1.0', '7jx5ih1EDnpMWroXkazV5XgWQTFbkV3PRRBS6pSJ8wRq', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (2, -2973837854817876902, -9223090557583032321, '', 1235443787849919600, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/1.1.0/7jx5ih1EDnpMWroXkazV5XgWQTFbkV3PRRBS6pSJ8wRq.tar.zst', '1.1.0', NULL, 1760000000002, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (2, 3, NULL, 1767000000000);
INSERT INTO deps (artifact, alias, dep, form, version, version_text, url, platform) VALUES (1235443787849919600, 'lib', -254021542951363871, 2279757252043878584, -9223090561877999617, '', 'https://github.com/old/lib/releases/download/1.0.0/9gbnKqRLUAT6kvqY1GhyHDkK68WFhkAMbVhVV5fBKAZZ.tar.zst', 0);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-3263746634366333430, 1, '[]', NULL, NULL, 103);
INSERT INTO log (idx, grp, version, hash, time) VALUES (3, 'github.com/Acme/Json/releases/download/{v}/', '2.0.0', '3vD4fJGDgjSXH9HRZFSqWhLcHsa4vY7c3bchFYJwkEAE', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (3, -2973837854817876902, -9222809086901288961, '', -3263746634366333430, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/2.0.0/3vD4fJGDgjSXH9HRZFSqWhLcHsa4vY7c3bchFYJwkEAE.tar.zst', '2.0.0', NULL, 1760000000003, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (3, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (1638537009529810301, 1, '[]', NULL, NULL, 104);
INSERT INTO log (idx, grp, version, hash, time) VALUES (4, 'github.com/Acme/Json/releases/download/v{v}/', '1.5.0', '2tyUY2gjbgZ6VKNBb2XpRsrqALbH9jMdiKz3qPPne33U', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (4, -3449731223208966168, -9223090540403163137, '', 1638537009529810301, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/v1.5.0/2tyUY2gjbgZ6VKNBb2XpRsrqALbH9jMdiKz3qPPne33U.tar.zst', 'v1.5.0', NULL, 1760000000004, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (4, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-58171069121170287, 1, '[]', NULL, NULL, 105);
INSERT INTO log (idx, grp, version, hash, time) VALUES (5, 'github.com/Acme/Json/releases/download/{v}/Engine-', '1.6.0', '8CKKnU6TbjHxgyntp5AGaerzLn7FrGdmwQPfx4N4EPWS', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (5, 7299493540936133609, -9223090536108195841, '', -58171069121170287, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/1.6.0/Engine-8CKKnU6TbjHxgyntp5AGaerzLn7FrGdmwQPfx4N4EPWS.tar.zst', '1.6.0', NULL, 1760000000005, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (5, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-2842829334177243018, 0, '[]', NULL, NULL, 106);
INSERT INTO log (idx, grp, version, hash, time) VALUES (6, 'github.com/Acme/Json/releases/download/{v}/json-', '1.7.0', '4zxbUfHYD2nBJ2rwCGSNrCLxKRndJs17ub4ptysM9Rjy', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (6, 1198535048006862334, -9223090531813228545, '', -2842829334177243018, -4825025842431960071, 'https://github.com/Acme/Json/releases/download/1.7.0/4zxbUfHYD2nBJ2rwCGSNrCLxKRndJs17ub4ptysM9Rjy.tar.zst', '1.7.0', NULL, 1760000000006, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (6, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-2767972263894748115, 1, '[]', NULL, NULL, 107);
INSERT INTO log (idx, grp, version, hash, time) VALUES (7, 'github.com/Evil/Json/releases/download/{v}/', '9.0.0', '6LVaBCbNjYXvHfgW9C8Nz4SPhj5qPoL5SeLwVmfdPYdk', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (7, 1380288254213736979, -9220838762064314369, '', -2767972263894748115, -5521617285247006968, 'https://github.com/Evil/Json/releases/download/9.0.0/6LVaBCbNjYXvHfgW9C8Nz4SPhj5qPoL5SeLwVmfdPYdk.tar.zst', '9.0.0', NULL, 1760000000007, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (7, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (983805897429172623, 1, '[]', NULL, NULL, 108);
INSERT INTO log (idx, grp, version, hash, time) VALUES (8, 'github.com/Acme/Jsonx/releases/download/{v}/', '9.1.0', '93Km9wwk4kNzXcrZSt9uAF6GLwBJxRty8BBVMimzscjG', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (8, -2832570837968069150, -9220838757769347073, '', 983805897429172623, 1356254512546875642, 'https://github.com/Acme/Jsonx/releases/download/9.1.0/93Km9wwk4kNzXcrZSt9uAF6GLwBJxRty8BBVMimzscjG.tar.zst', '9.1.0', NULL, 1760000000008, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (8, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-254021542951363871, 1, '[]', NULL, NULL, 109);
INSERT INTO log (idx, grp, version, hash, time) VALUES (9, 'github.com/old/lib/releases/download/{v}/', '1.0.0', '9gbnKqRLUAT6kvqY1GhyHDkK68WFhkAMbVhVV5fBKAZZ', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (9, 2279757252043878584, -9223090561877999617, '', -254021542951363871, 4347360420616596199, 'https://github.com/old/lib/releases/download/1.0.0/9gbnKqRLUAT6kvqY1GhyHDkK68WFhkAMbVhVV5fBKAZZ.tar.zst', '1.0.0', NULL, 1760000000009, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (9, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-2381221000541146043, 1, '[]', NULL, NULL, 110);
INSERT INTO log (idx, grp, version, hash, time) VALUES (10, 'github.com/Two/Dup/releases/download/{v}/', '1.0.0', 'AWQi7A6dWqayVxbFFpgB5Brbyb2BkkTyzoU4NjjNiC95', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (10, 2361021406092508777, -9223090561877999617, '', -2381221000541146043, -825001363109048095, 'https://github.com/Two/Dup/releases/download/1.0.0/AWQi7A6dWqayVxbFFpgB5Brbyb2BkkTyzoU4NjjNiC95.tar.zst', '1.0.0', NULL, 1760000000010, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (10, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-2200802423711393140, 1, '[]', NULL, NULL, 111);
INSERT INTO log (idx, grp, version, hash, time) VALUES (11, 'github.com/two/dup/releases/download/{v}/', '1.1.0', 'E5ERa1nUd12xzvQzNREMvDe6mY3J4zgdvvcJfc5cyR1V', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (11, -9155944833324761573, -9223090557583032321, '', -2200802423711393140, -825001363109048095, 'https://github.com/two/dup/releases/download/1.1.0/E5ERa1nUd12xzvQzNREMvDe6mY3J4zgdvvcJfc5cyR1V.tar.zst', '1.1.0', NULL, 1760000000011, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (11, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (-2947934448632420630, 1, '[]', NULL, NULL, 112);
INSERT INTO log (idx, grp, version, hash, time) VALUES (12, 'github.com/two/dup/releases/download/{v}/', '1.2.0', 'ALFpo1pD2gXYxs2eC8JrBL4UBtETJVVEJ9aNadkooLnk', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (12, -9155944833324761573, -9223090553288065025, '', -2947934448632420630, -825001363109048095, 'https://github.com/two/dup/releases/download/1.2.0/ALFpo1pD2gXYxs2eC8JrBL4UBtETJVVEJ9aNadkooLnk.tar.zst', '1.2.0', NULL, 1760000000012, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (12, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (7616023648832401560, 1, '[]', NULL, NULL, 113);
INSERT INTO log (idx, grp, version, hash, time) VALUES (13, 'github.com/Deep/Json/releases/download/x/releases/download/{v}/', '9.4.0', '8qJBHeABbQTdRuEpGJTmwJcGpCdkrunAa8MqN66SQ6Xj', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (13, -4075819315441366798, -9220838744884445185, '', 7616023648832401560, 4102346609539111704, 'https://github.com/Deep/Json/releases/download/x/releases/download/9.4.0/8qJBHeABbQTdRuEpGJTmwJcGpCdkrunAa8MqN66SQ6Xj.tar.zst', 'x/releases/download/9.4.0', NULL, 1760000000013, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (13, 3, NULL, 1767000000000);
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (6663557470388373712, 1, '[]', NULL, NULL, 114);
INSERT INTO log (idx, grp, version, hash, time) VALUES (14, 'example.com/Acme/Json/releases/download/{v}/', '9.3.0', '6ACbwaXcs4bgg9uDy9yE21h7xhZdtjAWDiBWozCpKLSE', 1767000000000);
INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (14, 3083823493877848101, -9220838749179412481, '', 6663557470388373712, NULL, 'https://example.com/Acme/Json/releases/download/9.3.0/6ACbwaXcs4bgg9uDy9yE21h7xhZdtjAWDiBWozCpKLSE.tar.zst', '9.3.0', NULL, 1760000000014, 0, NULL, NULL);
INSERT INTO provenance (release, via, claims, time) VALUES (14, 3, NULL, 1767000000000);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-4825025842431960071, 500, 900, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-4825025842431960071, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-5521617285247006968, 501, 901, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-5521617285247006968, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (1356254512546875642, 502, 902, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (1356254512546875642, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (4347360420616596199, 503, 903, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (4347360420616596199, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (-825001363109048095, 504, 904, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (-825001363109048095, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (4102346609539111704, 505, 905, 0, NULL, 1000, 1000);
INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (4102346609539111704, NULL, 1767222000000, 1767229200000, 0, 0);
INSERT INTO log (idx, grp, version, hash, time) VALUES (15, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-01-01-0000001', 'sha256:abababababababababababababababababababababababababababababababab', 1767000000000);
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (5490578817025, 'linux_x86_64', 'nightly-2026-01-01-0000001', 'a', 'abababababababababababababababababababababababababababababababab', 1, 1, 15);
INSERT INTO compat (artifact, nightly, target, source, result, error_digest, time, log_index) VALUES (1235443787849919600, 5490578817025, 0, 0, 0, NULL, 1, NULL);
INSERT INTO compat_hints (artifact, nightly, target, talon_version, pass_count, fail_count, crash_count, first_time, last_time) VALUES (1235443787849919600, 5490578817025, 0, 1, 3, 1, 0, 1, 1);
