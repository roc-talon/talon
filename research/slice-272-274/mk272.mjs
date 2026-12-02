import { mkdirSync, writeFileSync, readFileSync, rmSync } from 'node:fs';
import { join } from 'node:path';
const root = '/home/george/dev/Karakatiza666/talon/worker/tests/cases';
const pu = join(root, 'reconcile/pu23-pages');
const seedAll = readFileSync(join(pu, 'seed.sql'), 'utf8').split('\n');
const seedTwo = seedAll.filter((l) => l && !/338250518579415267|3736910625459816468|-2658770475416511001|acme\/many|INTO provenance \(release, via, claims, time\) VALUES \(4,/.test(l)).join('\n') + '\n';
const repoJson = readFileSync(join(pu, 'github/api.github.com/repositories/600'), 'utf8');
const H = { h1: '4vJ9JU1bJJE96FWSJKvHsmmFADCg4gpZQff4P3bkLKi', h2: '8qbHbw2BbbTHBW1sbeqakYXVKRQM8Ne7pLK7m6CVfeR', h3: 'CktRuQ2mttgRGkXJtyksdKHjUdc2C4TgDzyB98oEzy8', h5: 'LbUiWL3xVV8hTFYBVdbTNrpDo41NKS6o3LHHuDzjfcY', h6: 'QWmroo4YnnMqYW3cnxWkFdaTxGD3P7vMSzwMHGbUzwF' };
const item = (id, tag, hash, name = 'acme/two') => `{"url":"https://api.github.com/repos/${name}/releases/${id}","id":${id},"tag_name":"${tag}","target_commitish":"main","name":null,"draft":false,"prerelease":false,"created_at":"2026-10-20T12:00:00Z","published_at":"2026-10-20T12:00:00Z","author":{"login":"someone","id":5},"assets":[{"id":1,"name":"${hash}.tar.zst","label":null,"content_type":"application/octet-stream","state":"uploaded","size":10,"digest":null}],"body":null}`;
const L = 'https://api.github.com/repos/acme/two/releases?per_page=';
const link = (n, rel, per) => `<https://api.github.com/repositories/600/releases?per_page=${per}&page=${n}>; rel="${rel}"`;
const msg = (id) => ({ body: { event: 'poll', action: 'published', installation_id: 0, repository_id: 600, release_id: id, repository_ids: [] }, delay_s: 0 });
const T = 1767225600000;
const w = (p, s) => { mkdirSync(join(p, '..'), { recursive: true }); writeFileSync(p, s); };
const gh = (d, path) => join(d, 'github/api.github.com', path);

// a file of the fake with a meta, a body, or a made body
function route(d, path, { body = '[]', meta, gen } = {}) {
  w(gh(d, path), body);
  if (meta) w(gh(d, path) + '.meta.json', JSON.stringify(meta));
  if (gen) w(gh(d, path) + '.gen.json', JSON.stringify(gen));
}
const pad = (items, bytes) => { // a made list: the first item holds the pad in its body member
  const first = items[0].replace('"body":null', '"body":"');
  return { kind: 'text-pad', prefix: '[' + first, fill: 'a', suffix: '"}' + items.slice(1).map((i) => ',' + i).join('') + ']', bytes };
};
const big = (path, d, bytes, items, meta) => route(d, path, { meta, gen: pad(items, bytes) });
const MIB8P1 = 8388609;

function mk(name, { rules, notes, fail = 0, etag = 'W/"old"', setup, expect, repo, logsNot }) {
  const d = join(root, 'reconcile', name);
  rmSync(d, { recursive: true, force: true });
  w(join(d, 'rules'), rules + '\n');
  w(join(d, 'notes.txt'), notes + '\n');
  w(join(d, 'settings.json'), '{}');
  w(join(d, 'timeout'), '90\n');
  w(join(d, 'requests.jsonl'), `{"cron":"*/5 * * * *","time":${T},"now":${T}}\n`);
  w(join(d, 'seed.sql'), seedTwo.replace(`'W/"old"', 1767000000000, 1767225480000, 0, 0)`, `'${etag}', 1767000000000, 1767225480000, ${fail}, 0)`));
  if (repo) repo(d); else route(d, 'repositories/600', { body: repoJson });
  setup(d);
  if (logsNot) w(join(d, 'expect/logs-not'), logsNot.join('\n') + '\n');
  const e = (f, s) => w(join(d, 'expect', f), s);
  const r = expect;
  e('responses.jsonl', JSON.stringify({ status: 200, json: { outcome: 'ok' }, queue_sent: r.queue }) + '\n');
  e('github.log', ['GET https://api.github.com/repositories/600', ...r.log.map((u) => 'GET ' + u)].join('\n') + '\n');
  e('d1-calls', '2\n');
  e('db.tsv', `@ SELECT n.value, c.etag, c.repo_etag, c.checked_at, c.next_check_at, c.fail_count, c.app_installed FROM repo_checks c JOIN names n ON n.id = c.repo ORDER BY n.value\n${r.check}\n@ SELECT r.log_index, n.value, r.tag, r.withdrawn, r.withdrawn_at FROM releases r JOIN names n ON n.id = r.repo ORDER BY r.log_index\n${r.rows.join('\n')}\n`);
  if (r.logs) e('logs.jsonl', r.logs.map((x) => JSON.stringify(x)).join('\n') + '\n');
}
const same = ['1\tacme/two\t1.0.0\t\\N\t\\N', '2\tacme/two\t2.0.0\t\\N\t\\N', '3\tacme/two\t3.0.0\t\\N\t\\N'];
const failRow = (n, etag = 'W/"old"') => `acme/two\t${etag}\t\\N\t1767000000000\t${T + Math.min(3600000, 300000 * 2 ** (n - 1))}\t${n}\t0`;
const failLog = (n) => [{ level: 'warn', msg: 'reconcile row failed', job: 'reconcile', repository_id: 600, fail_count: n }];
const base4 = [item(9001, '1.0.0', H.h1), item(9002, '2.0.0', H.h2), item(9004, '4.0.0', H.h5)];

mk('r272a-over-1mib', {
  rules: 'R-PU23 R-PU37 R-PU17 R-PU21',
  notes: '272 (a): the list at per_page=100 is 1,426,684 bytes (the size of the live list of roc-blueprint), over the 1 MiB of Body.default_max and under the text limit of 8 MiB. ONE page, so the etag W/"big" is stored. 3.0.0 is not in the list: deleted. 4.0.0 is a new candidate: ONE message. The row passes (fail_count 0). Red today: Http.send! reads the body to Body.default_max (1 MiB) and gives TooLarge, which GithubRead.send! maps to NoAnswer: the row fails (the release list read failed: NoAnswer, fail_count 1, no message).',
  setup: (d) => big('repos/acme/two/releases%3Fper_page=100', d, 1426684, base4, { headers: { etag: 'W/"big"' }, require: { 'if-none-match': 'W/"old"' } }),
  expect: { queue: [msg(9004)], log: [L + '100'], check: `acme/two\tW/"big"\t\\N\t${T}\t${T + 3600000}\t0\t0`, rows: same.slice(0, 2).concat([`3\tacme/two\t3.0.0\tdeleted\t${T}`]) },
});

const p10a = [item(9001, '1.0.0', H.h1), item(9004, '4.0.0', H.h5)];
const p10b = [item(9002, '2.0.0', H.h2), item(9005, '5.0.0', H.h6), item(9001, '1.0.0', H.h1)];
const small = (d, n, items, more, meta2 = {}) => route(d, `repos/acme/two/releases%3Fper_page=10${n > 1 ? '&page=' + n : ''}`, { body: '[' + items.join(',') + ']', meta: { headers: { etag: `W/"s${n}"`, ...(more ? { link: link(n + 1, 'next', 10) + ', ' + link(n + 1, 'last', 10) } : {}) }, ...meta2 } });
const over100 = (d) => big('repos/acme/two/releases%3Fper_page=100', d, MIB8P1, base4, { headers: { etag: 'W/"big"' }, require: { 'if-none-match': 'W/"old"' } });

mk('r272b-fallback', {
  rules: 'R-PU23 R-PU37 R-PU17 R-PU21',
  notes: '272 (b), (c): page 1 at per_page=100 is 8 MiB + 1 byte: TooLarge. The row is read again from page 1 at per_page=10 (2 pages, no if-none-match on page 2). The log has NO page of per_page=100 after page 1 and no mix of the 2 sizes. The pages are one list (9001 comes 2 times, once). 3.0.0 is on no page: deleted. ONE message for 4.0.0 (9004) and ONE for 5.0.0 (9005). More than one page: etag NULL (R-PU23). fail_count 0. Red today: the row fails on page 1 at 100 (NoAnswer) and the log has no read at per_page=10.',
  setup: (d) => { over100(d); small(d, 1, p10a, true, { require: { 'if-none-match': null } }); small(d, 2, p10b, false, { require: { 'if-none-match': null } }); },
  expect: { queue: [msg(9004), msg(9005)], log: [L + '100', L + '10', L + '10&page=2'], check: `acme/two\t\\N\t\\N\t${T}\t${T + 3600000}\t0\t0`, rows: same.slice(0, 2).concat([`3\tacme/two\t3.0.0\tdeleted\t${T}`]) },
});

mk('r272c-fallback-too-large', {
  rules: 'R-PU23 R-PU37',
  notes: '272 (b): page 1 at 100 is over 8 MiB, and page 1 at per_page=10 is over 8 MiB too: the row fails (fail_count 1, the old etag stays, backoff 5 min). NO change to any release row, no message. 3 reads only.',
  setup: (d) => { over100(d); big('repos/acme/two/releases%3Fper_page=10', d, MIB8P1, p10a, { headers: { etag: 'W/"s1"' } }); },
  expect: { queue: [], log: [L + '100', L + '10'], check: failRow(1), rows: same, logs: failLog(1) },
});

const page1of2 = (d) => route(d, 'repos/acme/two/releases%3Fper_page=100', { body: '[' + [item(9001, '1.0.0', H.h1), item(9004, '4.0.0', H.h5)].join(',') + ']', meta: { headers: { etag: 'W/"p1"', link: link(2, 'next', 100) + ', ' + link(2, 'last', 100) }, require: { 'if-none-match': 'W/"old"' } } });

mk('r272d-page2-status', {
  rules: 'R-PU23 R-PU37 R-PU17 R-PU21',
  notes: '272 (c) PAGING SAFETY: page 1 (per_page=100, 2 pages) has a new candidate (4.0.0) and has no 3.0.0; page 2 answers status 502. The row fails with NO change: 3.0.0 must not become deleted (a tag that is on page 2 would look deleted), no message, the etag W/"old" stays. fail_count 1.',
  setup: (d) => { page1of2(d); route(d, 'repos/acme/two/releases%3Fper_page=100&page=2', { body: '{"message":"Server Error"}', meta: { status: 502 } }); },
  expect: { queue: [], log: [L + '100', L + '100&page=2'], check: failRow(1), rows: same, logs: failLog(1) },
});

mk('r272e-page2-bad-body', {
  rules: 'R-PU23 R-PU37 R-PU17 R-PU21',
  notes: '272 (c) PAGING SAFETY: as r272d, but page 2 answers 200 with a body that is not a list of releases. The row fails with NO change (3.0.0 not deleted), no message, the etag stays. fail_count 1.',
  setup: (d) => { page1of2(d); route(d, 'repos/acme/two/releases%3Fper_page=100&page=2', { body: 'this is not json' }); },
  expect: { queue: [], log: [L + '100', L + '100&page=2'], check: failRow(1), rows: same, logs: failLog(1) },
});

mk('r272f-fallback-page2-too-large', {
  rules: 'R-PU23 R-PU37 R-PU17 R-PU21',
  notes: '272 (c): page 1 at 100 is over 8 MiB. In the fallback, page 1 (per_page=10) is good, with a next page and a new candidate; page 2 (per_page=10) is over 8 MiB: the row fails with NO change (3.0.0 not deleted), no message, the etag stays, fail_count 1. A page over the limit in the fallback fails the row: no second fallback.',
  setup: (d) => { over100(d); small(d, 1, p10a, true); big('repos/acme/two/releases%3Fper_page=10&page=2', d, MIB8P1, p10b, { headers: { etag: 'W/"s2"' }, require: { 'if-none-match': null } }); },
  expect: { queue: [], log: [L + '100', L + '10', L + '10&page=2'], check: failRow(1), rows: same, logs: failLog(1) },
});

mk('r272g-visible-12th', {
  rules: 'R-PU37',
  notes: '272 (f): the row has fail_count 11 and fails again (status 502 for the list): the 12th failure. The Worker writes ONE log line at the level error with the job, the repository_id and fail_count 12, IN PLACE OF the warn line (user answer Q-272-3: no warn line at the 12th; the count 12 is a first guess; the text of msg is not pinned). The next check is now + the interval (the backoff is over the cap).',
  fail: 11,
  setup: (d) => route(d, 'repos/acme/two/releases%3Fper_page=100', { body: '{"message":"Server Error"}', meta: { status: 502 } }),
  expect: { queue: [], log: [L + '100'], check: failRow(12), rows: same, logs: [{ level: 'error', job: 'reconcile', repository_id: 600, fail_count: 12 }] },
  logsNot: ['"level":"warn"'],
});

// ---- answers of the user, 2026-12-02 ----
const page2big = (d) => big('repos/acme/two/releases%3Fper_page=100&page=2', d, MIB8P1, p10b, { headers: { etag: 'W/"p2"' }, require: { 'if-none-match': null } });
const passRows = same.slice(0, 2).concat([`3\tacme/two\t3.0.0\tdeleted\t${T}`]);

mk('r272j-page2-too-large-fallback', {
  rules: 'R-PU23 R-PU37 R-PU17 R-PU21',
  notes: 'Q-272-1: page 1 at 100 is good and has a next page; page 2 at 100 is over 8 MiB: the fallback starts from page 1 at per_page=10 (as for page 1). The pages at 100 are dropped (no mix of sizes). 2 pages at 10: 3.0.0 deleted, 2 messages (9004, 9005), etag NULL. Red today: page 2 at 100 gives NoAnswer, the row fails and the log has no read at per_page=10.',
  setup: (d) => { page1of2(d); page2big(d); small(d, 1, p10a, true, { require: { 'if-none-match': null } }); small(d, 2, p10b, false, { require: { 'if-none-match': null } }); },
  expect: { queue: [msg(9004), msg(9005)], log: [L + '100', L + '100&page=2', L + '10', L + '10&page=2'], check: `acme/two\t\\N\t\\N\t${T}\t${T + 3600000}\t0\t0`, rows: passRows },
});

mk('r272k-fallback-one-page', {
  rules: 'R-PU23 R-PU37 R-PU17 R-PU21',
  notes: 'Q-272-2: page 1 at 100 is over 8 MiB; the fallback has ONE page (no Link header) that answers with an etag W/"s1". A fallback read of any page count stores etag NULL (the etag is of another URL). Page 1 at 10 sends NO if-none-match (the case requires it). 3.0.0 deleted, 1 message (9004). Red today: the row fails at page 1 at 100 (NoAnswer).',
  setup: (d) => { over100(d); small(d, 1, base4, false, { require: { 'if-none-match': null } }); },
  expect: { queue: [msg(9004)], log: [L + '100', L + '10'], check: `acme/two\t\\N\t\\N\t${T}\t${T + 3600000}\t0\t0`, rows: passRows },
});

mk('r272l-visible-13th', {
  rules: 'R-PU37',
  notes: 'Q-272-3: every failure from the 12th logs one error line in place of the warn line. The row has fail_count 12 and fails again (status 502): the 13th failure logs error with fail_count 13, and no warn line. Next check: now + the interval. Red today: only a warn line.',
  fail: 12,
  setup: (d) => route(d, 'repos/acme/two/releases%3Fper_page=100', { body: '{"message":"Server Error"}', meta: { status: 502 } }),
  expect: { queue: [], log: [L + '100'], check: failRow(13), rows: same, logs: [{ level: 'error', job: 'reconcile', repository_id: 600, fail_count: 13 }] },
  logsNot: ['"level":"warn"'],
});

mk('r272m-repo-read-1mib', {
  rules: 'R-PU23 R-PU31 R-PU37',
  notes: 'Q-272-4: the repository read by id (GET /repositories/600) is 1,300,000 bytes (a long description), over 1 MiB, under the one constant of 8 MiB for all GitHub reads. The list is small. The row passes: 3.0.0 deleted, 1 message (9004), list etag W/"x" stored, repo_etag NULL (the answer has no etag header). Red today: Http.send! gives TooLarge at 1 MiB, mapped to NoAnswer: the row fails (the repository read failed: NoAnswer).',
  repo: (d) => { const i = repoJson.indexOf('"description":null'); route(d, 'repositories/600', { gen: { kind: 'text-pad', prefix: repoJson.slice(0, i) + '"description":"', fill: 'a', suffix: '"' + repoJson.slice(i + '"description":null'.length), bytes: 1300000 } }); },
  setup: (d) => route(d, 'repos/acme/two/releases%3Fper_page=100', { body: '[' + base4.join(',') + ']', meta: { headers: { etag: 'W/"x"' }, require: { 'if-none-match': 'W/"old"' } } }),
  expect: { queue: [msg(9004)], log: [L + '100'], check: `acme/two\tW/"x"\t\\N\t${T}\t${T + 3600000}\t0\t0`, rows: passRows },
});
