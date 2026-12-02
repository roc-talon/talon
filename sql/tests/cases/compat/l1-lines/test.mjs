// Slice 267, case l1-lines. R-IK9, R-AP4, R-MX16, Design Q648, Q651 D-LINE and D-ORDER, Q657: artifact_runs.sql and artifact_hints.sql (worker/sql/compat/) on the state of setup.sql.
// The expected rows come from the R-IK9 text and setup.sql, not from the SQL.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { compatDir, hexOf } from '../../../compat.mjs';

const N1 = 'nightly-2026-11-26-0000001', N2 = 'nightly-2026-11-27-0000002', N2s = 'nightly-2026-11-27-0000002-safe';

export default async function (b) {
  const fails = [];
  const sql = (name) => readFileSync(join(compatDir(), `${name}.sql`), 'utf8');
  const same = (what, want, got) => { if (JSON.stringify(want) !== JSON.stringify(got)) fails.push(`${what} differs\n      expected ${JSON.stringify(want)}\n      got      ${JSON.stringify(got)}`); };
  const runs = async (id) => (await b.all(sql('artifact_runs'), [id])).map((r) => `${hexOf(r.hash).slice(0, 2)} ${r.target} ${r.source} ${r.result} ${r.error_digest} ${r.from} ${r.to}`);
  // R-IK9, D-LINE: one equal bot result on all of lines 0 and 1 is 2 runs, one for each line; the author fact of the twin is its own run.
  same('runs of A', [`0A any 0 0 null ${N1} ${N2}`, '0A any 0 0 null 0.1.0-rc1 0.2.0', `0A any 1 0 null ${N2s} ${N2s}`], await runs(10));
  same('runs of B', [`0B any 0 0 null ${N1} ${N1}`, '0B any 0 1 dr 0.1.0 0.1.0', `0B any 1 1 ds ${N2s} ${N2s}`], await runs(11));
  // R-IK9, D-ORDER: the order of the hints is the place of the compiler: 0.1.0-rc1 (published after its final) before 0.1.0, 0.1.1 (published after 0.1.5) before 0.1.5.
  const hints = (await b.all(sql('artifact_hints'), [10])).map((r) => r.nightly);
  same('hints of A', [N1, N2, '0.1.0-rc1', '0.1.0', '0.1.1', '0.1.5', '0.2.0', N2s], hints);
  return fails;
}
