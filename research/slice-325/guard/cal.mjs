// cal.mjs: the unit costs. Each line: a pattern near the size that the limits allow, its counts, the time, and the time per unit of its main count.
import { run, size } from './run.mjs';
const f = Math.floor;
const rows = [
  // [name, pieces, main count]
  ...[1000, 2000, 3000].flatMap((t) => [
    ['T^2 links', [['[a](b) ', f(t / 2)]], t * t], ['T^2 images', [['![a](b) ', f(t / 3)]], t * t], ['T^2 *a*', [['*a* ', f(t / 2)]], t * t], ['T^2 **a*', [['**a*', f(t / 3)]], t * t], ['T^2 a*b_', [['a*b_c', f(t / 2)]], t * t],
    ['T^2 a* closers', [['a*', t]], t * t], ['T^2 esc then ]', [['\\(', f(t / 2)], [']', f(t / 2)]], t * t], ['T^2 esc then [a]', [['\\(', f(t / 2)], ['[a]', f(t / 4)]], t * t], ['T^2 esc then [a](b)', [['\\(', f(t / 2)], ['[a](b)', f(t / 4)]], t * t], ['T^2 esc then *a*', [['\\(', f(t / 2)], [' *a*', f(t / 4)]], t * t],
    ['T^2 *a then a*', [['*a ', f(t / 2)], [' a*', f(t / 2)]], t * t], ['T^2 <b>', [['<b>', t]], t * t], ['T^2 [ then *a*', [['[', f(t / 2)], [' *a*', f(t / 4)]], t * t], ['T^2 ` pairs', [['`a` ', f(t / 2)]], t * t], ['T^2 &lt;', [['&lt; ', t]], t * t]]),
  ...[[200, 100000], [1000, 20000]].flatMap(([k, b]) => [
    ['K*B nested [ ]', [['[', k], ['a ', b / 2], [']', k]], k * b], ['K*B nested [ ], one word', [['[', k], ['a', b], [']', k]], k * b], ['K*B ](', [['a']  , ['](', k], ['a', b]], k * b], ['K*B [](, long', [['[a](', k], ['a', b]], k * b], ['K*B [](b "', [['[a](b "\\', k], ['a', b]], k * b],
    ['O*B <!--', [['a'], ['<!--', k], ['a', b]], k * b], ['O*B <?', [['a'], ['<?', k], ['a', b]], k * b], ['O*B <!A', [['a'], ['<!A', k], ['a', b]], k * b], ['O*B <![CDATA[', [['a'], ['<![CDATA[', k], ['a', b]], k * b], ['O*B <a b="', [['a'], ['<a b="', k], ['a', b]], k * b], ['O*B <a:', [['a'], ['<ab:', k], ['a', b]], k * b],
    ['G*B \\``', [['\\``', k], ['a', b]], k * b]]),
  ...[500, 1000, 2000].flatMap((l) => [
    ['L^2 a', [['a\n', l]], l * l], ['L^2 a CRLF', [['a\r\n', l]], l * l], ['L^2 items', [['- a\n', l]], l * l], ['L^2 item lines', [['- a\n'], ['  a\n', l - 1]], l * l], ['L^2 new lists', [['- a\n+ a\n', l / 2]], l * l], ['L^2 <a', [['a\n'], ['<a\n', l]], l * l], ['L^2 setext', [['a\n=\n', l / 2]], l * l], ['L^2 fence blanks', [['```\n'], ['\n', l]], l * l], ['L^2 pre blanks', [['<pre>\n'], ['\n', l]], l * l], ['L^2 fences', [['```\n', l]], l * l], ['L^2 quotes', [['> a\n\n', l / 2]], l * l], ['L^2 table', [['|a|\n|-|\n'], ['a\n', l]], l * l], ['L^2 paras', [['a\n\n', l / 2]], l * l], ['L^2 deep items, blanks', [['- '.repeat(50) + 'a\n'], ['\n', l]], l * l], ['L^2 quotes x50', [['>'.repeat(50) + '\n', l]], l * l], ['L^2 deep items, lines', [['- '.repeat(50) + 'a\n'], [' '.repeat(100) + 'a\n', f(l / 2)]], l * l / 4],
    ['H^2 headings', [['# a\n', l]], l * l], ['H^2 headings 60', [['# ' + 'a'.repeat(58) + '\n', l]], l * l], ['H^2 -', [['a\n-\n', l / 2]], l * l / 4]]),
  ...[500, 1000].flatMap((l) => [
    ['D defs', [['[a]: b\n', l]], l * l * 7], ['D defs <b> "c"', [['[a]: <b> "c"\n', l]], l * l * 13], ['D long label', [['[' + 'a '.repeat(490) + ']: b\n'], ['a\n', l]], l * (985 + 2 * l)], ['D long dest', [['[a]: '], ['b', 3000], ['\n'], ['a\n', l]], l * (3000 + 2 * l)], ['D long title', [['[a]: b "'], ['c', 3000], ['"\n'], ['a\n', l]], l * (3000 + 2 * l)], ['D title lines', [['[a]: b "\n'], ['c\n', l], ['"\n']], l * l * 2], ['D escapes', [['[a]: '], ['\\(', 1500], ['\n'], ['a\n', l]], l * (3000 + 2 * l)]]),
  ['D*A &zzzz;', [['[a]: '], ['&zzzz;', 20], ['\n'], ['a\n', 500]], 20 * 500], ['D*A &a;', [['[a]: '], ['&a;', 20], ['\n'], ['a\n', 500]], 20 * 500], ['A &a;', [['a'], ['&a;', 20000]], 20000], ['A &a; in html', [['<pre>'], ['&a;', 20000]], 20000], ['A in title', [['[a](b "'], ['&a;', 20000], ['")']], 20000],
  ['O file^2', [['<pre>\n'], ['<b>x</b> '.repeat(5) + '\n\n', 1000]], 1e8], ['O file^2 img', [['<pre>\n'], ['<img src=a> '.repeat(10) + '\n\n', 1000]], 1e8], ['O file^2 b in b', [['<pre>\n'], ['<b><i> '.repeat(5) + '\n\n', 1000]], 1e8], ['O file^2 h1', [['<pre>\n'], ['<h1>x</h1> '.repeat(5) + '\n\n', 1000]], 1e8],
  ['cells', [['|', 1000], ['\n'], ['|-', 999], ['|\n'], ['a\n', 100]], 1e5], ['cells wide', [['|', 20000], ['\n'], ['|-', 19999], ['|\n'], ['a\n', 5]], 1e5], ['cells full', [['|a|a|a|a|a|a|a|a|a|a|\n|-|-|-|-|-|-|-|-|-|-|\n'], ['|a|a|a|a|a|a|a|a|a|a|\n', 1000]], 1e4],
];
for (const [k, p, n] of rows) {
  if (process.argv[2] && !k.includes(process.argv[2])) continue;
  let b = run('page', p); if (b.ms < 1500) { const c = run('page', p); if (c.ms < b.ms) b = c; }
  console.log(k.padEnd(26), String(size(p)).padStart(6), 'B', String(n).padStart(9), String(b.ms).padStart(5) + 'ms', (b.ms * 1e6 / n).toFixed(1).padStart(8) + ' ns/unit', b.mb + 'M', b.ok ? '' : 'FAIL ' + b.code);
}
