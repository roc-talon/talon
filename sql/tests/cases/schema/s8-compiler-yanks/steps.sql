-- Q670: a yank of a release (code 1), of a release twin (code 3) and of a nightly (code 0).
INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES (576460769483293183, '0.1.0', 'broken on macos', 1767225600000);
INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES (1729382274090140159, '0.1.0-safe', 'broken on macos', 1767225600001);
INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES (5569317737833, 'nightly-2026-10-21-5349569', 'miscompiles', 1767225600002);
-- One row for each id: a second yank of the same id is refused.
-- expect-error: UNIQUE constraint failed: compiler_yanks.nightly
INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES (576460769483293183, '0.1.0', 'again', 1767225600003);
-- R-IK8: STRICT. A text for the time is an error.
-- expect-error: cannot store TEXT value in INTEGER column compiler_yanks.at
INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES (576460769483293695, '0.1.1', 'x', 'now');
-- The tag and the reason are required.
-- expect-error: NOT NULL constraint failed: compiler_yanks.tag
INSERT INTO compiler_yanks (nightly, tag, reason, at) VALUES (576460769483293695, NULL, 'x', 1);
-- An unyank is a DELETE.
DELETE FROM compiler_yanks WHERE tag = 'nightly-2026-10-21-5349569';
