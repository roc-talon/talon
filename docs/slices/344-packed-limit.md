# Slice 344: the packed size limit is 256 MiB

Phase: registry. Status: done on 2026-12-23 (tests approved by the user). Live since 2026-12-23 (Worker f8b2e52c). The user decided the limit (Design Q745).

The user, 2026-12-23: "Raise our limit to 128 MB to fit roc-gui", then "switch to 256 MiB if the timing is OK".

## 1. Facts

| # | Fact | Mark |
| --- | --- | --- |
| F1 | The live registry refused roc-gui 0.2.0: "the asset has 112570628 bytes (Content-Length), more than the limit of 100000000 bytes" | Run |
| F2 | roc-gui 0.2.0: 112,570,628 bytes packed, 343,879,680 decoded, 221 members, zstd window 2 MiB. 0.1.0: 114,102,204 packed, 312,421,376 decoded, 220 members, 2 MiB | Run |
| F3 | Both are inside the other limits: 512 MiB decoded, 10,000 members, 8 MiB window (R-PU38 rows 3 and 5) | Run |
| F4 | The Worker reads the asset as a stream, so the packed size does not set the memory. `limits.cpu_ms` is 60,000 (Q737) | Read |
| F5 | The names are stable: one bare `<hash>.tar.zst` for each release, made by `scripts/bundle_platform.py` | Read |

## 2. Change

| Item | Before | After |
| --- | --- | --- |
| `ArchiveRead.max_packed_bytes` (R-PU38 rows 2, 15) | 100,000,000 | **268,435,456** (256 MiB) |

268,435,456 bytes pass and 268,435,457 are refused. This replaces the decimal value of Q130. The refusal texts take the number from the constant. No other limit changes.

## 3. Tests

| Layer | Case | Rule |
| --- | --- | --- |
| W0 `ArchiveReadTest.roc` | The constant; `check_length` and `count` at 268,435,456 and 268,435,457; the refusal texts | R-PU38 rows 2, 15 |
| W2 `archive/pu38-size` | Content-Length one over: refused; no Content-Length: refused by the count; exactly the limit: read | R-PU38 row 2 |
| W2 `ingest/a313-ingest-other-too-large` | The other bundle of a pair is one byte over | R-PU38 row 2 |
| By hand, local | The real roc-gui 0.2.0 and 0.1.0: accepted, with the CPU time and the time of the answer (the client waits 20 s, Q420) | F2 |

## 4. Timing (local W2 harness, OPT=speed, one ingest, 2 runs)

| Bundle | Packed / decoded bytes | Answer | CPU of workerd | Peak RSS |
| --- | --- | --- | --- | --- |
| roc-gui 0.2.0 | 112,570,628 / 343,879,680 | 1.7 to 1.9 s | 1.7 to 1.8 s | 245 MiB |
| roc-gui 0.1.0 | 114,102,204 / 312,421,376 | 2.0 to 2.1 s | 1.8 to 2.0 s | 249 MiB |
| Worst case (made) | 267,742,814 / 536,860,160 | 4.4 s | 4.0 to 4.1 s | 269 MiB |

workerd uses about 122 MiB before the request. Not measured: the download from GitHub on the edge, and the isolate limit of 128 MB. The client waits 20 s (Q420).

## 5. After the deploy

Done on 2026-12-23: roc-gui 0.2.0 (log 1095) and 0.1.0 (log 1096), one group, kind platform.

| Live ingest | Answer | CPU | Wall time of the Worker |
| --- | --- | --- | --- |
| roc-gui 0.2.0 | 7.2 s | 4.2 s | 7.9 s |
| roc-gui 0.1.0 | 7.8 s | not read | not read |

The live CPU time is about 2.4 times the local one. So the worst case (256 MiB packed, 512 MiB decoded) can take about 10 s of CPU and 15 to 20 s in all (Guess), near the 20 s that the client waits (Q420).
