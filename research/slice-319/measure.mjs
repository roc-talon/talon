// Slice 319: the rows read and the time of the closure batch on local D1 (Miniflare), for the options of docs/slices/319-closure-spelling.md section 3.
//   node research/slice-319/measure.mjs [releases] [groups asked]        default 500 and 10
// The data: one package for each 5 releases (5 versions), stored as `Own<i>/Pkg<i>`, 300 compilers, 40 compat rows for each artifact of the first 20 packages.
// The statements are worker/sql/closure/*.sql, with the prefix of today (`today`), or prefix.sql of this dir (`one-batch`: the option S). `resolve` is the one statement of the option T.
import { createRequire } from 'node:module';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url)), root = join(here, '..', '..');
const { splitSql, migrationFiles } = await import(join(root, 'sql/tests/split.mjs'));
const mfDir = process.env.MINIFLARE ?? join(dirname(dirname(process.execPath)), 'lib/node_modules/wrangler/node_modules/miniflare');
const { Miniflare, convertV4MiniflareOptions } = createRequire(import.meta.url)(mfDir);
const N = Number(process.argv[2] ?? 500), G = Number(process.argv[3] ?? 10);
const id = (kind, b) => createHash('sha256').update(Buffer.concat([Buffer.from([kind]), Buffer.from(b)])).digest().readBigInt64BE(0).toString();
const ver = (a, b) => (((BigInt(a) << 48n) | (BigInt(b) << 32n) | 0xffffn) - (1n << 63n)).toString();
const read = (d, f) => readFileSync(join(d, f), 'utf8');
const sqlDir = join(root, 'worker/sql/closure');
const names = ['artifacts', 'deps', 'targets', 'releases', 'unknown', 'epochs', 'runs', 'nearest', 'hints', 'checked', 'repos', 'log_size'];
const batchOf = (prefix) => [...names.map((n) => read(sqlDir, `${n}.sql`)), 'SELECT r.log_index FROM rel r WHERE r.yanked = 1'].map((b) => `${prefix}\n${b}`);

const mf = new Miniflare(convertV4MiniflareOptions({ modules: true, script: 'export default { fetch() { return new Response("x"); } }', compatibilityDate: '2026-10-01', d1Databases: { DB: 'm' } }));
const db = await mf.getD1Database('DB');
const run = async (list) => { for (let i = 0; i < list.length; i += 400) await db.batch(list.slice(i, i + 400).map((s) => db.prepare(s))); };
await run(migrationFiles(join(root, 'sql')).flatMap((f) => splitSql(readFileSync(f, 'utf8')).map((s) => s.sql)).filter((s) => !/TRIGGER/i.test(s)));
const ins = [];
for (let i = 1; i <= 300; i++) ins.push(`INSERT INTO toolchains VALUES (${1000 + i}, 'linux_x86_64', 'n${i}', 'a', 's', 1, ${i}, ${i})`);
const formOf = (p) => `github.com/Own${p}/Pkg${p}/releases/download/{v}/`;
for (let p = 0; p < N / 5; p++) {
  const f = formOf(p), r = `own${p}/pkg${p}`;
  ins.push(`INSERT INTO names VALUES (${id(2, f)}, 2, '${f}')`, `INSERT INTO names VALUES (${id(3, r)}, 3, '${r}')`);
  for (let v = 0; v < 5; v++) {
    const h = createHash('sha256').update(`${p}/${v}`).digest(), a = id(1, h), idx = p * 5 + v + 1;
    ins.push(`INSERT INTO names VALUES (${a}, 1, X'${h.toString('hex')}')`, `INSERT INTO artifacts VALUES (${a}, 1, '[]', NULL, NULL, 1)`,
      `INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, published_at, yanked) VALUES (${idx}, ${id(2, f)}, ${ver(1, v)}, '', ${a}, ${id(3, r)}, 'u', 't', 1, 0)`);
    if (p < 20) for (let c = 0; c < 40; c++) ins.push(`INSERT INTO compat VALUES (${a}, ${1001 + c * 7}, 0, 0, 0, NULL, 1, NULL)`);
  }
}
await run(ins);

const item = (form) => { // the new ?1 item: the old members, and repo, head, tail for a github.com group
  const [host, o, r, ...rest] = form.split('/');
  return `{"form":${id(2, form)},"lo":-9223372036854775808,"hi":9223372036854775807,"repo":${id(3, `${o}/${r}`.toLowerCase())},"head":${JSON.stringify(`${host}/${o}/${r}`.toLowerCase())},"tail":${JSON.stringify('/' + rest.join('/'))}}`;
};
const ask = (fn) => `[${Array.from({ length: G }, (_, i) => item(fn(i))).join(',')}]`;
const asks = {
  'exact spelling': ask(formOf),
  'lower case': ask((i) => formOf(i).toLowerCase()),
  'another tag form': ask((i) => formOf(i).replace('{v}', 'v{v}')),
  'not indexed': ask((i) => formOf(i).replace('Pkg', 'None')),
};
const today = batchOf(read(sqlDir, 'prefix.sql')), one = batchOf(read(here, 'prefix.sql'));
const resolve = read(here, 'resolve.sql');
const cost = async (list, params) => {
  const go = () => db.batch(list.map((s) => db.prepare(s).bind(...params.slice(0, s === resolve ? 1 : 3))));
  let res = await go(), t = Infinity;
  for (let k = 0; k < 5; k++) { res = await go(); t = Math.min(t, res.reduce((a, r) => a + r.meta.duration, 0)); }
  return { rows: res.reduce((a, r) => a + r.meta.rows_read, 0), ms: t, found: list.length > 1 ? res[3].results.length : res[0].results.length };
};
console.log(`${N} releases, ${G} groups asked`);
for (const [what, groups] of Object.entries(asks)) {
  const p = [groups, '[]', '[{"from":null,"to":null}]'];
  for (const [opt, list] of [['today', today], ['one-batch', one], ['resolve', [resolve]]]) {
    const c = await cost(list, p);
    console.log(`${what.padEnd(17)} ${opt.padEnd(10)} rows read ${String(c.rows).padStart(8)}  sql ms ${c.ms.toFixed(1).padStart(7)}  rows found ${c.found}`);
  }
}
await mf.dispose();
