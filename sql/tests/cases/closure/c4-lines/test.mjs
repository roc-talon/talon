// Slice 267, case c4-lines. R-AP83 (both ends in one line), R-IK9 (the line of an id, the order in a line, `prev` per line), R-MX16, Design Q648 (two lines), Q651 D-LINE and D-ORDER, Q657 (a twin is its own line).
// requests.json: [{note, params: [groups, hashes, from, to], expect: {statement: rows}}]. Only the statements in `expect` are compared.
// The expected rows come from the R-IK9 text and setup.sql, not from the SQL. A 64-bit id in params is text (R-IK2).
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { runBatch, sameRows } from '../../../closure.mjs';

export default async function (b, { dir }) {
  const fails = [];
  for (const r of JSON.parse(readFileSync(join(dir, 'requests.json'), 'utf8'))) {
    let got;
    try { got = await runBatch(b, r.params); } catch (e) { fails.push(`${r.note}: ${String(e.message ?? e).slice(0, 300)}`); continue; }
    for (const [name, rows] of Object.entries(r.expect)) fails.push(...sameRows(`${r.note}: ${name}`, rows, got[name]));
  }
  return fails;
}
