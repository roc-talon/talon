// Candidate 2 check: query plans of each compat reader with and without each secondary index.
import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs';
const rd = f => fs.readFileSync(f, 'utf8');
const stmts = {};
const cp = rd('worker/sql/closure/prefix.sql');
for (const f of fs.readdirSync('worker/sql/closure')) if (f !== 'prefix.sql') stmts['closure/' + f] = cp + '\n' + rd('worker/sql/closure/' + f);
const mp = rd('worker/sql/compat/prefix.sql');
stmts['compat/missing.sql'] = mp + '\n' + rd('worker/sql/compat/missing.sql');
stmts['compat/artifact_runs.sql'] = rd('worker/sql/compat/artifact_runs.sql');
stmts['compat/audit.sql'] = rd('worker/sql/compat/audit.sql');
stmts['inline pk-eq (Hints, Login, Daily bot row)'] = 'SELECT b.result FROM contributions m, compat b WHERE b.artifact = m.artifact AND b.nightly = m.nightly AND b.target = m.target AND b.source = 0';
stmts['inline time< (Login 465, Daily 53)'] = 'SELECT 1 FROM contributions m WHERE NOT EXISTS (SELECT 1 FROM compat x WHERE x.artifact = m.artifact AND x.nightly = m.nightly AND x.target = m.target AND x.time < m.time)';
stmts['Daily hints delete'] = 'DELETE FROM compat_hints WHERE EXISTS (SELECT 1 FROM compat c WHERE c.artifact = compat_hints.artifact AND c.nightly = compat_hints.nightly AND c.target = compat_hints.target AND c.source = 0)';
stmts['trigger transitions count (0005)'] = 'SELECT COUNT(*) FROM compat a JOIN compat b ON b.artifact = a.artifact AND b.nightly = ?1 AND b.target = a.target AND b.source = 0 AND b.result IN (0, 1) WHERE a.nightly = ?2 AND a.target = ?3 AND a.source = 0 AND a.result IN (0, 1) AND a.result <> b.result';
stmts['trigger sweep guard (0002)'] = 'SELECT 1 FROM releases r WHERE NOT EXISTS (SELECT 1 FROM compat c WHERE c.artifact = r.artifact AND c.nightly = ?1 AND c.target = ?2 AND c.source = 0)';
const mode = process.argv[2] || 'plan';
function open(drop, fill) {
  const db = new DatabaseSync(':memory:');
  for (const f of fs.readdirSync('sql').filter(f => f.endsWith('.sql')).sort()) db.exec(rd('sql/' + f));
  if (fill) fill(db);
  for (const d of drop) db.exec('DROP INDEX ' + d);
  if (fill) { db.exec('ANALYZE'); db.exec('VACUUM'); }
  return db;
}
const cfgs = { both: [], no_artifact_target: ['compat_artifact_target'], no_nightly: ['compat_nightly'] };
const plan = (db, sql) => db.prepare('EXPLAIN QUERY PLAN ' + sql).all().map(r => r.detail).filter(d => /^(SEARCH|SCAN) (compat|[abcx])( |$)/.test(d)).join(' ; ');
const fill = db => {
  // 3000 artifacts, 400 compilers (nightly line), 2 targets, bot rows; a few author rows.
  for (const r of db.prepare("SELECT name FROM sqlite_master WHERE type='trigger'").all()) db.exec('DROP TRIGGER ' + r.name);
  const day0 = 20000n;
  db.exec('BEGIN');
  const tc = db.prepare("INSERT INTO toolchains VALUES (?, 'linux_x86_64', ?, 'a', 's', 1, ?, ?)");
  const nights = [];
  for (let i = 0; i < 400; i++) { const id = (day0 + BigInt(i)) * (1n << 28n) + BigInt(i + 1); nights.push(id); tc.run(id, 'nightly-' + i, 1700000000000 + i * 86400000, i + 1); }
  const ins = db.prepare('INSERT INTO compat VALUES (?,?,?,?,?,?,?,NULL)');
  const an = db.prepare('INSERT INTO artifacts VALUES (?,1,\'\',NULL,NULL,1)');
  const nm = db.prepare('INSERT INTO names VALUES (?,1,?)');
  const rel = db.prepare("INSERT INTO releases VALUES (?,?,0,'',?,NULL,'u',NULL,NULL,1,0,NULL,NULL)");
  let n = 0;
  for (let a = 0; a < 3000; a++) {
    const id = BigInt(a) * 2654435761n * 4294967311n % (1n << 62n) + 1n;
    an.run(id); const b = new Uint8Array(32); new DataView(b.buffer).setBigUint64(0, id); nm.run(id, b); rel.run(a + 1000, a + 1, id); (globalThis.IDS ??= []).push(id);
    for (let i = 0; i < 400; i++) for (let t = 0; t < 2; t++) { const fail = (a + i) % 7 === 0; ins.run(id, nights[i], t, 0, fail ? 1 : 0, fail ? 'e3b0c44298fc1c149afbf4c8996fb924' : null, 1700000000000 + n); n++; }
  }
  db.exec('COMMIT');
  globalThis.A0 = (BigInt(5) * 2654435761n * 4294967311n % (1n << 62n) + 1n); globalThis.N = nights; globalThis.ROWS = n;
};
if (mode === 'plan' || mode === 'plan-stats') {
  const dbs = Object.fromEntries(Object.entries(cfgs).map(([k, d]) => [k, open(d, mode === 'plan-stats' ? fill : null)]));
  for (const [name, sql] of Object.entries(stmts)) {
    const p = Object.fromEntries(Object.keys(cfgs).map(k => [k, plan(dbs[k], sql)]));
    if (!p.both) continue;
    console.log('## ' + name);
    console.log('  both:               ' + p.both);
    for (const k of ['no_artifact_target', 'no_nightly']) console.log('  ' + k.padEnd(19) + ' ' + (p[k] === p.both ? '(same)' : p[k]));
  }
} else {
  for (const [k, d] of Object.entries(cfgs)) {
    const db = open(d, fill);
    const size = db.prepare('SELECT page_count * page_size AS s FROM pragma_page_count(), pragma_page_size()').get().s;
    const t = (label, sql, args) => { const s = db.prepare(sql); let best = 1e9; for (let i = 0; i < 25; i++) { const t0 = performance.now(); s.all(...args); best = Math.min(best, performance.now() - t0); } return label + ' ' + best.toFixed(1) + ' ms'; };
    const g = '[]', h = '[' + IDS.slice(0, 30).join(',') + ']'; globalThis.IDS = undefined; const w = JSON.stringify([{ from: null, to: null }]);
    console.log(k.padEnd(19), 'rows', ROWS, 'db MB', (size / 1e6).toFixed(1), '|',
      t('closure/runs', stmts['closure/runs.sql'], [g, h, w]), '|', t('closure/nearest', stmts['closure/nearest.sql'], [g, h, w]), '|',
      t('artifact_runs', stmts['compat/artifact_runs.sql'], [String(A0)]), '|',
      t('missing', stmts['compat/missing.sql'], [String(N[399]), '0', '99999']), '|',
      t('epochs', stmts['closure/epochs.sql'], [g, h, w]), '|', t('transitions', stmts['trigger transitions count (0005)'], [N[399], N[398], 0]));
  }
}
