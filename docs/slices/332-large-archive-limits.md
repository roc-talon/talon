# 332 Large archive limits (Design Q737)

Phase: P2. Status: done (code green, 2026-12-21); bench re-measure passed (2026-12-22, archive read and full route); live since 2026-12-22. The poll indexed the 6 platform releases of lararoc (log 1073 to 1078) after the deploy, so Q737-5 needed no ingest.

Rules: Registry R-PU38 (intro, rows 5, 6, 9, 15), R-PU34 row 3, Design Q106, Q441 (history rows), Q734 (last sentence).

Context: Design Q734, decided by the user on 2026-12-21: "raise the unpacked size limit for large platforms after a bench measurement (lararoc, about 460 MB)". The registry refuses lararoc 0.4.1 today with 422 `not-a-candidate`, because its unpacked total is more than 256 MiB (R-PU38 row 5).

## 0. Findings

| # | Finding | Source | Effect |
| --- | --- | --- | --- |
| F1 | lararoc 0.4.1 (`6oBw6jm...schju.tar.zst`, 66,256,097 bytes packed) decodes to **458,889,216 bytes** (437.6 MiB). Its 125 members have 458,791,122 bytes. | `zstd -dc \| wc -c` on `.tmp/lararoc-bench/assets/`, 2026-12-21 | It needs a decoded limit of at least 437.6 MiB. |
| F2 | **roc has its own limit.** roc 0.1.0 (and roc `main` of 2026-12-18) refuses a downloaded bundle whose decoded bytes are more than `base.max_bundle_expanded_bytes` = 512 MiB = 536,870,912 bytes (`roc:src/base/mod.zig:83`, commit `428aaa05ef`, 2026-10-05, in the tags 0.1.0_RC1, 0.1.0-RC2, 0.1.0). The count is all decompressed bytes: members, headers, padding and the bytes after the tar end, because `verifyComplete` drains the rest of the stream through the same counting reader (`roc:src/unbundle/unbundle.zig:655-698` at 0.1.0). Equal to the limit passes (`total_bytes > max`). `roc unbundle` and the platform download use this limit (`roc:src/cli/main.zig`, `roc:src/compile/package_resolution.zig:84`). | roc source, `/home/george/dev/Karakatiza666/roc` | A registry limit over 512 MiB indexes platforms that roc refuses. R-PU6 and R-PU38 row 6 say: a release that roc cannot unbundle is not a candidate. So the bench value of 1 GiB is too high (Q737-1). |
| F3 | roc 0.1.0 has a smaller limit for a package that is not a platform: 10 MiB for one bundle (`default_max_package_expanded_bytes`), 100 MiB for the transitive closure of one direct dependency (`default_max_transitive_expanded_bytes`), and 512 MiB for the transitive closure of a platform. | `roc:src/compile/package_resolution.zig:82-84` | Today the registry indexes a package of 10 MiB to 256 MiB that roc refuses as a dependency. This is older than slice 332 (Q737-4). |
| F4 | The bench (platform session, talon-registry-bench, limits 1 GiB, `--opt=dev` build of `archive-test.roc`): lararoc 3.9 to 5.5 s CPU on the edge (tail `cpuTime` 3,875 to 5,511 ms), live memory peak at most 17.4 MB, no error 1102. A declared size of 2 GiB: 422 at once (58 ms CPU). 1000 MB of zeros in a member: 200, 0.5 s CPU. 99 MB of random data: 200, 3.7 s CPU. 1 GiB of zeros **after the tar end**: 422 at the decoded limit after **29.1 s CPU** (edge), 20.6 to 28.1 s (local). | `.tmp/lararoc-bench/edge.log`, `tail.jsonl`, `local-*.out` | Memory does not grow with the size (row 1 holds). CPU grows with the decoded bytes. The after-end case is the worst case by far (F5). |
| F5 | The cause of the slow after-end case. `ArchiveRead.push` gives each decoded chunk to `tar_push` also after the tar end (`worker/lib/ArchiveRead.roc:39`, `323-353`). In the `Ended` phase, roc-tar 0.0.2 `Tar.push` runs `chunk.drop_first($i).find_first_index(\|b\| b != 0)`: one closure call for each byte (`Tar.roc:137-143` in the package cache `ynGk61sy...`). A member that the reader skips costs nothing for each byte (the 1000 MB zeros case). | roc-tar source | Fix in section 3: after the tar end, the read does not call `Tar.push`. |
| F6 | roc ignores all bytes after the first zero block: its tar reader returns `null` at an all-zero block, the loop stops, and `verifyComplete` only hashes and counts the rest (roc `main` 2026-12-18: `roc:src/unbundle/unbundle.zig:738-746`, `src/unbundle/tar.zig:52-70`). The registry is stricter: it refuses a byte that is not zero after the end (row 6, roc-tar `DataAfterEnd`). | roc source | The fix can keep the refusal (Q737-2 (a)) or drop it (Q737-2 (b)). |
| F7 | `tln` has no tar limit of its own. It unpacks with `roc unbundle` (CLI R-FE4), which has the 512 MiB limit of F2. No row of DESIGN-CLI.md, DESIGN.md or DESIGN-RESOLUTION.md gives 256 MiB, apart from the history rows Q106 and Q441 of DESIGN.md. | grep of the design files, `cli/`, `packages/` | No CLI change. A hand-off note only (section 7). |
| F8 | `Tar` is opaque (`Tar ::`), so `ArchiveRead` cannot read the phase. But `Tar.finish` is pure and cheap, and gives `Ok({ end: TwoZeroBlocks, .. })` only in the `Ended` phase (`Tar.roc:211-216`). | roc-tar source | The fix needs no roc-tar release (R-GP rules). |
| F9 | The index queue consumer reads archives too (R-PU11), one message at a time, but in one invocation for a batch (default batch size 10). The CPU limit of an invocation is for the whole batch. The reconcile cron reads only the kind (`Archive.read_kind!`, `ReconcileCron.roc:367`), which stops the decode after `main.roc`. | `worker/IndexQueue.roc`, `worker/Archive.roc:63` | A batch with 2 or more large releases can come near 30 s of CPU (Q737-3). |

## 1. The limit (proposal, Q737-1 (a))

One limit, equal to the limit of roc (F2): **512 MiB = 536,870,912 bytes of decoded data**, all decoded bytes counted (as Q441 and as roc).

| Constant (`worker/lib/ArchiveRead.roc`) | Now | New | Why |
| --- | --- | --- | --- |
| `max_packed_bytes` (row 2) | 100,000,000 | 100,000,000 (no change) | lararoc is 66 MB packed. GitHub allows 2 GiB, and row 2 stops a stream with no end. |
| `max_unpacked_bytes` (row 5, the sum of the member sizes, `Tar.Limits.max_total_size`) | 268,435,456 (256 MiB) | **536,870,912 (512 MiB)** | The member sizes are a part of the decoded bytes. So a member limit equal to the decoded limit refuses no archive that the decoded limit accepts. It only refuses earlier: at the header of a member that declares too much (the bench case "declare 2 GiB": 422 at once). A smaller member limit (for example 512 MiB - 16 MiB) would refuse platforms that roc accepts. |
| `max_decoded_bytes` (row 5, Q441) | 285,212,672 (256 MiB + 16 MiB) | **536,870,912 (512 MiB)** | The count of roc (F2). Equal to it passes, as in roc. The "+16 MiB for headers and padding" goes away: roc counts the headers inside its 512 MiB. |
| `tar_limits.max_collect_bytes` (slice 314a) | 268,435,456 | **536,870,912** (stays equal to `max_unpacked_bytes`) | The reason of slice 314a holds: it is the sum of the sizes of the collected files, not memory (the reader keeps one file at a time, at most 1 MiB). The collected files are members, so their sum is never more than `max_total_size`. A limit of its own would be a new refusal, with no gain. Not a question. |
| `max_members`, `max_path_bytes`, `max_header_bytes`, `max_window_bytes`, `feed_bytes`, `max_meta_bytes` | | No change | |

Cost and headroom of the choice:

| Value | lararoc (437.6 MiB) | Headroom over lararoc | roc accepts all that the registry accepts? | Worst CPU on the edge, before the fix (after-end case, scaled from F4) | Worst CPU, after the fix (scaled from lararoc and F4) |
| --- | --- | --- | --- | --- | --- |
| 256 MiB (now) | Refused | | Yes | About 7.6 s (29.1 s x 272/1040, scaled) | |
| **512 MiB (proposal)** | Accepted | 74.4 MiB (17 %) | **Yes, the same limit** | About 14.6 s (inside 30 s) | About 6.5 s (lararoc 5.5 s x 512/437.6) |
| 1 GiB (bench recommendation) | Accepted | 586 MiB | **No**: a platform of 512 MiB to 1 GiB is indexed, but roc 0.1.0 refuses it (`ExpandedSizeLimitExceeded`) | 29.1 s (measured: at the 30 s limit) | About 13 s |

Memory does not limit the choice: the live peak was 17.4 MB for lararoc, and it does not grow with the size (row 1 keeps no tree). CPU is billed for the CPU that a request uses, not for the limit. So a larger limit costs only for the large archives that come, and for refused abuse (an ingest needs no login, R-PU34; at most 60 a minute for each IP address).

If roc changes `max_bundle_expanded_bytes` later, the registry limit follows in a new slice (a roc bump, Design Q59).

## 2. Proposed design text (old / new)

### 2.1 DESIGN-REGISTRY.md R-PU38, intro paragraph (line 1390)

Old (the 2 sentences after "and reads its header."):

> The registry runs on Workers Paid (30 s of CPU for a request by default, up to 5 min with `limits.cpu_ms`), so CPU does not limit the size: BLAKE3, zstd decode and the tar read of basic-cli 0.26.0 (a 21 MB platform archive, 70 MB unpacked) take 1.4 s in Node and 4.6 s in workerd, measured by `roc-tar` (`bench/results/`, 2026-11-01). zstd is most of it, and the tar read adds under 1 %.

New:

> The registry runs on Workers Paid (30 s of CPU for a request by default, up to 5 min with `limits.cpu_ms`), so CPU does not limit the size: BLAKE3, zstd decode and the tar read of basic-cli 0.26.0 (a 21 MB platform archive, 70 MB unpacked) take 1.4 s in Node and 4.6 s in workerd, measured by `roc-tar` (`bench/results/`, 2026-11-01). zstd is most of it, and the tar read adds under 1 %. The platform lararoc 0.4.1 (66 MB packed, 458,889,216 bytes decoded) takes 3.9 to 5.5 s of CPU on the edge, with a live memory peak of 17.4 MB (talon-registry-bench, 2026-12-21, Design Q737). The tar read of the zero bytes after the end of the tar was the slow part (29 s for 1 GiB), so the read does not give them to the tar reader (row 20).

(If Q737-3 (a) is chosen, also change "(30 s of CPU for a request by default, up to 5 min with `limits.cpu_ms`)" to "(60 s of CPU for an invocation, set with `limits.cpu_ms = 60000` in `wrangler.toml`; the default is 30 s, the most is 5 min)".)

### 2.2 R-PU38 row 5

Old:

> | 5 | The tar reader is `roc-tar` (Design R-PK8) with these limits: the unpacked total at most 256 MiB (about 17 s of CPU in workerd at the measured speed, inside 30 s), at most 10,000 members, [...]. Over a limit: 422 `not-a-candidate`, with the limit in the `detail`. The read counts all decoded bytes: members, headers, padding and any zeros after the end of the tar. The limit is 256 MiB plus 16 MiB for headers and padding (285,212,672 bytes; 10,000 members take at most about 10 MB of headers and padding). Over it, the decoding stops at once and the refusal is `the unpacked archive has more than 285212672 bytes`. The hash of the packed stream (row 4) still reads to the end, and the order of refusals is row 9 (Design Q441). |

New (the text in `[...]` does not change):

> | 5 | The tar reader is `roc-tar` (Design R-PK8) with these limits: the sum of the member sizes at most 512 MiB, at most 10,000 members, [...]. Over a limit: 422 `not-a-candidate`, with the limit in the `detail`. The read counts all decoded bytes: members, headers, padding and any bytes after the end of the tar. The limit is 512 MiB (536,870,912 bytes), the limit of roc for a bundle that it downloads or unbundles (`base.max_bundle_expanded_bytes`, `roc:src/base/mod.zig:83`, roc 0.1.0), which counts the same bytes. So the registry indexes no archive that roc refuses for its size, and refuses none that roc accepts. Equal to the limit passes. Over it, the decoding stops at once and the refusal is `the unpacked archive has more than 536870912 bytes`. The hash of the packed stream (row 4) still reads to the end, and the order of refusals is row 9 (Design Q441, Q737). The member limit is equal to the decoded limit, because the members are a part of the decoded bytes: it only refuses earlier, at the header of a member that declares too much. Measured on the edge (Design Q737): lararoc, 437.6 MiB decoded, 3.9 to 5.5 s of CPU. |

### 2.3 R-PU38 row 6 (only with Q737-2 (b))

With Q737-2 (a) (proposal), row 6 does not change: "data after the end" stays a strict error, with the same text and offset.

With Q737-2 (b), old:

> It also refuses a symlink, a hard link, a device, a duplicate path, and the strict errors of `roc-tar` (a lone zero block, data after the end, data on a link or a dir).

New:

> It also refuses a symlink, a hard link, a device, a duplicate path, and the strict errors of `roc-tar` (a lone zero block, data on a link or a dir). Bytes after the end of the tar (row 20) are counted (row 5) and hashed (row 4), and not read: roc does not read them either (`roc:src/unbundle/unbundle.zig`, the tar loop stops at the first zero block).

### 2.4 R-PU38 row 9

No change. The after-end fix keeps the order: a byte that is not zero after the end (Q737-2 (a)) is a refusal of the read in stream order (item 2), and the decoded limit of row 5 is checked first for each chunk, as now. The hash (item 1) still covers the whole packed stream, because BLAKE3 gets each packed chunk before the decode (row 4, `Archive.read!` step order does not change).

### 2.5 R-PU38 row 15

Old:

> The limits of rows 3 and 5 are in MiB (2^20 bytes): 8 MiB is 8,388,608 bytes, 256 MiB is 268,435,456 bytes, 1 MiB is 1,048,576 bytes (Design Q130).

New:

> The limits of rows 3 and 5 are in MiB (2^20 bytes): 8 MiB is 8,388,608 bytes, 512 MiB is 536,870,912 bytes, 1 MiB is 1,048,576 bytes (Design Q130, Q737).

### 2.6 R-PU38, new row 20

> | 20 | The end of the tar (Design Q737). After the tar reader has read the two zero blocks of the end, the read gives the next decoded bytes no more to the tar reader. It counts them (row 5), and the hash reads them (row 4). [Q737-2 (a):] It checks that each of them is zero. The first byte that is not zero is the strict error of row 6, with the offset of that byte in the decoded stream and the same `detail` as before (`tar: a byte that is not zero at offset <n>, after the end of the archive`). [Q737-2 (b): no check of the value, see row 6.] Reason: the tar reader looked at each byte after the end one at a time (29 s of CPU for 1 GiB of zeros on the edge). The bytes inside the archive do not change; only the work for each byte changes. The result does not depend on the chunk sizes. |

### 2.7 DESIGN-REGISTRY.md, "Open for the registry app" table (line 2031)

Old:

> | A load test of the registry app on the paid plan with `cpu_ms` | Not done. The Free plan refuses `cpu_ms`. | Design Q14, Q28 |

New:

> | A load test of the registry app on the paid plan with `cpu_ms` | Partly done: the archive read of lararoc and 4 made assets on talon-registry-bench (Design Q737, 2026-12-21, `--opt=dev`). Not done: the `--opt=speed` build and the full ingest route. | Design Q14, Q28, Q737 |

(After the re-measure of section 6, "Not done" becomes the result.)

### 2.8 DESIGN.md (the close step writes it; the other session edits DESIGN.md now)

New row, after Q735:

> | Q737 | The unpacked size limit of the archive read (Registry R-PU38 rows 5, 6, 15, 20; Q734, Q441) for large platforms (lararoc 0.4.1, 458,889,216 bytes decoded)? | Decided by the user, 2026-12-21: <answers of Q737-1 to Q737-6>. |

Q106 and Q441 are history rows. Add at the end of each: "The limit is 512 MiB since Q737."

### 2.9 R-PU34 row 3

No text change ("The archive size limit of R-PU38").

## 3. Code changes (outline, for the code agent)

| File:line | Change |
| --- | --- |
| `worker/lib/ArchiveRead.roc:74-76` | `max_unpacked_bytes = 536870912`, doc comment "512 MiB". |
| `worker/lib/ArchiveRead.roc:87-90` | `max_decoded_bytes = 536870912`, doc comment: "the limit of roc (`base.max_bundle_expanded_bytes`), all decoded bytes" (no "+ 16 MiB"). |
| `worker/lib/ArchiveRead.roc:179-183` | `tar_limits`: `max_total_size: 536870912, max_collect_bytes: 536870912`. Better: write them as `max_unpacked_bytes`, so one constant holds the value. The comment of slice 314a stays. |
| `worker/lib/ArchiveRead.roc:323-333` (`push`) | After the count check and before `tar_push`: when the tar has ended, do not call `tar_push`. The end test: `state.tar.finish()` gives `Ok({ end: TwoZeroBlocks, .. })` (pure; F8). Q737-2 (a): check the chunk for a byte that is not zero; when one is at index k, keep `BadTar(DataAfterEnd({ offset: state.decoded + k }))` (`state.decoded` before this chunk: it equals the tar offset, because each decoded byte before went to `tar_push`). Q737-2 (b): do nothing more. A chunk that holds the end blocks and bytes after them goes to `tar_push` as now (at most 64 KiB, `feed_bytes`). |
| `worker/lib/ArchiveRead.roc` (new, private or public) | Q737-2 (a): a fast all-zero test of a chunk. The code agent measures the form before it chooses: for example `bytes == zeros.sublist({ start: 0, len: bytes.len() })` with one constant list of 64 KiB zeros, against `find_first_index`. Only after it is not all zero, `find_first_index` finds k (that runs once, then the read stops). If no form is fast (about the speed of the "zeros in a member" case), stop and write a dispute: then Q737-2 (b) is the fallback. |
| `worker/lib/ArchiveRead.roc:37-39`, `46` | Module comment and field comment: the bytes after the tar end are counted, hashed, [checked for zero], and not given to the tar reader (row 20). |
| `worker/wrangler.toml` | Q737-3 (a): `[limits]` `cpu_ms = 60000`, with a comment (R-PU38 intro, Design Q737). Check that `roc-cfw sync --check` accepts it. |
| `worker/wrangler.bench.toml` | The same `[limits]` (so the re-measure of section 6 runs with the production limit). The platform session deploys it, not this slice. |
| `worker/tests/wrangler-test.toml` | No change (Miniflare does not enforce CPU). |
| `worker/Archive.roc` | No change: the step order (BLAKE3, `count`, zstd `feed!`, `push`) stays. |

About 30 lines of code. No D1 change, no route change, no wire change.

## 4. Tests

| Layer | Case | Checks | New or changed |
| --- | --- | --- | --- |
| W0 | `worker/tests/unit/ArchiveReadTest.roc:117-118` (constants) | R-PU38 rows 5, 15: `max_unpacked_bytes == 536870912`. Add `max_decoded_bytes == 536870912`. | Changed |
| W0 | `ArchiveReadTest.roc:438-448` (declared size) | R-PU38 row 5: a member that declares 536,870,913 bytes is `TotalSizeTooLarge({ offset: 0, limit: 536870912 })` at its header; a member of exactly 536,870,912 passes the limit (then `Truncated`). | Changed (numbers only) |
| W0 | `ArchiveReadTest.roc:462-481` (Q441 over by one) | R-PU38 rows 5, 9, Q441, Q737: one byte over 536,870,912 is `the unpacked archive has more than 536870912 bytes`; the hash refusal comes first; an earlier refusal stays. Note for the test agent: `List.repeat(0, limit + 1)` is 512 MiB in the test process (run it as a heavy job). It can instead push the end of the tar, then one shared 64 KiB zero list many times: after the fix that is fast. | Changed |
| W0 | New: "after the end, the tar reader is not called" | R-PU38 row 20 (Q737): a package tar, then zero chunks of several sizes (0, 1, 511, 512, 65,536 bytes, and one list of 300,000): the same `Ok` row as one list; the count of decoded bytes holds all of them (a total of exactly the limit passes, limit + 1 refuses, with the bytes after the end). | New |
| W0 | New: "a byte that is not zero after the end" (only Q737-2 (a)) | R-PU38 rows 6, 9, 20: after the end, zeros in 3 chunks, then a chunk with `'x'` at index 7: `BadTar(DataAfterEnd({ offset: <tar length> + <zeros> + 7 }))`, the same offset and `detail` for the chunk sizes 1, 512 and one list; the hash refusal comes first (row 9). The old test at `ArchiveReadTest.roc:497-506` (`pkg_tar.append('x')`, offset `pkg_tar.len()`) stays as it is. | New |
| W0 | New (only Q737-2 (b)): a byte that is not zero after the end is accepted | R-PU38 rows 6, 20: `pkg_tar.append('x')` gives the `Ok` row. The old tests at `ArchiveReadTest.roc:497-506` and `:574`, `:598` (`DataAfterEnd`) change. | New and changed |
| W2 | `worker/tests/cases/archive/pu38-zero-run` (generator `worker/tests/tools/mk-zero-run.mjs`) | R-PU38 rows 4, 5, 6, 20, Q441: `LIMIT = 536870912` (`mk-zero-run.mjs:32`, comments `:5`, `:7-8`); case 1.0.2 (zeros after the end to exactly the limit) gives 200, case 1.0.3 (limit + 1) and 1.0.4 (8 GiB RLE bomb) give `the unpacked archive has more than 536870912 bytes`. The test agent runs the generator once to write the new assets and `expect/` (the hashes change), and reads each changed expected file (TW21; memory note: the mk-* generators write in place). Case 1.0.2 now sends 512 MiB through the after-end path: before the fix about 10 to 14 s on the local workerd, after it under 1 s. Keep `timeout` 60. | Changed |
| W2 | New case `archive/pu38-large-platform` (optional) | R-PU38 row 5 (Q737): a made platform whose members have 500 MiB of zeros (one member), packed small: 200 and kind `platform`. Proves that a platform between 256 MiB and 512 MiB is accepted through the Worker. | New (proposal) |
| selftest / W1 | `roc-cfw sync --check` with the `[limits]` table | Q737-3 (a) | Runs as now |

Revert check (TW12, memory: only the tricky behaviors): (1) the constant 536,870,912 (W0 constants test and W2 1.0.2 fail with the old value); (2) the after-end path: give the after-end bytes to `tar_push` again (the W0 offset test still passes, because the result is the same: so the speed is checked by the re-measure of section 6, and by the W2 step budget, TW26, not by a test; TW15 forbids a time test); (3) Q737-2 (a): drop the zero check (the W0 "not zero after the end" test fails).

Rule ids for `scripts/rules.sh`: R-PU38 (row numbers in the comments).

## 5. Output (proposed, TW24)

No new text. The changed texts are only numbers:

| Where | Old | New |
| --- | --- | --- |
| `detail` of `TooLargeUnpacked` | `the unpacked archive has more than 285212672 bytes` | `the unpacked archive has more than 536870912 bytes` |
| `detail` of roc-tar `TotalSizeTooLarge` | `tar: at offset <n> the sum of the member sizes is more than the limit of 268435456 bytes` | `... of 536870912 bytes` |
| `detail` of `DataAfterEnd` | `tar: a byte that is not zero at offset <n>, after the end of the archive` | No change (Q737-2 (a)); gone (Q737-2 (b)) |

## 6. Deploy note

| Step | Who | What |
| --- | --- | --- |
| 1 | This project | Slice 332 tests (red), human review, code (green), verify: `scripts/test.sh` with w0 w1 wbuild w2 (and check fmt). |
| 2 | **cloudflare-workers platform session**, on request (bench deploys belong to it) | Re-measure on talon-registry-bench with the slice 332 build, `--opt=speed` (the deploy build) and `cpu_ms` as in `wrangler.bench.toml`: lararoc 0.4.1 (3 runs), 512 MiB of zeros after the end (the old worst case, now expected under 1 s), 512 MiB + 1 after the end (422), a declared 2 GiB member, 99 MB random. Also the **full ingest route** (`POST /v1/releases` of lararoc on the bench), which the first bench did not measure. Pass: each case under 15 s of CPU (half of 30 s), no 1102, live peak under 40 MB. This project does not deploy the bench. |
| 3 | User | Accept the result. Commit (only when the user asks). |
| 4 | User or operator | Deploy the Worker (`worker/`, `wrangler deploy` of `wrangler.toml`). No D1 migration, no `tln` release, no site change. |
| 5 | Operator | Index lararoc (Q737-5): one ingest for each lararoc release asset that is a candidate, `POST https://registry.roc-talon.org/v1/releases` with `{"url": "<asset URL>"}` (R-AP9, no login; or `tln add <asset URL>`, which sends the same ingest). Expect 200 or 201 and a new log leaf. The site shows it after its next cron run (5 min). |
| 6 | Release notes | Registry: the size limit is 512 MiB, the limit of roc. |

Why step 5 is necessary: a refused index job is final (R-PU45 "Refusals": acked, one `faults` row of kind `refused`), and it writes no `releases` row. The reconcile sends an unrecorded candidate again only when the list read of its repository gives 200 (R-PU23); with the stored `etag` it gives 304 until the release list changes. If lararoc has no indexed release, it has no `repo_checks` row at all (R-PU26), so no reconcile reads it. The first indexed release adds the row, and later releases come by the webhook or the reconcile as usual.

## 7. Hand-off to the CLI design session (no design here)

| # | Item |
| --- | --- |
| H1 | No CLI change is necessary: `tln` unpacks with `roc unbundle` (R-FE4), which has the same 512 MiB limit (F2, F7). Optional: R-FE4 can name the roc limit, so that a user who sees `ExpandedSizeLimitExceeded` knows the cause. |
| H2 | If Q737-4 is accepted (a later registry slice for packages over 10 MiB), `tln publish` can warn before the publish. That is a CLI decision. |

## 8. Out of scope

- The 10 MiB package limit of roc (F3, Q737-4).
- A roc-tar change (a fast after-end path in `Tar.push`). The fix stays in `ArchiveRead` (F8). A later roc-tar release can add it, by the R-GP rules.
- The queue batch size (`max_batch_size`) of the index queue.
- `cloudflare-workers/` (its corpus copy of `ArchiveRead.roc` in `bench/perf/corpus/` keeps the old values; it is a frozen bench input).
- Files under `research/` that name the old values (history).

## Questions for the user (TW17; stop until answered)

| # | Question | Options | Recommendation |
| --- | --- | --- | --- |
| Q737-1 | The new limit of the decoded bytes (and of the member sizes)? | (a) **512 MiB = 536,870,912 bytes**, the limit of roc 0.1.0 (F2). (b) 1 GiB, as the bench recommended. (c) A value between, for example 768 MiB. | **(a).** It accepts lararoc with 17 % headroom, it is the exact limit of roc (the same count, equal passes), and it halves the worst CPU case. (b) and (c) index platforms that roc 0.1.0 refuses (`ExpandedSizeLimitExceeded`), which R-PU6 and row 6 forbid. When roc raises its limit, a slice follows it. |
| Q737-2 | Bytes after the tar end: the fix does not give them to the tar reader. Does the registry still refuse a byte that is not zero there (row 6 "data after the end")? | (a) **Yes**: a fast all-zero check of each chunk, the same refusal, `detail` and offset as now. (b) No: count and hash only, any value accepted (as roc, F6). | **(a)**, if the code agent finds a fast check (it measures; fallback (b) by dispute). The set of refusals and the texts do not change, so no other rule and no expected output changes. (b) is also safe (roc does not read these bytes), but it changes row 6 and 3 old tests. |
| Q737-3 | `limits.cpu_ms`? | (a) **`cpu_ms = 60000`** in `wrangler.toml` and `wrangler.bench.toml`. (b) No change (30 s default). | **(a).** With 512 MiB and the fix, one read is at most about 7 s, so (b) is enough for one request. But a queue invocation reads the archives of a batch (F9), and the CPU of the batch adds up. The limit costs nothing by itself (billing is per CPU used), and an abuse request stays bounded by the 512 MiB and the IP limit. |
| Q737-4 | roc refuses a package (not a platform) over 10 MiB as a dependency (F3). The registry indexes packages up to the general limit (256 MiB now, 512 MiB after this slice). Does the registry refuse a package over 10 MiB? | (a) Not in slice 332: a later slice, after an operator survey of the indexed package sizes (the index keeps only the packed size, R-RE1). (b) In slice 332: `finish` refuses `kind` = package with more than 10 MiB decoded. | **(a).** It is older than this slice, the kind is known only at `finish`, and a new refusal can hit packages that are indexed now. Record it as an open Design question. |
| Q737-5 | How does lararoc get indexed after the deploy? | (a) **The operator sends one ingest for each lararoc candidate asset** (section 6, step 5). (b) A full sweep: `etag` NULL and `next_check_at` = now for all `repo_checks` rows, so that the reconcile sends each unrecorded candidate again. | **(a).** (b) also sends every release that was refused for other reasons (hundreds of 422 jobs and `faults` rows), and the logs keep only the problem `type`, not the `detail`, so no list shows which other releases were refused for size. If the user knows other large platforms, send an ingest for each, as in (a). |
| Q737-6 | The history rows Q106 and Q441 of DESIGN.md say 256 MiB. | (a) **Add "The limit is 512 MiB since Q737." to each** at the close. (b) Leave them; Q737 is enough. | **(a)**, so a reader of Q441 does not take 285,212,672 as the current value. |

## User answers (2026-12-21)

"I approve all 6 recommendations": Q737-1 (a) 512 MiB = 536,870,912 bytes; Q737-2 (a) a fast all-zero check after the tar end (fallback (b) only by a dispute); Q737-3 (a) `cpu_ms = 60000` in `wrangler.toml` and `wrangler.bench.toml`; Q737-4 (a) not in 332, an open Design question; Q737-5 (a) one operator ingest for each lararoc candidate asset; Q737-6 (a) a note in Q106 and Q441 at the close.

## Disputes (from the code agent)

## Verify results

Code agent, 2026-12-21. Worker compiler `nightly-2026-12-16-0107675` (`.work/nightlies/`), each run in a capped scope (16G, 600 s). No job was killed at its cap.

| Item | Result |
| --- | --- |
| Files | `worker/lib/ArchiveRead.roc` (constants, `tar_limits` from `max_unpacked_bytes`, `push` after the tar end, comments), `worker/wrangler.toml`, `worker/wrangler.bench.toml` (`[limits] cpu_ms = 60000`). `worker/Archive.roc`: no change. |
| End test | `state.tar.finish()` gives `Ok` with `end == TwoZeroBlocks`: then no `tar_push`. Offset of a byte that is not zero: `state.decoded` (before the chunk) + k. |
| Zero check (Q737-2 (a)) | Measured 2 forms. List compare of each 64 KiB part with a constant list of 64 KiB zeros: W0 run 30.9 s, W2 `pu38-zero-run` 985 ms. `bytes.find_first_index(\|b\| b != 0)`: W0 run 10.0 s, W2 814 ms. Chosen: `find_first_index` (one call gives the check and k). `List.is_eq` is a Roc loop, not a memcmp, in this compiler. No dispute. |
| Old path for comparison | The mutant "after-end bytes to `tar_push`" (revert check 3): W2 `pu38-zero-run` 1001 ms (`--opt=speed`), W0 run 11.9 s. So locally the gain is small: in `--opt=speed` wasm and in `roc test` the old path is not slow. The 29 s of F4 was a `--opt=dev` wasm build on workerd. The re-measure of section 6 gives the edge number. |
| `scripts/test.sh check fmt w0 w1 w2` (wbuild included) | All pass. w0: 1626 + 392 + 392 tests. w1: 87 passed. w2: 506 passed, 0 failed. `sync --check` of wbuild accepts `[limits]`. |
| Budget warnings (TW26) | w0 10.7 to 14.6 s (budget 10): the new W0 tests push 4 x 512 MiB of zeros. w1 27.7 s, wbuild 105 s, w2 47.8 s: in a run with all steps at the same time. |
| `archive/pu38-zero-run` | PASS, 972 ms in the full w2 run (985 ms alone, before the switch to `find_first_index`; 814 ms after). Timeout 60 s. |
| Revert 1: `max_unpacked_bytes = 268435456` | W0 fails: 2 tests (`ArchiveReadTest.roc:119`, `:444`). |
| Revert 2: no zero check after the end | W0 fails: 1 test (`ArchiveReadTest.roc:556`). |
| Revert 3: after-end bytes to `tar_push` | W0 passes (1626), W2 `archive/` passes (12). As expected: only the speed differs (TW15). |

## Bench re-measure (2026-12-22, platform session)

Build: 0f769f763, nightly-2026-12-16-0107675, platform 0.0.13, `--opt=speed`, `cpu_ms = 60000`. Worker: `archive-test.roc` on talon-registry-bench (rolled back after the run). Raw data: `.tmp/lararoc-bench2/` (not in the repository).

| # | Case | Status | CPU ms | Wall s | livePeak MB |
| --- | --- | --- | --- | --- | --- |
| 1 | lararoc 0.4.1, 5 runs (the CPU of 2 runs is not known) | 200 | 5,143; 4,587; 5,999 | 3.5 to 7.0 | 9.4; 9.4; 17.3 |
| 2 | Zeros after the tar end, 536,870,912 bytes decoded | 200 | 656 (it was about 29,000) | 1.1 | 9.0 |
| 3 | The same and 1 byte more | 422 | 551 | 1.0 | 9.0 |
| 4 | A member that declares 2 GiB | 422 | 4 | 0.33 | 0.6 |
| 5 | 99 MB of random bytes | 200 | 3,607 | 5.2 | 9.2 |

Pass lines: CPU under 15 s (largest 6.0 s), livePeak under 40 MB (largest 17.3 MB), no error 1102. All pass. 
Case 6, the full route `POST /v1/releases` of lararoc 0.4.1 (the same build with the real `main.roc`, a scratch D1 with all migrations, a throwaway log key):

| POST | Status | CPU ms | Wall s | livePeak MB | Log leaves after it |
| --- | --- | --- | --- | --- | --- |
| 1 | 201 | 7,248 | 10.1 | 9.4 | 1 |
| 2, the same URL | 200 | 31 | 0.28 | 0.02 | 1 |

Passes. The build is from before slice 336, so `repo_about` had no row. `artifact_about` had no row because the archive has no `package.toml`. After the run the keys, the scratch D1 and the scratch buckets were deleted, and the bench went back to its version before.

Finding: `worker/wrangler.bench.toml` has no R2 binding `LOG`, so the real `main.roc` answers 500 with the committed bench config.
