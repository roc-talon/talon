// worst.mjs [out.json]: for each pattern the largest size that passes Guard.fits (binary search), its time, and the time that the guard counted for it.
import { writeFileSync } from 'node:fs';
import { run, size } from './run.mjs';
const f = Math.floor, w = (n) => 'a '.repeat(f(n / 2));
// Each pattern: n -> pieces, larger n = more work.
export const patterns = {
  'words': (n) => [['some words here ', n]], 'spaces': (n) => [['a'], [' ', n], ['a']], 'emails': (n) => [['a@b.c ', n]], 'www': (n) => [['www.a.b ', n]], 'open parens': (n) => [['(', n]], 'control bytes': (n) => [['\u0001', n]],
  'links, 1 paragraph': (n) => [['[a](b) ', n]], 'links, 10 a paragraph': (n) => [['[a](b) '.repeat(10) + '\n\n', n]], 'links, 200 a paragraph': (n) => [['[a](b) '.repeat(200) + '\n\n', n]], 'a* 1 paragraph': (n) => [['a*', n]], '*a then a*': (n) => [['*a ', n], [' a*', n]], 'a* 100 a paragraph': (n) => [['a*'.repeat(100) + '\n\n', n]], 'images': (n) => [['![a](b) ', n]], 'escapes then links': (n) => [['\\(', n], ['[a](b)', f(n / 4)]],
  'nested [ ]': (n) => [['[', n], ['a ', 5 * n], [']', n]], 'nested [ ], long': (n) => [['[', 60], ['a ', n], [']', 60]], 'nested [ ], many': (n) => [['['.repeat(20) + 'a '.repeat(50) + ']'.repeat(20) + '\n\n', n]],
  '<!A': (n) => [['a'], ['<!A', n], ['a', 20 * n]], '<? many': (n) => [['a'], ['<?', n]], '\\``': (n) => [['\\``', n], ['a', 40 * n]], 'ticks of each length, long': (n) => [[Array.from({ length: 70 }, (_, i) => '`'.repeat(i + 1)).join(' ')], ['a', 40 * n]],
  'para lines': (n) => [['a\n', n]], 'para lines CRLF': (n) => [['a\r\n', n]], 'item lines': (n) => [['- a\n'], ['  a\n', n]], 'items': (n) => [['- a\n', n]], 'ordered items': (n) => [['1. a\n', n]], 'nested item each line': (n) => [['- a\n  - b\n', n]], 'setext': (n) => [['a\n=\n', n]], 'headings': (n) => [['# a\n', n]], 'headings, empty': (n) => [['#\n', n]], 'headings, long': (n) => [['# ' + 'a'.repeat(90) + '\n', n]], 'headings in items': (n) => [['- # a\n', n]], 'rules': (n) => [['***\n', n]], 'paras': (n) => [['a\n\n', n]], 'fences': (n) => [['```\n', n]], 'fence lines': (n) => [['```\n'], ['a\n', n]], '<a lines': (n) => [['a\n'], ['<a\n', n]], '<p> blocks': (n) => [['<p>\n\n', n]], 'indented blanks': (n) => [['    a\n\n', n]], 'pre blanks': (n) => [['<pre>\n'], ['\n', n]], 'quote paras': (n) => [['> a\n\n', n]],
  'defs': (n) => [['[a]: b\n', n]], 'def, lines': (n) => [['[a]: '], ['b', 2000], ['\n'], ['a\n', n]], 'defs apart': (n) => [['[a]: b\n\n', n]], 'defs, uses': (n) => [[Array.from({ length: f(n / 2) }, (_, i) => `[a${i}]: b\n\n`).join('')], [Array.from({ length: n }, (_, i) => `[a${i}] `).join('')]], 'long dest, uses': (n) => [['[a]: '], ['b', 60000], ['\n\n'], ['[a] ', n]], 'def with refs, lines': (n) => [['[a]: '], ['&a;', n], ['\n'], ['b\n', 100]], 'open [ and lines': (n) => [['['], ['a'.repeat(100) + '\n', n]], '[a a] and lines': (n) => [['[' + w(990) + ']x\n'], ['a\n', n]], '[a a] twice': (n) => [['[' + w(990) + ']: b\n'], ['[' + w(990) + ']\n'], ['a\n', n]], 'def title lines': (n) => [['[a]: b "\n'], ['c c c c c c\n', n], ['"\n']],
  'refs': (n) => [['a'], ['&a;', n]], 'refs, paragraphs': (n) => [['&a;'.repeat(10) + '\n\n', n]], 'refs, html': (n) => [['<p>'], ['&a;', n]],
  'cells': (n) => [['|', n], ['\n'], ['|-', n - 1], ['|\n'], ['a\n', f(n / 4)]], 'cells, 5 rows': (n) => [['|', n], ['\n'], ['|-', n - 1], ['|\n'], ['a\n', 5]], 'cells, full': (n) => [['|a|a|a|a|a|\n|-|-|-|-|-|\n'], ['|a|a|a|a|a|\n', n]], 'cells, 2 tables': (n) => [[('|'.repeat(300) + '\n' + '|-'.repeat(299) + '|\n' + 'a\n'.repeat(100) + '\n'), n]],
  '<b> in pre': (n) => [['<pre>\n'], ['<b>x</b> '.repeat(5) + '\n\n', n]], '<img> in pre': (n) => [['<pre>\n'], ['<img src=a> '.repeat(5) + '\n\n', n]], '<b> in 1 pre line': (n) => [['<pre>'], ['<b>x</b>', n]], 'attributes': (n) => [['<p'], [' b', n], ['>']],
  'quotes x100': (n) => [['>'.repeat(100) + '\n', n]], 'quotes x100, text': (n) => [['>'.repeat(100) + 'a\n', n]], 'items x60, lines': (n) => [['- '.repeat(60) + 'a\n'], [' '.repeat(120) + 'a\n', n]], 'items x60, blanks': (n) => [['- '.repeat(60) + 'a\n'], ['\n', n]], 'items x60, each line': (n) => [['- '.repeat(60) + 'a\n', n]], 'thematic scan': (n) => [['- '.repeat(60)], ['a ', n]], 'stars nested': (n) => [['*', n], ['a'], ['*', n]], 'images nested': (n) => [['![', n], ['a'], ['](b)', n]],
  // the limits together
  'mix: headings, links': (n) => [['# a\n[a](b) [a](b) [a](b)\n\n', n]], 'mix: items with links': (n) => [['- [a](b) *a* `a`\n', n]], 'mix: defs, headings, words': (n) => [['[a]: b\n'.repeat(20) + '\n# a\n' + 'some words '.repeat(20) + '\n\n', n]], 'mix: cells, emails': (n) => [[('|'.repeat(300) + '\n' + '|-'.repeat(299) + '|\n' + 'a\n'.repeat(320) + '\n')], ['a@b.c ', n]], 'mix: 1/4 each': (n) => [['# a\n', n], ['\n'], ['[a](b) ', n], ['\n\n'], ['[a]: b\n', f(n / 3)], ['\n'], ['some words ', 8 * n]], 'mix: nested [ ], items, cells': (n) => [['['.repeat(20) + 'a '.repeat(100) + ']'.repeat(20) + '\n\n', f(n / 20)], ['- a\n', n], ['\n|a|a|\n|-|-|\n'], ['|a|a|\n', n]],
};
const guard = (p) => { const o = run('new', p).out; return { fits: / True /.test(o), work: Number(/work: (\d+)/.exec(o)?.[1]), depth: Number(/depth: (\d+)/.exec(o)?.[1]), cells: Number(/cells: (\d+)/.exec(o)?.[1]) }; };
export const largest = (mk) => { let a = 1, b = 131072; while (a < b) { const m = Math.ceil((a + b) / 2); if (size(mk(m)) <= 131072 && guard(mk(m)).fits) a = m; else b = m - 1; } return a; };
if (process.argv[1].endsWith('worst.mjs')) {
  const save = {}; let top = 0;
  for (const [k, mk] of Object.entries(patterns)) {
    if (process.env.ONLY && !k.includes(process.env.ONLY)) continue;
    const n = largest(mk), p = mk(n), g = guard(p); let r = run('page', p); const q = run('page', p); if (q.ms < r.ms) r = q;
    save[k] = n; top = Math.max(top, r.ms);
    console.log(k.padEnd(30), 'n', String(n).padStart(6), String(size(p)).padStart(6) + 'B', 'counted', String(Math.round(g.work / 1e5)).padStart(4) + 'ms', 'took', String(r.ms).padStart(4) + 'ms', r.mb + 'M', (r.ms / (g.work / 1e5)).toFixed(2), r.ok ? '' : 'FAIL ' + r.code, `depth ${g.depth} cells ${g.cells}`);
  }
  console.log('largest time', top, 'ms');
  if (process.argv[2]) writeFileSync(process.argv[2], JSON.stringify(save));
}
