// real.mjs <dir of READMEs>: the measures of the real READMEs (numbers only) and the time of each.
import { readdirSync, readFileSync } from 'node:fs';
import { run } from './run.mjs';
const rows = readdirSync(process.argv[2]).filter((f) => f.endsWith('.md')).map((f) => {
  const t = readFileSync(`${process.argv[2]}/${f}`, 'utf8'), g = run('new', [[t]]).out, m = (k) => Number(new RegExp(`${k}: (\\d+)`).exec(g)[1]);
  return { fits: / True /.test(g), bytes: Buffer.byteLength(t), work: m('work'), depth: m('depth'), cells: m('cells'), lines: m('lines'), starts: m('starts'), page: run('page', [[t]]).ms, guard: run('new', [[t]]).ms };
});
console.log('READMEs', rows.length, 'pass', rows.filter((r) => r.fits).length);
const lim = { bytes: 131072, work: 5e7, depth: 100, cells: 1e5 };
for (const k of ['bytes', 'work', 'depth', 'cells', 'lines', 'starts', 'page', 'guard']) { const v = rows.map((r) => r[k]).sort((a, b) => b - a); console.log(k.padEnd(7), 'largest', v.slice(0, 4).join(' '), 'median', v[v.length >> 1], lim[k] ? `limit ${lim[k]} margin ${(lim[k] / v[0]).toFixed(1)}x` : ''); }
