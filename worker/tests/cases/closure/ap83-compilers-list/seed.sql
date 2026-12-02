-- Slice 283 (Design Q667, Registry R-AP16, R-AP83). Ids from the R-IK9 text (research/slice-110-revert/gen/ids.py), not from the Worker.
-- Line 0: N1, N2, N3 (the tags nightly-2026-11-26-0000001, -27-0000002, -28-0000003). Line 2: N2s = N2 + (2 << 59), the twin of N2.
-- Transitions: N2 continues the epoch of N1 (changed 0), N3 starts a new epoch (changed 1). N2s is an epoch of its own.
INSERT INTO names (id, kind, value) VALUES (1807398750255624514, 1, X'0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a'), (6580728695008348076, 1, X'0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b');
INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (1807398750255624514, 1, '["A"]', NULL, NULL, 10), (6580728695008348076, 1, '["B"]', NULL, NULL, 20);
INSERT INTO log (idx, grp, version, hash, time) VALUES
  (1, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-26-0000001', 'sha256:ab', 1767139200000),
  (2, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-27-0000002', 'sha256:ab', 1767139200000),
  (3, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-28-0000003', 'sha256:ab', 1767139200000),
  (4, 'roc-lang/nightlies:linux_x86_64', 'nightly-2026-11-27-0000002-safe', 'sha256:ab', 1767139200000);
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES
  (5578894082049, 'linux_x86_64', 'nightly-2026-11-26-0000001', 'a', 'ab', 1, 1000, 1),
  (5579162517506, 'linux_x86_64', 'nightly-2026-11-27-0000002', 'a', 'ab', 1, 2000, 2),
  (5579430952963, 'linux_x86_64', 'nightly-2026-11-28-0000003', 'a', 'ab', 1, 3000, 3),
  (1152927083769364482, 'linux_x86_64', 'nightly-2026-11-27-0000002-safe', 'a', 'ab', 1, 2008, 4);
INSERT INTO transitions (nightly, target, previous, compared, changed) VALUES (5579162517506, 0, 5578894082049, 2, 0), (5579430952963, 0, 5579162517506, 2, 1);
INSERT INTO compat (artifact, nightly, target, source, result, error_digest, time, log_index) VALUES
  (1807398750255624514, 5578894082049, 0, 0, 0, NULL, 1, NULL),
  (1807398750255624514, 5579162517506, 0, 0, 0, NULL, 1, NULL),
  (1807398750255624514, 5579430952963, 0, 0, 0, NULL, 1, NULL),
  (1807398750255624514, 1152927083769364482, 0, 1, 0, NULL, 1, 1),
  (6580728695008348076, 5578894082049, 0, 0, 0, NULL, 1, NULL),
  (6580728695008348076, 5579162517506, 0, 0, 0, NULL, 1, NULL),
  (6580728695008348076, 5579430952963, 0, 0, 1, 'dn', 1, NULL),
  (6580728695008348076, 1152927083769364482, 0, 1, 1, 'ds', 1, 1);
INSERT INTO compat_hints (artifact, nightly, target, talon_version, pass_count, fail_count, crash_count, first_time, last_time) VALUES (1807398750255624514, 5578894082049, 0, 1, 1, 0, 0, 1, 1), (1807398750255624514, 5579162517506, 0, 1, 1, 0, 0, 1, 1), (1807398750255624514, 1152927083769364482, 0, 1, 1, 0, 0, 1, 1), (6580728695008348076, 5579162517506, 0, 1, 0, 2, 0, 1, 1);
