# 280 The email alert for faults of the registry Worker

Phase: P2. Status: tests (red), 2026-12-02, second round. Stop for the review. Ids: slice 280, Design Q659 (G-C289) and Q666 (G-C296, all proposals decided by the user, 2026-12-02), rules R-EM1 to R-EM9.
Request: Design Q659. Today a fault writes a log line that nobody reads. The reconcile of one repository failed 297 times from 2026-11-19 with no notice.

## 1. Rules (final text, for DESIGN-REGISTRY.md section 8)

One row for each rule. The text is in ASD-STE100.

| Rule | Text |
| --- | --- |
| R-EM1 | A repository whose `repo_checks.fail_count` is 12 or more is a fault (R-PU37 row 4, Design Q661). The Worker reads it from `repo_checks` at each check. It clears when the repository passes (`fail_count` 0). |
| R-EM2 | An index job that the shared flow refuses with a 4xx problem is a fault (R-PU45 "Refusals"). The consumer writes one row in the table `faults` with the kind `refused`, in the same step as its warn log line. The mail shows the ids and the problem `type` as the reason. The row clears after a mail that lists it was sent. |
| R-EM3 | A message of the dead-letter queue is a fault (R-PU45). The consumer writes one row in the table `faults` with the kind `dead`, in the same step as its error log line. The mail shows the ids, the event and the action. The row clears after a mail that lists it was sent. The same message again changes the same row (`count` + 1, `last_at`). |
| R-EM4 | A failed log step is a fault of the log (R-SG7). `LogWriter.run!` writes a row with the kind `log`. The next ok run of the job deletes the rows of that kind, before the check of the facts. |
| R-EM5 | A failed run of a cron job is a fault of the cron. A run that gives `Err` writes a row with the kind `cron` and the cron expression as its key. The next ok run of that job deletes its row. A run that traps is not recorded (R-PU37 row 2: a reconcile run that has failed rows is still `Done`). |
| R-EM6 | A log checkpoint that is behind the D1 log for MORE than 30 min is a fault of the log. The lag is the age of the oldest leaf above the checkpoint size. It clears when the checkpoint has caught up. |
| R-EM7 | The Worker checks the faults at the end of each run of the 5 min log cron (`LogStep.cron`), after the log step, and sends at most one mail in a run. Two times are kept in the table `alert_sent` (`digest` and `fault`). A fault of the log or of a cron (R-EM4 to R-EM6) is mailed at once when the time `fault` is missing or 24 h old or more, also when a digest went out a minute ago. Else, a digest goes when any fault is there and the time `digest` is missing or 24 h old or more. The mail at once lists all faults and sets both times. A fault of R-EM1 to R-EM3 alone never goes at once. A failed send changes no time and no row. The next run tries again. It writes one error log line. |
| R-EM8 | The address is the secret `ALERT_TO` (`wrangler secret put ALERT_TO`). It is never in the repository and never in a log line. The sender is `alerts@roc-talon.org`. A missing setting, an empty text or a text with no `@` sends nothing and writes one warn log line in each run. |
| R-EM9 | A mail lists at most 20 items of each kind, then `  and N more`. It has ids only, never a name of a repository (R-PU32). The text is in section 4. |

## 2. Answers of the user (Design Q666)

All 9 proposals of the first round are accepted.

| # | Question | Answer |
| --- | --- | --- |
| Q280-1 | Where are the facts stored? | Table `faults(kind, key, first_at, last_at, count, detail)`, primary key `(kind, key)`. Writers: the dead-letter consumer, the refusal path of the index job, the log step and the crons. |
| Q280-2 | Where is the time of the last mail? | Table `alert_sent(channel, at)` with the channels `digest` and `fault`. |
| Q280-3 | Which cron checks? | The 5 min log cron, after its step. |
| Q280-4 | The text of the mail. | Section 4. |
| Q280-5 | What is "a day"? | Rolling: 24 h old or more opens the gate (exactly 24 h is enough). |
| Q280-6 | Does a fault repeat? Does the mail at once count as the digest? | The mail at once goes when the time `fault` is missing or 24 h old or more. It lists everything and sets both times. |
| Q280-7 | How many items? | 20 for each kind, then `and N more`. |
| Q280-8 | Setting name, sender, missing setting. | Secret `ALERT_TO`. Sender `alerts@roc-talon.org`. No valid address: no mail and one warn line in each run. |
| Q280-9 | When does a fault clear? | `refused` and `dead`: after a mail reported them. `Failing` and `Behind`: with their state. A log or cron fault: at the next ok run. |

## 3. Design of the functions (pure, `worker/lib/Alert.roc`)

```mermaid
flowchart LR
    D1[("repo_checks, faults, alert_sent")] --> F["Alert.facts, Alert.last"]
    L[("leaf above the checkpoint")] --> G["Alert.lag_ms"] --> F
    F --> P["Alert.plan(facts, now, last)"]
    P -->|"None"| X["no mail"]
    P -->|"Daily or Now"| M["Alert.mail(plan, facts)"]
    M --> B["ALERT binding send!"]
    B -->|"ok"| A["Alert.after_send, stamp_sql, clear_sql"]
    B -->|"error"| E["error log line, nothing changes"]
```

| Function | Signature | Rule | What it decides |
| --- | --- | --- | --- |
| `failing_sql` | `() -> Str` | R-EM1 | The read of `repo_checks` with `fail_count >= 12`, id as text, `ORDER BY repo` |
| `faults_sql` | `() -> Str` | R-EM2 to R-EM5 | The read of `faults` |
| `facts` | `List(Row), List(Str), U64 -> Facts` | R-EM1 to R-EM6 | The facts from the rows, the failing ids and the lag |
| `lag_ms` | `U64, Try(I64, _) -> U64` | R-EM6 | The age of the oldest leaf above the checkpoint |
| `kinds` | `Facts -> List(Kind)` | R-EM1 to R-EM6 | The faults, in the order of `Kind`. `Behind` for a lag over 30 min (strict) |
| `plan` | `Facts, U64, Last -> Plan` | R-EM7 | `None`, `Daily` or `Now` |
| `mail` | `Plan, Facts -> { subject, body }` | R-EM2, R-EM9 | The text (TW24 proposal, section 4) |
| `target` | `Try(Str, _) -> Try(Str, [Off])` | R-EM8 | The address or `Off` |
| `after_send` | `Last, Plan, U64, Bool -> Last` | R-EM7 | The new times |
| `stamps_sql`, `last`, `stamp_sql` | | R-EM7 | Read, map and upsert of `alert_sent` |
| `record_sql`, `resolve_sql`, `clear_sql` | | R-EM2 to R-EM5 | Upsert, delete by kind, delete after a mail |

The shape of the rows of `faults` is a proposal (TW24):

| Kind | Key | Detail |
| --- | --- | --- |
| `refused` | `<repository_id>/<release_id>` (GitHub ids as text) | the problem `type` |
| `dead` | `<repository_id>/<release_id>` | `<event> <action>` |
| `log` | `step` | the error text |
| `cron` | the cron expression | the error text |

### Migration 0006 (code step, not written here)

`sql/0006_alert.sql` (0006 is slice 268): `faults(kind TEXT NOT NULL, key TEXT NOT NULL, first_at INTEGER NOT NULL, last_at INTEGER NOT NULL, count INTEGER NOT NULL, detail TEXT NOT NULL, PRIMARY KEY (kind, key)) STRICT` and `alert_sent(channel TEXT PRIMARY KEY, at INTEGER NOT NULL) STRICT`. The W2 cases seed these tables, so they fail until the migration is there.

### The binding and the effects (code step)

| Part | Text |
| --- | --- |
| Binding | `[[send_email]] name = "ALERT"` in `worker/wrangler.toml`, with no `destination_address`. `Email.binding("ALERT")`, declared in `main.roc` (`Email.declare`). Call: `Email.send!(binding, { from, to: [address], subject, text })`. |
| Setting | Secret `ALERT_TO`, read with `Env.secret!`. |
| Log lines (TW24 proposal) | `Log.warn!("alert off", {})` when there is no address. `Log.error!("alert send failed", { error })` when a send fails. |
| Flow | In `LogWriter.run!`: the step, then record or resolve the fault of the log, then read `repo_checks`, `faults`, `alert_sent`, the lag; `plan`; `target`; `mail`; `send!`; then `after_send` and the writes (`stamp_sql`, `clear_sql` with the clock of the read). |

## 4. Text of the mail (proposal, TW24, accepted or changed at the review)

Subject: `[talon-registry] digest: ` (plan `Daily`) or `[talon-registry] fault: ` (plan `Now`), then the parts in the order of `Kind`, joined with `, `.

| Kind | Subject part | Body block |
| --- | --- | --- |
| Failing | `failing N` | `failing repos (12 or more failures in a row): N`, then `  repo <id>` for each |
| Refused | `refused N` | `refused index jobs: N`, then `  repo <id> release <id>: <reason>` |
| Dead | `dead N` | `dead index jobs: N`, then `  repo <id> release <id> <event> <action>` |
| LogStep | `log step failed` | `log step failed` |
| Cron | `cron failed` | `cron run failed` |
| Behind | `log behind M min` | `log checkpoint behind: M min` (M rounded down) |

Both plans list every fault that is there. A kind lists at most 20 items, then `  and N more`. The body ends with a newline.

## 5. Setup steps of the user (before any deploy)

| Step | Where | Check |
| --- | --- | --- |
| 1 | Cloudflare dashboard, zone `roc-talon.org`, Email, Email Routing: enable it | The zone shows Email Routing as enabled |
| 2 | Email Routing, Destination addresses: add the address and click the link in the verification mail | The address shows "Verified" |
| 3 | `wrangler secret put ALERT_TO` with that address (also for the bench Worker, if it sends) | `wrangler secret list` shows `ALERT_TO` (never print the value) |
| 4 | The first deploy sends nothing until a fault is there. One W3 check with a throwaway fault (code slice) | One mail arrives |

An unverified address makes `send` fail: the Worker logs the error and tries again at the next run.

## 6. Test harness for the fake email (done in this round)

Probe: `research/slice-280/probe.mjs` (no real mail). Result: `startApp` (`.roc-cfw/test.mjs`) has no local form for the kind `email`. The shim also checks the raw env before `hooks.js` runs, and it needs a `send` function in `env.ALERT`. A Miniflare `send-email` binding has no `send` there, and a value of the option `bindings` is only data (both give "env.ALERT is not a send_email binding"). So `run.mjs` gives ALERT as a queue producer through `miniflareOptions.queueProducers` (it has `send`, nothing is sent to it), and `hooks.js` puts the fake over it. No platform change is needed.

| Part | File | What |
| --- | --- | --- |
| Entry `[[send_email]] name = "ALERT"` | `worker/tests/wrangler-test.toml` | Names the binding (no `destination_address`) |
| ALERT in the raw env | `worker/tests/run.mjs` (`startEntry`) | A queue producer named ALERT, only when the app declares ALERT; INDEX is named again because the option replaces the list |
| Fake `env.ALERT.send` | `worker/tests/hooks.js` (part 5) | Records `{ from, to, subject, text, ok }` and gives `{ messageId }`. The setting `TEST_ALERT_FAIL_SENDS` ("N") rejects the first N sends. Paths `/__test/mails` (read and clear) and `/__test/mail` (a send through the fake). `/__test/arm` resets it. |
| `expect/mails.jsonl` | `worker/tests/run.mjs` | One subset object per call, in order, the exact count (an empty file: no call). The list is cleared before a case that uses it. |
| Self-test | `worker/tests/cases/runner/r-em-mail-hooks` | The fake and the file, with no Roc code |

## 7. Tests

### W0: `worker/tests/unit/AlertTest.roc` (imported in `w0.roc`)

All fail with `crash "todo"`. Mark P: a proposal of text or name.

| # | Test | Rule | Red reason |
| --- | --- | --- | --- |
| 1 | `failing_sql` words, limit 12 | R-EM1 | stub |
| 2 | `kinds`: each fact, the order | R-EM1 to R-EM6 | stub |
| 3 | `kinds`: 30 min strict | R-EM6 | stub |
| 4 | `plan`: no fault is `None` | R-EM7 | stub |
| 5 | `plan`: digest gate (never, 1 h, 25 h) | R-EM7 | stub |
| 6 | `plan`: log or cron fault is `Now` after a digest 1 min ago | R-EM4 to R-EM7 | stub |
| 7 | `plan`: `Failing`, `Refused`, `Dead` never `Now` | R-EM7 | stub |
| 8 | `plan`: log fault with a daily kind is `Now` | R-EM7 | stub |
| 9 | `plan`: the edge of exactly 24 h, both gates | R-EM7 | stub |
| 10 | `plan`: a fault repeats only after 24 h; the stamps are separate | R-EM7 | stub |
| 11 | `plan`: digest with a recent fault mail | R-EM7 | stub |
| 12 | `faults_sql` | R-EM2 to R-EM5 | stub |
| 13 | `facts` from the rows (P: kinds, key and detail shapes) | R-EM1 to R-EM5 | stub |
| 14 | `lag_ms` | R-EM6 | stub |
| 15 | `record_sql` (upsert, `first_at` kept, `count` + 1) | R-EM2, R-EM3 | stub |
| 16 | `resolve_sql` (by kind) | R-EM4, R-EM5 | stub |
| 17 | `clear_sql` (`refused` and `dead` only, `last_at <= ?1`) | R-EM2, R-EM3 | stub |
| 18 | `stamps_sql`, `last`, `stamp_sql` | R-EM7 | stub |
| 19 | `mail`: subject of `Daily` (P) | R-EM2 | stub |
| 20 | `mail`: subject of `Now`, minutes of `Behind` (P) | R-EM6 | stub |
| 21 | `mail`: full body for both plans (P) | R-EM2, R-EM9 | stub |
| 22 | `mail`: 20 items and `and 5 more` (P) | R-EM9 | stub |
| 23 | `target` (P: shape) | R-EM8 | stub |
| 24 | `after_send` | R-EM7 | stub |
| 25 | `resolve_key_sql`: delete by kind and key (an ok daily run keeps the fault row of the reconcile) | R-EM5 | stub |

### W1: `sql/tests/cases/schema/s1-tables/expect.tsv` lists `faults` (6 columns, key `kind, key`) and `alert_sent` (2 columns, key `channel`) of `sql/0006_alert.sql`.

### W2: `worker/tests/cases/alert/` (red until migration 0006 and the code)

| Case | Rule | What it checks | Red reason |
| --- | --- | --- | --- |
| `em7-digest-after-24h` | R-EM1, R-EM7 | `fail_count` 12, last digest 25 h old: one digest with the exact text; the stamp is the clock | no mail, no table |
| `em1-digest-limit-12` | R-EM1 | 11 is no fault; 12 and 300 are, in `repo` order | no mail |
| `em4-fault-at-once-log-step` | R-EM4, R-EM7 | bad `LOG_KEY`: a mail at once, though the digest went 1 h ago; both times set; the `log` row stays | no mail |
| `em7-no-second-mail-24h` | R-EM7 | 4 runs: mail, none, none, mail at exactly 24 h | no mail |
| `em8-no-address` | R-EM8 | no `ALERT_TO`: no mail, no stamp, one warn line for each run | no warn line |
| `em8-bad-address` | R-EM8 | `ALERT_TO` with no `@`: the same | no warn line |
| `em7-send-failure-keeps-stamps` | R-EM7 | first send refused: error line, no stamp; the next run sends | no mail |
| `em2-refused-in-digest-and-clears` | R-EM2, R-EM3, R-EM7 | refused and dead rows in the digest with the reason; the rows are gone after | no mail |
| `em2-failed-send-keeps-fault-rows` | R-EM2, R-EM7 | a failed send keeps the `refused` row and the stamps | no row read |
| `em4-log-fault-clears-at-ok-run` | R-EM4 | an old `log` row: an ok run deletes it before the check, so no mail | the row stays |
| `em5-daily-ok-keeps-reconcile-fault` | R-EM5 | an ok daily run deletes its own `cron` row only; the reconcile row stays; no mail | the row stays or both go |
| `em3-dead-letter-recorded` | R-EM3 | the dead-letter consumer writes the `dead` row; the same message again: `count` 2 | no row |
| `em2-refused-recorded` | R-EM2 | the refusal path writes the `refused` row; a retry writes none | no row |

Not in W2: `Behind` (a lag over 30 min cannot occur after an ok step in one run; W0 covers it), a failed cron run of the daily job (it gives `Ok` also when a step fails, Q344), and the 20 item cap (W0).

Revert checks for the code step (only these): (a) `Behind` with `>=` fails W0 test 3. (b) `Now` that depends on `last.digest` fails W0 test 6 and `em4-fault-at-once-log-step`. (c) stamps set after a failed send fail `em7-send-failure-keeps-stamps`. (d) `clear_sql` before the send fails `em2-failed-send-keeps-fault-rows`. (e) the check before the resolve fails `em4-log-fault-clears-at-ok-run`.

## 8. Out of scope

A second channel (Slack, webhook), a tail Worker, Logpush, an alert for billing, a mail for a trap of the Worker itself (not recorded, R-EM5), a reply or an unsubscribe flow, a bounce handler.

## 9. Disputes (from the code agent)

None yet.

## 10. Verify results

See the report of the test agent for the red run.
