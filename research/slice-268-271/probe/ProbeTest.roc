import lib.Hints

ProbeTest :: [].{}

hint = |nightly| Hints.parse("{\"talon_version\":\"0.4.1\",\"rows\":[{\"hash\":\"thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE\",\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"pass\"}]}".to_utf8())

expect hint("0.1.1").map_ok(|b| b.rows.map(|r| r.nightly)) == Ok([576460769483293695])

expect hint("nightly-2026-10-21-5349569").map_ok(|b| b.rows.map(|r| r.nightly)) == Ok([5569317737833])
