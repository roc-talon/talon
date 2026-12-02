import { mkdirSync, writeFileSync, readFileSync, rmSync, cpSync, existsSync } from 'node:fs';
import { join } from 'node:path';
const root = '/home/george/dev/Karakatiza666/talon/worker/tests/cases';
const w = (p, s) => { mkdirSync(join(p, '..'), { recursive: true }); writeFileSync(p, s); };
const rd = (p) => readFileSync(p, 'utf8');
const T = 1767225600000;

// ---- 272 (e): a release read (by id, by tag) over 1 MiB: 700 assets are about 1.3 MB (one real release of roc-blueprint has 71 assets and 128,508 bytes) ----
// webhook: a copy of pu13-index-new with the 2 release reads made big
{
  const src = join(root, 'webhook/pu13-index-new');
  const d = join(root, 'webhook/r272h-release-1mib');
  rmSync(d, { recursive: true, force: true });
  cpSync(src, d, { recursive: true });
  const base = JSON.parse(rd(join(src, 'github/api.github.com/repos/Acme/Lib/releases/9001')));
  const text = JSON.stringify(base).replace('"body":null', '"body":"');
  const gen = { kind: 'text-pad', prefix: text.slice(0, text.indexOf('"body":"') + 8), fill: 'a', suffix: '"}', bytes: 1300000 };
  for (const f of ['releases/9001', 'releases/tags/1.0.0']) w(join(d, 'github/api.github.com/repos/Acme/Lib', f + '.gen.json'), JSON.stringify(gen));
  w(join(d, 'rules'), 'R-PU11 R-PU12 R-PU13 R-PU15 R-PU31 R-PU23\n');
  w(join(d, 'notes.txt'), '272 (e): as pu13-index-new, but the release by id (9001) and the release by tag are each 1,300,000 bytes (about 700 assets or a long body; one real release of roc-blueprint has 71 assets and 128,508 bytes, so 1 MiB is about 580 assets, and GitHub allows 1000). Over 1 MiB (Body.default_max), under 8 MiB. The job reads both, indexes the release and acks, as pu13-index-new. Red today: Http.send! gives TooLarge at 1 MiB and GithubRead.send! maps it to NoAnswer ("the release read failed: NoAnswer"): the job retries (not acked).\n');
  w(join(d, 'timeout'), '90\n');
}
// ingest: the first request of pu4-index-kinds, the release by tag made big
{
  const src = join(root, 'ingest/pu4-index-kinds');
  const d = join(root, 'ingest/r272i-release-1mib');
  rmSync(d, { recursive: true, force: true });
  mkdirSync(d, { recursive: true });
  for (const f of ['github/api.github.com/repos/acme/roc-thing/%2F', 'github/github.com/acme/roc-thing/releases/download/1.2.0/7XLjywmoYDZJNNrjftyqesb2Vy3sAmsUCi2K4fYH7C2J.tar.zst', 'github/raw.githubusercontent.com/acme/roc-thing/1.2.0/.roc-version']) {
    mkdirSync(join(d, f, '..'), { recursive: true });
    cpSync(join(src, f), join(d, f));
    for (const x of ['.meta.json']) if (existsSync(join(src, f + x))) cpSync(join(src, f + x), join(d, f + x));
  }
  const tagFile = 'github/api.github.com/repos/acme/roc-thing/releases/tags/1.2.0';
  const base = rd(join(src, tagFile)).trim();
  const text = base.replace('"body":null', '"body":"');
  if (text === base) throw new Error('no body member in the tag file');
  w(join(d, tagFile), base);
  w(join(d, tagFile + '.gen.json'), JSON.stringify({ kind: 'text-pad', prefix: text.slice(0, text.indexOf('"body":"') + 8), fill: 'a', suffix: '"' + base.slice(base.indexOf('"body":null') + '"body":null'.length), bytes: 1300000 })); // the members after body (assets) go in the suffix
  const lines = rd(join(src, 'requests.jsonl')).split('\n');
  w(join(d, 'requests.jsonl'), lines[0] + '\n');
  w(join(d, 'expect/responses.jsonl'), rd(join(src, 'expect/responses.jsonl')).split('\n')[0] + '\n');
  w(join(d, 'expect/github.log'), rd(join(src, 'expect/github.log')).split('\n').slice(0, 4).join('\n') + '\n');
  w(join(d, 'expect/d1-calls'), '2\n');
  w(join(d, 'rules'), 'R-AP68 R-PU6 R-PU31 R-PU4\n');
  w(join(d, 'notes.txt'), '1: 272 (e): the ingest of pu4-index-kinds request 1, but the release by tag is 1,300,000 bytes (over 1 MiB, under 8 MiB). 201 as there. Red today: the release read gives NoAnswer, 502 upstream, and the log stops after the tag read.\n');
  w(join(d, 'timeout'), '90\n');
}
