// The texts for worker.mjs.
import { readFileSync } from 'node:fs';
import { patterns } from './worst.mjs';
const f = Math.floor;
const cal = () => [
  ['one line', [['a\n']]], ['bytes: words 128 KB', [['some words here ', 8000]]], ['bytes: spaces 128 KB', [['a'], [' ', 130000], ['a']]],
  ['T links 2000', [['[a](b) ', 1000]]], ['T links 3000', [['[a](b) ', 1500]]], ['T a* 3000', [['a*', 3000]]], ['T *a then a* 3000', [['*a ', 1500], [' a*', 1500]]],
  ['K*B 20M', [['[', 200], ['a ', 50000], [']', 200]]], ['K*B 2M', [['[', 100], ['a ', 10000], [']', 100]]], ['O*B 20M <!A', [['a'], ['<!A', 200], ['a', 100000]]], ['G*B 20M', [['\\``', 200], ['a', 100000]]],
  ['L items 2000', [['- a\n', 2000]]], ['L item lines 2000', [['- a\n'], ['  a\n', 1999]]], ['L setext 2000', [['a\n=\n', 1000]]], ['L a 2000', [['a\n', 2000]]], ['L <a 2000', [['a\n'], ['<a\n', 2000]]],
  ['H 1000', [['# a\n', 1000]]], ['H 2000', [['# a\n', 2000]]], ['D 7M', [['[a]: b\n', 1000]]], ['D*A 10000', [['[a]: '], ['&zzzz;', 20], ['\n'], ['a\n', 500]]], ['A 20000', [['a'], ['&a;', 20000]]],
  ['cells 100,000', [['|', 1000], ['\n'], ['|-', 999], ['|\n'], ['a\n', 100]]], ['cells 200,000', [['|', 1000], ['\n'], ['|-', 999], ['|\n'], ['a\n', 200]]], ['cells 400,000', [['|', 1000], ['\n'], ['|-', 999], ['|\n'], ['a\n', 400]]], ['cells full 60,000', [['|a|a|a|a|a|a|a|a|a|a|\n|-|-|-|-|-|-|-|-|-|-|\n'], ['|a|a|a|a|a|a|a|a|a|a|\n', 5900]]],
  ['emails 128 KB', [['a@b.c ', 21800]]], ['www 128 KB', [['www.a.b ', 16300]]], ['F <b> in pre, 5000', [['<pre>\n'], ['<b>x</b> '.repeat(5) + '\n\n', 1000]]], ['headings of 128 KB', [['# ' + 'a'.repeat(120) + '\n', 1000]]],
  ...[25, 50, 100, 200, 400, 800, 1600].map((d) => [`depth quotes ${d}`, [['>', d], ['a\n']]]),
  ...[25, 50, 100, 200, 400, 800].map((d) => [`depth items ${d}`, [['- ', d], ['a\n']]]),
  ...[200, 400, 800, 1600].map((d) => [`depth stars ${d}`, [['*', 2 * d], ['a'], ['*', 2 * d]]]),
  ...[200, 400, 800, 1100].map((d) => [`depth images ${d}`, [['![', d], ['a'], ['](b)', d]]]),
];
// The largest READMEs that pass Guard.fits, from worst.mjs.
const final = () => { const n = JSON.parse(readFileSync(process.env.WORST)); return Object.entries(patterns).filter(([k]) => n[k]).map(([k, mk]) => [k, mk(n[k])]); };
// The holes of the guard of today, and the stack.
const holes = () => [['table 4,000 x 4,000', [['|', 4000], ['\n'], ['|-', 3999], ['|\n'], ['a\n', 4000]]], ...[1000, 1200, 1400, 1600].map((d) => [`depth items ${d}`, [['- ', d], ['a\n']]]), ...[3000, 6000, 12000, 25000].flatMap((d) => [[`depth quotes ${d}`, [['>', d], ['a\n']]]]), ['definition with 100 references, 900 lines', [['[a]: '], ['&a;', 100], ['\n'], ['b\n', 900]]], ['200 nested [ ] around 20 KB', [['[', 200], ['a ', 10000], [']', 200]]], ['10 runs of 1,000 links', [['[a](b) '.repeat(999) + '\n\n', 10]]]];
export const stub = async ({ get, show, set, hits, sleep }) => {
  const page = process.env.PKG ?? '/packages/niclas-ahden/roc-pg', other = '/packages/roc-lang/path', api = '/api' + page;
  const state = (b) => { try { const r = JSON.parse(b).readme; return typeof r === 'string' ? r : Object.keys(r)[0]; } catch { return '-'; } };
  // 1: a README that kills the request (memory, then the stack), then the same page after a wait.
  for (const [name, path, t] of [['memory', page, '|'.repeat(4000) + '\n' + '|-'.repeat(3999) + '|\n' + 'a\n'.repeat(4000)], ['stack', '/packages/niclas-ahden/roc-xml', '>'.repeat(6000) + 'a\n']]) {
    set(t);
    for (const k of [1, 2, 3]) { const h = hits(), r = await get('/api' + path); show(`${name}, view ${k}`, r, `readme ${state(r.b)}, GETs of the README ${hits() - h}`); await sleep(4000); }
  }
  // 2: a slow README, and a second view during the parse.
  set('[a]: ' + '&a;'.repeat(60) + '\n' + 'b\n'.repeat(900));
  const slow = get('/api' + other); await sleep(300); const second = get('/api' + other);
  const [a, b] = await Promise.all([slow, second]); show('slow, first view', a, `readme ${state(a.b)}`); show('slow, second view at 300 ms', b, `readme ${state(b.b)}`);
  const c = await get('/api' + other); show('slow, view after', c, `readme ${state(c.b)}`);
};
export default { cal, final, holes, stub: () => [] };
