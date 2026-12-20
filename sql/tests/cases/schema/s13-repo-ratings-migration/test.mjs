// A8: the file of migration 0010 on rows that exist.
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { splitSql } from '../../../split.mjs';

const checks = 'SELECT CAST(repo AS TEXT) AS repo, etag, checked_at, next_check_at, fail_count, app_installed, repo_etag FROM repo_checks ORDER BY repo';
const repos = 'SELECT CAST(repo AS TEXT) AS repo, repository_id, repository_owner_id, state, state_at, time FROM repos ORDER BY repo';
const about = 'SELECT CAST(repo AS TEXT) AS repo, description, tags, license, time FROM repo_about ORDER BY repo';

export default async function (b) {
  const fails = [];
  const here = dirname(fileURLToPath(import.meta.url));
  const file = join(here, '..', '..', '..', '..', '0010_repo_ratings.sql');
  const before = { checks: await b.all(checks), repos: await b.all(repos), about: await b.all(about) };
  for (const s of splitSql(readFileSync(file, 'utf8'))) await b.run(s.sql, []);
  const after = { checks: await b.all(checks), repos: await b.all(repos), about: await b.all(about) };
  const want = before.checks.map((r) => ({ ...r, repo_etag: null }));
  if (before.checks.length !== 3) fails.push(`setup: expected 3 repo_checks rows, got ${before.checks.length}`);
  if (JSON.stringify(after.checks) !== JSON.stringify(want)) fails.push(`repo_checks: expected only repo_etag NULL\n      expected ${JSON.stringify(want)}\n      got      ${JSON.stringify(after.checks)}`);
  if (JSON.stringify(after.repos) !== JSON.stringify(before.repos)) fails.push(`repos changed: ${JSON.stringify(before.repos)} -> ${JSON.stringify(after.repos)}`);
  if (before.about.length !== 1 || JSON.stringify(after.about) !== JSON.stringify(before.about)) fails.push(`repo_about changed: ${JSON.stringify(before.about)} -> ${JSON.stringify(after.about)}`);
  const count = await b.all('SELECT count(*) AS n FROM repo_ratings');
  if (Number(count[0].n) !== 0) fails.push(`repo_ratings is not empty: ${JSON.stringify(count)}`);
  return fails;
}
