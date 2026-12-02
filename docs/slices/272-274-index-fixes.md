# Slices 272 to 274 (scope draft): faults of the live index

Phase: P2. Status: DRAFT, 2026-12-02. In 0.0.2 (the user, relayed by talon-bf). Ids: 272 / Q652 / G-C282, 273 / Q653 / G-C283, 274 / Q654 / G-C284. No code, deploy or live write.

## 272: a release list over 1 MiB stops the reconcile

| Item | Text |
| --- | --- |
| Seen | `lukewilliamboswell/roc-blueprint`: `fail_count` 297, last pass 2026-11-19 02:25 UTC. Its list at `per_page=100` is 1,426,684 bytes. |
| Cause (from the code, the log line was not seen) | `ReconcileCron.roc` reads the list with `res.text!()`. `Body.default_max` is 1 MiB. To be shown red by a W2 case first. |
| Effect | No new release, and no withdrawal or flip, is seen for that repository |
| Proposal | Page 1 at `per_page=100` with the `ETag`, as today, and a text limit of 8 MiB (blueprint: 1.4 MB). Only when a page is over the limit (`TooLarge`), the row is read again from page 1 at `per_page=10`, with a page cap of 100, so the most releases stay 1000. A page over the limit there fails the row. Why not 30 a page for all (found by talon-bf in the code): the cap of 10 pages would be 300 releases, and a list of 2 pages or more stores no ETag, so each repository over 30 releases would be read in full in each round. |
| Other reads | The other `res.text!()` of GitHub answers (the repository, one release by id or tag) are checked in the same slice: one release of roc-blueprint has 71 assets. |
| Paging | The code reads all pages and then writes one batch. The test agent pins it: page 2 that fails (a status, `TooLarge`, a bad body) fails the row with NO change, because a tag with no item in the list is `deleted` (`list_work` rule 1). Also pinned: a fallback read never mixes pages of two sizes. |
| Visible | A row that fails 12 times (first guess) writes `Log.error!` with the `repository_id`. A log line alone reaches nobody today (no alert): the alert is a question. |

## 273: one bad dep refuses a release for ever, and a short hash is refused

Cause of the missing releases (subagent, `research/index-missing/RESULT.md`: the archive read was run on the real archives, 3 refused, the control accepted; the queue step after it is read, not run). `ArchiveRead.dep_of`: each header dep must be `.../<hash>.tar.zst`, with a hash that `Base58.decode` gives as 32 bytes. Else `BadDep`, 422, and the queue job writes one `warn` line and acks: no retry, no `fail_count`.

| Case | Releases | Fault |
| --- | --- | --- |
| 273a: a hash with a leading zero byte | roc-star 0.8.0, 0.9.0 (dep `rocsat` 0.0.2) | OURS. Checked by the lead: BLAKE3 of the rocsat archive is `00bf46...`, and its name is the base58 of the number, 43 characters, with no leading `1`. roc-base58 gives `13vAUW...` and decodes the 43 characters to 31 bytes. About 1 of 256 packages. Such a package can not be indexed itself, can not be a dep, and `tln` in `direct` drops it (`cli/lib/Index.roc:231`). |
| 273b: a file name `<word>-<hash>.tar.zst` in a dep | roc-signals 0.8.0, roc-blueprint 11 releases (0.5.0 to 0.14.1) | By R-DI4, R-DI5 the name is not a package name. A product question (also joy, roc-graph-layout, roc-ray as releases). |
| 273c: a path dep in a release | roc-hmac (1), kai (2) | The release can not be used by a URL user. Correct to refuse. |
| 273d: no `main.roc` | roc-ascii (1) | Correct to refuse |

Places that make or check the text of a hash: worker `Ingest.roc:135`, `:377`, `Reads.roc:34`, `:376`, `ArchiveRead.roc:232`, `:417`, `LogStep.roc:71`; CLI `Index.roc:231`, and each use of the cache dir `packages/<hash>/` (not checked). Rule to decide: ONE text for a hash, the text of `roc`. Both `3vAU...` and `13vAU...` must not be two names of one hash. First show what `roc bundle` writes and what `roc` accepts in a header and in the cache (nightly 11-13 and 11-27), also for 2 leading zero bytes. The leaf text of such a hash is permanent; no live leaf has one.

Result of the roc run (talon-bf, `research/zero-hash/RESULT.md`, nightlies 03dce41, f79ae91 and 0.1.0): `roc bundle` writes the base58 of the number with no leading `1`. A 43-character name does NOT mean a zero byte (5.8 % of names have 43 characters, 0.39 % of hashes have a zero byte): decode the number and pad it to 32 bytes. roc takes each padded form, and keys its cache, nodes and conflict check by the TEXT, so Talon holds one text: the form of `roc bundle`. A prefix ends with a character that is not base58; roc keys the cache dir by the hash without the prefix. Each prefixed asset is its own package (53 of 446 assets). OPEN for the user: (1) the shared rule, in `records` or a release of roc-base58; (2) a release with several package assets: which group each one is in. Today the group is the URL with `{v}` and no file name (R-AP15), so two packages of one release would have one label (form, version) and conflict (R-PU19). The file prefix must then be part of the group (for example `.../download/{v}/engine-`), which changes R-DI4, R-DI5, R-AP15 and the leaf text of such a package. CLI half: slice 279, Q658 / G-C288.

A second point: a refused job is silent. An operator must be able to see refused releases (with 272, "Visible").

## 274: a version with a suffix is not a candidate

| Layer | Rule |
| --- | --- |
| Ingest, publish, webhook, reconcile | R-DI5 (shared with `direct`), R-PU6: in the tag, the text after the `X.Y.Z` run must be empty. Else not a candidate (422 `not-a-candidate`), whatever the GitHub flag says. A prefix stays (`v`, `core-`, `types-`). |
| Reader, client | A row or a header entry with such a form is never chosen by Talon itself. A header entry on it stays as it is (R-C9). Owner: talon-bf. |
| Leaf 170 | Stays. A live write of `withdrawn = 'prereleased'` alone does NOT last: the next reconcile finds a final release with the recorded asset and clears it (`Reconcile.list_work`, `Webhook.row_changes`). `state_of` and the webhook must first treat a suffix tag as `Withdrawn("prereleased")`. Then the reconcile writes it by itself, at the next list with a change (the kept ETag gives 304 until then, so the ETag of that row must be cleared). |

Live groups that are not `{v}` or `v{v}` (D1, 2026-12-02): `core-{v}` (2 releases), `ir-{v}` (2), `types-{v}` (11), and `{v}-rc1` (1: roc-lang/path, leaf 170). So the rule hits leaf 170 and nothing else. A plus-build suffix (`1.2.0+x`) and a suffix such as `1.2.0-linux` are refused too: a question for the user if a real repository needs one.
