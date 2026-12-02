// Slice 267 test agent: runs the W1 cases t3-transitions, t7-lines and t8-leaf-lines (sqlite only) with research/slice-267-ref/0005_lines.sql after the migrations,
// to show that their expected rows follow from the R-IK9 order. A private check, not a test of the product.
// node research/slice-267-ref/check-triggers.mjs   (from the repo root)
import { DatabaseSync } from 'node:sqlite';
import { readFileSync, readdirSync } from 'node:fs';
import { splitSql, parseExpected, tsvOf } from '../../sql/tests/split.mjs';
const mig = readdirSync('sql').filter((f) => /^\d{4}_.*\.sql$/.test(f)).sort().map((f) => `sql/${f}`).concat('research/slice-267-ref/0005_lines.sql');
let bad = 0;
for (const c of ['sql/tests/cases/triggers/t3-transitions', 'sql/tests/cases/triggers/t7-lines', 'sql/tests/cases/triggers/t8-leaf-lines']) {
  const db = new DatabaseSync(':memory:');
  for (const m of mig) db.exec(readFileSync(m, 'utf8'));
  db.exec(readFileSync(`${c}/setup.sql`, 'utf8'));
  for (const st of splitSql(readFileSync(`${c}/steps.sql`, 'utf8'))) { const p = db.prepare(st.sql); p.setReadBigInts(true); const pl = st.notes.find((x) => x.startsWith("params:")); const ee = st.notes.find((x) => x.startsWith('expect-error:'));
    let err = null; try { p.run(...(pl ? JSON.parse(pl.slice(7)) : [])); } catch (e) { err = String(e.message); }
    if (ee ? !(err ?? '').includes(ee.slice(13).trim()) : err) { bad++; console.log(`FAIL ${c} step ${st.sql.slice(0, 60)}: error ${err}, want ${ee ?? 'none'}`); }; }
  for (const blk of parseExpected(readFileSync(`${c}/expect.tsv`, 'utf8'))) {
    const q = db.prepare(blk.sql); q.setReturnArrays(true); q.setReadBigInts(true);
    const got = tsvOf(q.all()), want = blk.rows;
    const ok = JSON.stringify(got) === JSON.stringify(want);
    if (!ok) bad++;
    console.log(`${ok ? 'PASS' : 'FAIL'} ${c} ${blk.sql.slice(0, 60)}${ok ? '' : `\n  want ${JSON.stringify(want)}\n  got  ${JSON.stringify(got)}`}`);
  }
}
process.exit(bad ? 1 : 0);
