// S1, S2: the file of migration 0011 on rows that exist.
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { splitSql } from '../../../split.mjs';

const old = 'SELECT CAST(artifact AS TEXT) AS artifact, description, tags, license, docs FROM artifact_about ORDER BY artifact';
const all = 'SELECT CAST(artifact AS TEXT) AS artifact, description, tags, license, docs, example, module_docs FROM artifact_about ORDER BY artifact';
const insert = 'INSERT INTO artifact_about (artifact, description, tags, license, docs, example, module_docs) SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7 WHERE NOT EXISTS (SELECT 1 FROM artifact_about WHERE artifact = ?1)';

export default async function (b) {
  const fails = [];
  const here = dirname(fileURLToPath(import.meta.url));
  const file = join(here, '..', '..', '..', '..', '0011_artifact_about_example.sql');
  const before = await b.all(old);
  if (before.length !== 2) fails.push(`setup: expected 2 rows, got ${before.length}`);
  for (const s of splitSql(readFileSync(file, 'utf8'))) await b.run(s.sql, []);
  // S1: the old values stay, the new ones are NULL.
  const after = await b.all(all);
  const want = before.map((r) => ({ ...r, example: null, module_docs: null }));
  if (JSON.stringify(after) !== JSON.stringify(want)) fails.push(`rows after 0011\n      expected ${JSON.stringify(want)}\n      got      ${JSON.stringify(after)}`);
  // S2: the write of the Worker with the 2 new columns; a second write for the same artifact is no change.
  await b.run(insert, [4, null, '[]', null, null, '```roc\nx = 1\n```', 'https://a.org/{version}/{module}/']);
  await b.run(insert, [4, 'other', '["x"]', null, null, 'other', null]);
  const four = await b.all('SELECT description, tags, example, module_docs FROM artifact_about WHERE artifact = 4');
  const want4 = [{ description: null, tags: '[]', example: '```roc\nx = 1\n```', module_docs: 'https://a.org/{version}/{module}/' }];
  if (JSON.stringify(four) !== JSON.stringify(want4)) fails.push(`the write of the Worker\n      expected ${JSON.stringify(want4)}\n      got      ${JSON.stringify(four)}`);
  // S2: STRICT: a BLOB in a TEXT column is an error (an integer is not: STRICT converts it to text).
  let strict = false;
  try { await b.run("INSERT INTO artifact_about (artifact, tags, example) VALUES (5, '[]', x'00')", []); } catch (e) { strict = /cannot store BLOB value in TEXT column/.test(String(e.message ?? e)); }
  if (!strict) fails.push('example = x\'00\' was not refused with "cannot store BLOB value in TEXT column" (STRICT)');
  // S3 (H2, Design Q730 (1)): repo_about gets the column homepage (TEXT, NULL allowed); a row of before keeps its values, homepage NULL.
  const about = await b.all('SELECT CAST(repo AS TEXT) AS repo, description, tags, license, time, homepage FROM repo_about ORDER BY repo');
  const wantAbout = [{ repo: '261373930947811203', description: 'same', tags: '["sql"]', license: 'MIT', time: 1767000000000, homepage: null }];
  if (JSON.stringify(about) !== JSON.stringify(wantAbout)) fails.push(`repo_about after 0011\n      expected ${JSON.stringify(wantAbout)}\n      got      ${JSON.stringify(about)}`);
  // S3: each repo_etag is NULL, so that the next pass of each repository reads the answer in full (a 304 carries no homepage). The other columns stay.
  const checks = await b.all('SELECT CAST(repo AS TEXT) AS repo, etag, repo_etag, fail_count FROM repo_checks ORDER BY repo');
  const wantChecks = [{ repo: '261373930947811203', etag: 'W/"rel"', repo_etag: null, fail_count: 2 }];
  if (JSON.stringify(checks) !== JSON.stringify(wantChecks)) fails.push(`repo_checks after 0011\n      expected ${JSON.stringify(wantChecks)}\n      got      ${JSON.stringify(checks)}`);
  // S3: the upsert of the reconcile with the homepage: a change of the homepage alone is a change.
  const upsert = 'INSERT INTO repo_about (repo, description, tags, license, homepage, time) VALUES (?1, ?2, ?3, ?4, ?5, ?6) ON CONFLICT (repo) DO UPDATE SET description = excluded.description, tags = excluded.tags, license = excluded.license, homepage = excluded.homepage, time = excluded.time WHERE repo_about.description IS NOT excluded.description OR repo_about.tags IS NOT excluded.tags OR repo_about.license IS NOT excluded.license OR repo_about.homepage IS NOT excluded.homepage';
  await b.run(upsert, ['261373930947811203', 'same', '["sql"]', 'MIT', 'https://acme.github.io/lib/', 1767225600000]);
  const up = await b.all('SELECT homepage, time FROM repo_about');
  const wantUp = [{ homepage: 'https://acme.github.io/lib/', time: 1767225600000 }];
  if (JSON.stringify(up) !== JSON.stringify(wantUp)) fails.push(`the upsert with a homepage\n      expected ${JSON.stringify(wantUp)}\n      got      ${JSON.stringify(up)}`);
  return fails;
}
