// Test of the operator rebind SQL (docs/registry/operator-rebind.md, Registry R-TP12, R-RE15).
//   node research/operator-rebind/test.mjs
// It applies sql/*.sql to a node:sqlite :memory: database, seeds a `repos` row, runs rebind.sql.tmpl, and checks the rows.
// Time limit: 30 s (a timer ends the process). No file is written. No network.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

setTimeout(() => { console.error('FAIL time limit of 30 s'); process.exit(2); }, 30000).unref();

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..', '..');
const tmpl = readFileSync(join(here, 'rebind.sql.tmpl'), 'utf8');
const runbook = readFileSync(join(root, 'docs/registry/operator-rebind.md'), 'utf8');

let fails = 0;
const check = (ok, text) => { console.log(`${ok ? 'PASS' : 'FAIL'} ${text}`); if (!ok) fails++; };

// R-IK2: name_id(kind, bytes) = first 8 bytes of SHA-256(kind byte, bytes) as a big-endian signed integer.
const nameId = (kind, text) => createHash('sha256').update(Buffer.concat([Buffer.from([kind]), Buffer.from(text)])).digest().readBigInt64BE(0);

const fill = (o) => tmpl.replaceAll('NAME', o.name).replaceAll('OLD_RID', o.oldR).replaceAll('OLD_OID', o.oldO).replaceAll('NEW_RID', o.newR).replaceAll('NEW_OID', o.newO);

function fresh() {
  const db = new DatabaseSync(':memory:', { readBigInts: true });
  for (const f of readdirSync(join(root, 'sql')).filter((n) => /^\d+.*\.sql$/.test(n)).sort()) db.exec(readFileSync(join(root, 'sql', f), 'utf8'));
  return db;
}
function seed(db, name, rid, oid, extra = {}) {
  const id = nameId(3, name);
  db.prepare('INSERT INTO names (id, kind, value) VALUES (?, 3, ?)').run(id, name);
  db.prepare('INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES (?, ?, ?, ?, NULL, 1000, 1000)').run(id, rid, oid, extra.state ?? 0);
  db.prepare('INSERT INTO repo_events (repo, seq, action, repository_id_before, repository_id_after, owner_id_before, owner_id_after, successor, claims, time) VALUES (?, 1, 0, NULL, ?, NULL, ?, NULL, NULL, 1000)').run(id, rid, oid);
  return id;
}
const row = (db, id) => db.prepare('SELECT repository_id AS rid, repository_owner_id AS oid, state, successor, state_at, time FROM repos WHERE repo = ?').get(id);
const events = (db, id) => db.prepare('SELECT seq, action, repository_id_before AS rb, repository_id_after AS ra, owner_id_before AS ob, owner_id_after AS oa, successor, claims, time FROM repo_events WHERE repo = ? ORDER BY seq').all(id);

// The runbook shows the template as it is in the file.
check(tmpl.trim().split('\n').every((l) => runbook.includes(l)), 'the runbook has each line of rebind.sql.tmpl');

// 1. The rebind.
{
  const db = fresh();
  const id = seed(db, 'acme/lib', 100n, 10n);
  const before = Date.now();
  db.exec(fill({ name: 'acme/lib', oldR: 100, oldO: 10, newR: 200, newO: 20 }));
  const r = row(db, id), ev = events(db, id);
  check(r.rid === 200n && r.oid === 20n, 'rebind: the row has the new ids');
  check(r.state === 0n && r.successor === null && r.state_at === 1000n && r.time === 1000n, 'rebind: state, successor, state_at and time are not changed');
  check(ev.length === 2 && ev[1].seq === 2n && ev[1].action === 9n, 'rebind: one new event, seq 2, action 9 (operator)');
  check(ev[1].rb === 100n && ev[1].ra === 200n && ev[1].ob === 10n && ev[1].oa === 20n && ev[1].claims === null && ev[1].successor === null, 'rebind: event has the ids before and after, no claims, no successor');
  check(ev[1].time >= BigInt(before) - 1000n && ev[1].time <= BigInt(Date.now()) + 1000n, 'rebind: event time is the clock in ms');
  check(db.prepare('SELECT COUNT(*) AS n FROM repos').get().n === 1n && ev[0].action === 0n, 'rebind: no other row changes');

  // 2. The same file again: the guard finds the old ids no more, so nothing is written.
  db.exec(fill({ name: 'acme/lib', oldR: 100, oldO: 10, newR: 200, newO: 20 }));
  check(events(db, id).length === 2 && row(db, id).rid === 200n, 'repeat: the same file a second time changes nothing');

  // 3. The undo: the same template with the ids swapped.
  db.exec(fill({ name: 'acme/lib', oldR: 200, oldO: 20, newR: 100, newO: 10 }));
  const r3 = row(db, id), ev3 = events(db, id);
  check(r3.rid === 100n && r3.oid === 10n, 'undo: the row has the first ids again');
  check(ev3.length === 3 && ev3[2].seq === 3n && ev3[2].action === 9n && ev3[2].rb === 200n && ev3[2].ra === 100n, 'undo: a new operator event (rows are only added, R-RE6); the first event stays');
  db.close();
}

// 4. A wrong old id: nothing changes (the guard).
{
  const db = fresh();
  const id = seed(db, 'acme/lib', 100n, 10n);
  db.exec(fill({ name: 'acme/lib', oldR: 101, oldO: 10, newR: 200, newO: 20 }));
  check(row(db, id).rid === 100n && events(db, id).length === 1, 'guard: a wrong old repository id changes nothing');
  db.exec(fill({ name: 'acme/lib', oldR: 100, oldO: 11, newR: 200, newO: 20 }));
  check(row(db, id).oid === 10n && events(db, id).length === 1, 'guard: a wrong old owner id changes nothing');
  db.close();
}

// 5. A name with no row, and a name in capitals (the name in `names` is lower case, R-IK2): nothing changes.
{
  const db = fresh();
  const id = seed(db, 'acme/lib', 100n, 10n);
  db.exec(fill({ name: 'acme/other', oldR: 100, oldO: 10, newR: 200, newO: 20 }));
  db.exec(fill({ name: 'Acme/Lib', oldR: 100, oldO: 10, newR: 200, newO: 20 }));
  check(row(db, id).rid === 100n && events(db, id).length === 1 && db.prepare('SELECT COUNT(*) AS n FROM repo_events').get().n === 1n, 'guard: an unknown name or a name with capitals changes nothing');
  db.close();
}

// 6. A moved row with a successor (Design Q641 (2)): refused, no write. The row of the other name stays.
{
  const db = fresh();
  const a = seed(db, 'acme/old', 100n, 10n, { state: 2 });
  const b = seed(db, 'acme/new', 100n, 10n);
  db.prepare('UPDATE repos SET successor = ? WHERE repo = ?').run(b, a);
  db.exec(fill({ name: 'acme/old', oldR: 100, oldO: 10, newR: 300, newO: 30 }));
  check(row(db, a).rid === 100n && row(db, a).oid === 10n && row(db, a).state === 2n && row(db, a).successor === b, 'moved row: refused, the row is not changed');
  check(events(db, a).length === 1, 'moved row: refused, no event');
  check(row(db, b).rid === 100n && events(db, b).length === 1, 'moved row: the row of the other name is not changed');
  db.close();
}

// 6b. A missing row: refused, no write. After it is active again, the same file works.
{
  const db = fresh();
  const id = seed(db, 'acme/gone', 100n, 10n, { state: 1 });
  db.exec(fill({ name: 'acme/gone', oldR: 100, oldO: 10, newR: 300, newO: 30 }));
  check(row(db, id).rid === 100n && row(db, id).oid === 10n && row(db, id).state === 1n && events(db, id).length === 1, 'missing row: refused, no change, no event');
  db.prepare('UPDATE repos SET state = 0 WHERE repo = ?').run(id);
  db.exec(fill({ name: 'acme/gone', oldR: 100, oldO: 10, newR: 300, newO: 30 }));
  check(row(db, id).rid === 300n && events(db, id).length === 2, 'missing row: after it is active, the rebind works');
  db.close();
}

// 7. The triggers of 0002 accept it (the migrations ran in fresh(); no trigger has repos or repo_events as its table).
{
  const db = fresh();
  const t = db.prepare("SELECT name, tbl_name FROM sqlite_master WHERE type = 'trigger' AND tbl_name IN ('repos', 'repo_events', 'names')").all();
  check(t.length === 0, 'triggers: none on repos, repo_events or names');
  db.close();
}

console.log(fails === 0 ? 'ALL PASS' : `${fails} FAILED`);
process.exit(fails === 0 ? 0 : 1);
