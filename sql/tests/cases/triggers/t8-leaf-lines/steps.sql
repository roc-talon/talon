-- A release in roc-lang/roc: accepted.
-- params: ["576460769483293183", "0.1.0", 1]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
-- A release in roc-lang/nightlies: refused.
-- expect-error: leaf-missing
-- params: ["576460769483293695", "0.1.1", 2]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
-- A nightly in roc-lang/nightlies: accepted.
-- params: ["5578894082049", "nightly-2026-11-26-0000001", 3]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
-- A nightly in roc-lang/roc: refused.
-- expect-error: leaf-missing
-- params: ["5579162517506", "nightly-2026-11-27-0000002", 4]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
-- A nightly twin in roc-lang/nightlies: accepted.
-- params: ["1152927083769364482", "nightly-2026-11-27-0000002-safe", 5]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
-- A nightly twin in roc-lang/roc: refused.
-- expect-error: leaf-missing
-- params: ["1152927083500929025", "nightly-2026-11-26-0000001-safe", 6]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
-- A release twin (code 3) in roc-lang/nightlies: accepted.
-- params: ["1729382274090140159", "0.1.0-safe", 7]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
-- A release twin (code 3) in roc-lang/roc: refused.
-- expect-error: leaf-missing
-- params: ["1729382274090140671", "0.1.1-safe", 8]
INSERT INTO toolchains (nightly, target, tag, asset_name, sha256, size, published_at, log_index) VALUES (CAST(?1 AS INTEGER), 'linux_x86_64', ?2, 'a', 's', 1, 1000, ?3);
