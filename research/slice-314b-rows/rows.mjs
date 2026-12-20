// Slice 314b (K6): the query plan and the D1 rows read of `ReadRoutes.releases_sql`, before and after the join of `artifacts`, for the 4 page texts of the routes R-AP1, R-AP2, R-AP13 and R-AP14.
// The SQL is read from worker/ReadRoutes.roc. "Before" is the same text with no `a.kind` and no join. Local D1 of Miniflare (`meta.rows_read`). No network.
// Usage: node research/slice-314b-rows/rows.mjs
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const mfDir = process.env.MINIFLARE ?? join(dirname(dirname(process.execPath)), 'lib/node_modules/wrangler/node_modules/miniflare');
const { Miniflare, convertV4MiniflareOptions } = createRequire(import.meta.url)(mfDir);
const roc = readFileSync(join(root, 'worker/ReadRoutes.roc'), 'utf8');
const after = roc.match(/releases_sql = \|page\| "\$\{page\} (.*)"\n/)[1];
const before = after.replace(', a.kind AS kind', '').replace(' LEFT JOIN artifacts a ON a.artifact = r.artifact', '');
if (before === after) throw new Error('the join is not in the SQL');
const pages = [...roc.matchAll(/page = "(WITH page AS .*)"\n/g)].map((m) => m[1].replace('${U64.to_str(Reads.page_limit)}', '1000'));
const binds = (p) => p.includes('repo = ') ? [7] : p.includes('artifact = ') ? [1000] : p.includes('LIMIT 1000') ? [0] : [5, '-9223372036854775808', '9223372036854775807', -1, -1];
for (const n of [1, 10, 100]) {
  const mf = new Miniflare(convertV4MiniflareOptions({ modules: true, script: 'export default { fetch() { return new Response("") } }', compatibilityDate: '2026-10-01', d1Databases: ['DB'] }));
  const db = await mf.getD1Database('DB');
  const schema = readFileSync(join(root, 'sql/0001_init.sql'), 'utf8').replace(/--.*$/gm, '').split(';').map((s) => s.trim()).filter(Boolean);
  await db.batch(schema.map((s) => db.prepare(s)));
  const rows = ["INSERT INTO names VALUES (5, 2, 'github.com/a/b/releases/download/{v}/')", "INSERT INTO names VALUES (7, 3, 'a/b')"];
  // 500 more artifacts that no page reads, so that a table scan shows.
  for (let i = 0; i < n + 500; i++) rows.push(`INSERT INTO artifacts VALUES (${1000 + i}, ${i % 3}, '[]', NULL, NULL, 1)`);
  for (let i = 0; i < n; i++) rows.push(`INSERT INTO names VALUES (${1000 + i}, 1, X'${(1000 + i).toString(16).padStart(64, '0')}')`, `INSERT INTO releases VALUES (${i + 1}, 5, ${i}, '', ${1000 + i}, 7, 'u', NULL, NULL, 1, 0, NULL, NULL)`, `INSERT INTO provenance VALUES (${i + 1}, 1, NULL, 1)`);
  await db.batch(rows.map((s) => db.prepare(s)));
  for (const page of pages) {
    const run = async (sql) => (await db.prepare(`${page} ${sql}`).bind(...binds(page)).all());
    const [a, b] = [await run(before), await run(after)];
    console.log(`${n} releases | ${page.slice(16, 75)}... | ${b.results.length} rows | read ${a.meta.rows_read} -> ${b.meta.rows_read} | each ${((b.meta.rows_read - a.meta.rows_read) / b.results.length).toFixed(2)}`);
    if (n === 100) for (const r of (await db.prepare(`EXPLAIN QUERY PLAN ${page} ${after}`).bind(...binds(page)).all()).results) console.log('    ', r.detail);
  }
  await mf.dispose();
}
