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
  return fails;
}
