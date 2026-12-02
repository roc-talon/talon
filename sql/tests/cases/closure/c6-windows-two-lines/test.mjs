// Slice 283, case c6-windows-two-lines. R-AP83 (Design Q667: a list of windows), R-IK9, R-AP16, R-AP17.
// requests.json: [{note, params: [groups, hashes, windows], expect: {statement: rows}}]. Only the statements in `expect` are compared.
// The expected rows come from the R-IK9 text and setup.sql, not from the SQL. The windows (?3) are one JSON text; a 64-bit id in it is a JSON integer (as the groups, R-IK2).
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
