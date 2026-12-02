// Slice 274 W2 cases (Design Q662, rewritten: a semver pre-release tag is a candidate, any other text after X.Y.Z is refused).
// Run after mk272.mjs (it copies the seed and the list files of reconcile/r272a-over-1mib).
import { mkdirSync, writeFileSync, readFileSync, rmSync, cpSync, existsSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
const root = '/home/george/dev/Karakatiza666/talon/worker/tests/cases';
const w = (p, s) => { mkdirSync(join(p, '..'), { recursive: true }); writeFileSync(p, s); };
const rd = (p) => readFileSync(p, 'utf8');
const T = 1767225600000;
const H = { h1: '4vJ9JU1bJJE96FWSJKvHsmmFADCg4gpZQff4P3bkLKi', h2: '8qbHbw2BbbTHBW1sbeqakYXVKRQM8Ne7pLK7m6CVfeR', h5: 'LbUiWL3xVV8hTFYBVdbTNrpDo41NKS6o3LHHuDzjfcY', h6: 'QWmroo4YnnMqYW3cnxWkFdaTxGD3P7vMSzwMHGbUzwF' };
const item = (id, tag, hash) => `{"url":"https://api.github.com/repos/acme/two/releases/${id}","id":${id},"tag_name":"${tag}","target_commitish":"main","name":null,"draft":false,"prerelease":false,"created_at":"2026-10-20T12:00:00Z","published_at":"2026-10-20T12:00:00Z","author":{"login":"someone","id":5},"assets":[{"id":1,"name":"${hash}.tar.zst","label":null,"content_type":"application/octet-stream","state":"uploaded","size":10,"digest":null}],"body":null}`;
const msg = (id) => ({ body: { event: 'poll', action: 'published', installation_id: 0, repository_id: 600, release_id: id, repository_ids: [] }, delay_s: 0 });
const KEY_ALPHA4 = '-9223090553287927337'; // R-IK5 key of 1.2.3-alpha4 (worker/tests/unit/VersionTest.roc)

// the seed of r272a with row 1 changed: its tag, its url, its version column and version_text
const seedFor = (tag, version = '-9223090561877999617', text = '') => {
  const src = rd(join(root, 'reconcile/r272a-over-1mib/seed.sql'));
  const out = src.replace(/(INSERT INTO releases \(log_index[^\n]*?VALUES \(1, \d+, )-9223090561877999617, '', ([^\n]*?)releases\/download\/1\.0\.0\/([^']*)', '1\.0\.0'/, `$1${version}, '${text}', $2releases/download/${tag}/$3', '${tag}'`);
  if (out === src) throw new Error('seed not changed');
  return out;
};

function reconcile(name, { rules, notes, seed, items, queue, row1, rows3 = true }) {
  const d = join(root, 'reconcile', name);
  rmSync(d, { recursive: true, force: true });
  cpSync(join(root, 'reconcile/r272a-over-1mib'), d, { recursive: true });
  rmSync(join(d, 'github/api.github.com/repos/acme/two/releases%3Fper_page=100.gen.json'));
  w(join(d, 'seed.sql'), seed);
  w(join(d, 'timeout'), '30\n');
  w(join(d, 'github/api.github.com/repos/acme/two/releases%3Fper_page=100'), '[' + items.join(',') + ']');
  w(join(d, 'rules'), rules + '\n');
  w(join(d, 'notes.txt'), notes + '\n');
  w(join(d, 'expect/responses.jsonl'), JSON.stringify({ status: 200, json: { outcome: 'ok' }, queue_sent: queue.map(msg) }) + '\n');
  w(join(d, 'expect/github.log'), 'GET https://api.github.com/repositories/600\nGET https://api.github.com/repos/acme/two/releases?per_page=100\n');
  w(join(d, 'expect/db.tsv'), `@ SELECT n.value, c.etag, c.repo_etag, c.checked_at, c.next_check_at, c.fail_count, c.app_installed FROM repo_checks c JOIN names n ON n.id = c.repo ORDER BY n.value\nacme/two\tW/"big"\t\\N\t${T}\t${T + 3600000}\t0\t0\n@ SELECT r.log_index, n.value, r.tag, r.withdrawn, r.withdrawn_at FROM releases r JOIN names n ON n.id = r.repo ORDER BY r.log_index\n${row1}\n2\tacme/two\t2.0.0\t\\N\t\\N\n3\tacme/two\t3.0.0\tdeleted\t${T}\n`);
  return d;
}

const lib = [item(9002, '2.0.0', H.h2)];
// leaf 170 of the live index: roc-lang/path 3.0.0-rc1, indexed as the final version 3.0.0 (version_text empty) in a group that has the suffix
reconcile('r274-suffix-row', {
  rules: 'R-DI5 R-PU6 R-PU17 R-PU23 R-PU37',
  notes: 'Design Q662. Row 1 has the tag 1.0.0-rc1 and an EMPTY version_text (an old row: indexed as the final version 1.0.0, as leaf 170 of roc-lang/path). The list has it as a FINAL release with the recorded asset. The reconcile withdraws the old row as prereleased at the clock AND the release is a candidate again as a pre-release (message 9001, new group). 3.0.0 is not in the list: deleted. 2.0.0 stays. 5.0.0-rc2 is a pre-release: a candidate (9005). core-6.0.0: a candidate (9006). 7.0.0_x and 8.0.0+meta: not candidates (no message). Order of the messages is the order of the list. Red today: row 1 is not withdrawn; 9001 is not sent (its tag is the tag of a row); 7.0.0_x and 8.0.0+meta may be sent.',
  seed: seedFor('1.0.0-rc1'),
  items: [item(9001, '1.0.0-rc1', H.h1), ...lib, item(9005, '5.0.0-rc2', H.h6), item(9006, 'core-6.0.0', H.h5), item(9007, '7.0.0_x', H.h5), item(9008, '8.0.0+meta', H.h6)],
  queue: [9001, 9005, 9006],
  row1: `1\tacme/two\t1.0.0-rc1\tprereleased\t${T}`,
});
reconcile('r274-suffix-keeps', {
  rules: 'R-DI5 R-PU6 R-PU17 R-PU23',
  notes: 'Design Q662. Row 1 (tag 1.0.0-rc1, empty version_text, an old row) has withdrawn = prereleased from a manual write (time 1767000001000, as a live write for leaf 170). The list has the release as final with the recorded asset. The value stays with its first time (Q339), and the release is a candidate again as a pre-release (message 9001). Today the reconcile CLEARS the value (a candidate with the recorded asset).',
  seed: seedFor('1.0.0-rc1') + "UPDATE releases SET withdrawn = 'prereleased', withdrawn_at = 1767000001000 WHERE log_index = 1;\n",
  items: [item(9001, '1.0.0-rc1', H.h1), ...lib],
  queue: [9001],
  row1: '1\tacme/two\t1.0.0-rc1\tprereleased\t1767000001000',
});
reconcile('r274-pre-current', {
  rules: 'R-DI5 R-PU6 R-PU17 R-PU23',
  notes: 'Design Q662. Row 1 is a pre-release row of the right group: tag 1.2.3-alpha4, version key of 1.2.3-alpha4, version_text 1.2.3-alpha4. The list has it final with the recorded asset. No change to row 1 and no message for it (its tag is the tag of a current row). GREEN today (a guard): the new rule must not withdraw or index it again.',
  seed: seedFor('1.2.3-alpha4', KEY_ALPHA4, '1.2.3-alpha4'),
  items: [item(9001, '1.2.3-alpha4', H.h1), ...lib],
  queue: [],
  row1: '1\tacme/two\t1.2.3-alpha4\t\\N\t\\N',
});

// ---- webhook ----
const wh = (name, { rules, notes, action, id, tag, hash, seed, tagRead, log, db, logsNot }) => {
  const d = join(root, 'webhook', name);
  rmSync(d, { recursive: true, force: true });
  w(join(d, 'rules'), rules + '\n');
  w(join(d, 'notes.txt'), notes + '\n');
  w(join(d, 'settings.json'), '{"GITHUB_WEBHOOK_SECRET":"test-webhook-secret"}');
  w(join(d, 'seed.sql'), seed);
  w(join(d, 'requests.jsonl'), JSON.stringify({ queue: 'talon-index', messages: [{ id: 'm1', attempts: 1, body: { event: 'release', action, installation_id: 0, repository_id: 600, release_id: id, repository_ids: [] } }] }) + '\n');
  w(join(d, 'github/api.github.com/repositories/600'), rd(join(root, 'reconcile/pu23-pages/github/api.github.com/repositories/600')));
  w(join(d, `github/api.github.com/repos/acme/two/releases/${id}`), item(id, tag, hash));
  if (tagRead) { w(join(d, `github/api.github.com/repos/acme/two/releases/tags/${tag}`), '{"message":"Not Found"}'); w(join(d, `github/api.github.com/repos/acme/two/releases/tags/${tag}.meta.json`), '{"status":404}'); }
  w(join(d, 'expect/responses.jsonl'), '{"outcome":"ok","acked":["m1"],"retried":[]}\n');
  w(join(d, 'expect/d1-calls'), '-\n');
  w(join(d, 'expect/github.log'), ['GET https://api.github.com/repositories/600', `GET https://api.github.com/repos/acme/two/releases/${id}`, ...(tagRead ? [`GET https://api.github.com/repos/acme/two/releases/tags/${tag}`] : [])].join('\n') + '\n');
  w(join(d, 'expect/db.tsv'), '@ SELECT r.log_index, n.value, r.tag, r.withdrawn, r.withdrawn_at FROM releases r JOIN names n ON n.id = r.repo ORDER BY r.log_index\n' + db + '@ SELECT (SELECT COUNT(*) FROM releases), (SELECT COUNT(*) FROM log), (SELECT COUNT(*) FROM provenance)\n3\t3\t3\n');
  if (logsNot) w(join(d, 'expect/logs-not'), logsNot + '\n');
};
const rest = '2\tacme/two\t2.0.0\t\\N\t\\N\n3\tacme/two\t3.0.0\t\\N\t\\N\n';
const old = (action) => ({
  rules: 'R-DI5 R-PU6 R-PU12 R-PU13 R-PU17',
  notes: `Design Q662: the action is ${action}. The release 9001 of acme/two is FINAL, has the tag 1.0.0-rc1 and the recorded asset of row 1, an OLD row (empty version_text, a final version in a suffix group). The job sets row 1 to prereleased AND goes on to index the release as a pre-release (the release by tag is read; here it answers 404, so the job ends with a refusal, which is acked). Red today: the job reads the release by tag and row 1 has no value (the tag read is the same, but the row is not withdrawn).`,
  action, id: 9001, tag: '1.0.0-rc1', hash: H.h1, seed: seedFor('1.0.0-rc1'), tagRead: true,
  db: `1\tacme/two\t1.0.0-rc1\tprereleased\t${T}\n` + rest,
});
wh('r274-suffix-release', old('published'));
wh('r274-suffix-edited', old('edited'));
wh('r274-suffix-no-row', {
  rules: 'R-DI5 R-PU6 R-PU12 R-PU13',
  notes: 'Design Q662: the release 9007 of acme/two is FINAL, has the tag 7.0.0_x (text after the run that is not a semver pre-release; no row has it) and one package asset. The job (published) writes nothing (3 releases, 3 log rows, 3 provenance rows, no value), reads no release by tag and no asset, writes NO log line of the index job and acks. Red today: the job reads the release by tag (no fake route, status 599) and fails.',
  action: 'published', id: 9007, tag: '7.0.0_x', hash: H.h5, seed: rd(join(root, 'reconcile/r272a-over-1mib/seed.sql')),
  db: '1\tacme/two\t1.0.0\t\\N\t\\N\n' + rest, logsNot: 'index job',
});

// the full index flow of a pre-release tag: pu13-index-new with the tag 1.2.3-alpha4 (group {v}, version 1.2.3-alpha4, the pre-release key)
{
  const src = join(root, 'webhook/pu13-index-new');
  const d = join(root, 'webhook/r274-pre-new');
  rmSync(d, { recursive: true, force: true });
  const tag = '1.2.3-alpha4';
  const copy = (from, to) => {
    for (const e of readdirSync(from)) {
      const f = join(from, e), name = e.replace('1.0.0', tag), t = join(to, name);
      if (statSync(f).isDirectory()) { mkdirSync(t, { recursive: true }); copy(f, t); }
      else { mkdirSync(to, { recursive: true }); const b = readFileSync(f); writeFileSync(t, /\.(zst|tar)$/.test(e) ? b : b.toString('utf8').replaceAll('1.0.0', tag)); }
    }
  };
  copy(src, d);
  rmSync(join(d, 'rules'), { force: true });
  w(join(d, 'rules'), 'R-DI5 R-PU6 R-PU12 R-PU13 R-PU15 R-IK5\n');
  w(join(d, 'notes.txt'), `Design Q662: as pu13-index-new, but the tag is ${tag}: a pre-release tag is a candidate. The leaf has the group github.com/Acme/Lib/releases/download/{v}/ (the pre-release is not in the group), the version ${tag}, and the release row has the pre-release key and version_text ${tag}. Red today: the group is {v}-alpha4 and the version is 1.2.3.\n`);
  w(join(d, 'expect/db.tsv'), rd(join(d, 'expect/db.tsv')) + `@ SELECT r.log_index, CAST(r.version AS TEXT), r.version_text FROM releases r ORDER BY r.log_index\n1\t${KEY_ALPHA4}\t${tag}\n`);
}
// the same in an ingest: request 1 of pu4-index-kinds with the tag 1.2.3-alpha4
{
  const src = join(root, 'ingest/pu4-index-kinds');
  const d = join(root, 'ingest/r274-pre-ingest');
  rmSync(d, { recursive: true, force: true });
  const tag = '1.2.3-alpha4';
  const files = ['github/api.github.com/repos/acme/roc-thing/%2F', 'github/api.github.com/repos/acme/roc-thing/releases/tags/1.2.0', 'github/github.com/acme/roc-thing/releases/download/1.2.0/7XLjywmoYDZJNNrjftyqesb2Vy3sAmsUCi2K4fYH7C2J.tar.zst', 'github/raw.githubusercontent.com/acme/roc-thing/1.2.0/.roc-version'];
  for (const f of files) for (const x of ['', '.meta.json']) {
    if (!existsSync(join(src, f + x))) continue;
    const b = readFileSync(join(src, f + x));
    const to = join(d, (f + x).replace('1.2.0', tag));
    mkdirSync(join(to, '..'), { recursive: true });
    writeFileSync(to, /\.zst$/.test(f + x) ? b : b.toString('utf8').replaceAll('1.2.0', tag));
  }
  const t = (s) => s.replaceAll('1.2.0', tag);
  w(join(d, 'requests.jsonl'), t(rd(join(src, 'requests.jsonl')).split('\n')[0]) + '\n');
  w(join(d, 'expect/responses.jsonl'), t(rd(join(src, 'expect/responses.jsonl')).split('\n')[0]) + '\n');
  w(join(d, 'expect/github.log'), t(rd(join(src, 'expect/github.log')).split('\n').slice(0, 4).join('\n')) + '\n');
  w(join(d, 'expect/d1-calls'), '2\n');
  w(join(d, 'rules'), 'R-AP68 R-PU6 R-DI5 R-IK5\n');
  w(join(d, 'notes.txt'), `1: Design Q662: request 1 of pu4-index-kinds with the tag ${tag}: 201 (a pre-release tag is a candidate), the group is {v} (the pre-release is not in the group), the version is ${tag}. Red today: the group is {v}-alpha4 and the version is 1.2.3.\n`);
}

// ---- refused URLs: ingest and publish, 422 at the URL rules ----
const hash = 'HC9DSdbmGx5JD46eh7PbaZ95QCW82L9JEYE2jh52Pa8U';
const tags = ['1.2.0+build', '1.2.3.4', '1.2.3_x', 'v1.2.3.beta', '1.2.0-', '3.0.0-rc1+build'];
const detail = (u) => `the url is not a GitHub release asset URL with a version and a hash (https://github.com/<owner>/<repo>/releases/download/<tag>/<hash>.tar.zst): ${u}`;
const url = (t) => `https://github.com/roc-lang/path/releases/download/${t}/${hash}.tar.zst`;
{
  const d = join(root, 'ingest/r274-suffix-url');
  rmSync(d, { recursive: true, force: true });
  w(join(d, 'rules'), 'R-DI5 R-PU6 R-PU34 R-AP68\n');
  w(join(d, 'notes.txt'), tags.map((t, i) => `${i + 1}: tag ${t}: text after X.Y.Z that is not a semver pre-release: 422 not-a-candidate at the URL rules, no D1 call, no GitHub call`).join('\n') + '\n');
  w(join(d, 'requests.jsonl'), tags.map((t) => JSON.stringify({ method: 'POST', path: '/v1/releases', json: { url: url(t) }, now: 1767225630000 })).join('\n') + '\n');
  w(join(d, 'expect/responses.jsonl'), tags.map((t) => JSON.stringify({ status: 422, problem: { type: '/errors/not-a-candidate', detail: detail(url(t)) } })).join('\n') + '\n');
  w(join(d, 'expect/d1-calls'), tags.map(() => '0').join('\n') + '\n');
  w(join(d, 'expect/github.log'), '');
}
{
  const d = join(root, 'publish/r274-suffix-url');
  rmSync(d, { recursive: true, force: true });
  w(join(d, 'rules'), 'R-DI5 R-PU6 R-AP75 R-PU34\n');
  w(join(d, 'notes.txt'), tags.map((t, i) => `${i + 1}: tag ${t}: 422 not-a-candidate at the URL rules, before the token check (the token is junk), no D1 call, no GitHub call`).join('\n') + '\n');
  cpSync(join(root, 'publish/tp3-claims-vs-url/settings.json'), join(d, 'settings.json'));
  cpSync(join(root, 'publish/tp3-claims-vs-url/tokens.json'), join(d, 'tokens.json'));
  w(join(d, 'requests.jsonl'), tags.map((t) => JSON.stringify({ method: 'POST', path: '/v1/releases', json: { url: url(t) }, token: 'junk', now: 1767225630000 })).join('\n') + '\n');
  w(join(d, 'expect/responses.jsonl'), tags.map((t) => JSON.stringify({ status: 422, problem: { type: '/errors/not-a-candidate', detail: detail(url(t)) } })).join('\n') + '\n');
  w(join(d, 'expect/d1-calls'), tags.map(() => '0').join('\n') + '\n');
  w(join(d, 'expect/github.log'), '');
}
