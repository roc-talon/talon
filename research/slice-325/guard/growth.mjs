// growth.mjs [name part] : each cost pattern at 4, 8, 16, 32, 64 and 128 KB, for `Md.parse` alone (md) and the whole path (page).
// A series stops when the next size would pass 3 s if it is quadratic, when a run fails, or over 700 MB.
import { run, size } from './run.mjs';
const f = Math.floor;
const lines = (pre, l) => (n) => [[pre], [l, f((n - pre.length) / l.length)]];
const half = (a, b, z = '') => (n) => [[a, f(n / 2 / a.length)], [b, f(n / 2 / b.length)], [z]];
const fixed = (mk) => mk;
export const cases = {
  // lines of one leaf
  'para lines a': lines('', 'a\n'), 'para lines 60 bytes': lines('', 'a'.repeat(59) + '\n'),
  'fence lines': lines('```\n', 'a\n'), 'fence blank lines': lines('```\n', '\n'), 'indented lines': lines('', '    a\n'), 'indented blanks': (n) => [['    a\n'], ['\n', n - 12], ['    a\n']],
  'html lines': lines('<div>\n', 'a\n'), 'pre blank lines': lines('<pre>\n', '\n'), 'table rows 1 col': lines('|a|\n|-|\n', 'a\n'),
  'lazy lines in quotes': lines('>'.repeat(50) + 'a\n', 'a\n'), 'item lines': lines('- a\n', '  a\n'), 'CR LF lines': lines('', 'a\r\n'), 'CR only': lines('', 'a\r'),
  'setext after long para': (n) => [['a\n', f(n / 2)], ['=\n']],
  // definitions
  'defs in one para': lines('', '[a]: b\n'), 'one def, 1 KB refs, then lines': (n) => [['[a]: '], ['&zzzz;', 160], ['\n'], ['b\n', f((n - 970) / 2)]],
  'def with long dest': (n) => [['[a]: '], ['b', n], ['\n']], 'def, long title, lines': (n) => [['[a]: b "\n'], ['c\n', f(n / 2)], ['"\n']],
  'many defs, many uses': (n) => [[Array.from({ length: f(n / 24) }, (_, i) => `[a${i}]: b\n\n`).join('')], [Array.from({ length: f(n / 24) }, (_, i) => `[a${i}]\n\n`).join('')]],
  'long dest x uses': (n) => [['[a]: '], ['b', f(n / 2)], ['\n\n'], ['[a]\n\n', f(n / 10)]],
  'long title x uses': (n) => [['[a]: b "'], ['c', f(n / 2)], ['"\n\n'], ['[a]\n\n', f(n / 10)]],
  // blocks
  'rules': lines('', '---\n'), 'items': lines('', '- a\n'), 'paras': lines('', 'a\n\n'), 'html blocks': lines('', '<p>\n\n'), 'fences': lines('', '```\n'), 'equal headings': lines('', '# a\n'), 'equal headings 60 b': lines('', '# ' + 'a'.repeat(57) + '\n'), 'setext': lines('', 'a\n=\n'), 'new list each line': lines('', '- a\n+ a\n'), 'html start lines': lines('a\n', '<a\n'),
  // nesting
  'quotes in one line': (n) => [['>', n], ['a\n']], 'items in one line': (n) => [['- ', f(n / 2)], ['a\n']],
  'deep item, blank lines': (n) => [['- ', f(n / 4)], ['a\n'], ['\n', f(n / 2)]], 'quotes 100 x lines': (n) => [['>'.repeat(100) + 'a\n', f(n / 102)]], 'quotes 100 x blank quotes': (n) => [['>'.repeat(100) + '\n', f(n / 101)]],
  'nested stars': (n) => [['*', f(n / 2)], ['a'], ['*', f(n / 2)]], 'nested images': (n) => [['![', f(n / 6)], ['a'], ['](b)', f(n / 6)]], 
  // inline scans
  'escapes': lines('', '\\('), 'escapes, then ]': half('\\(', ']'), 'escapes, then [a]': half('\\(', '[a]'), 'escapes, then a*': half('\\(', 'a*'), 'escapes, then *a*': half('\\(', ' *a*'), 
  'escaped ticks': lines('', '\\``'), 'open comments': lines('a ', '<!--'), 'open <?': lines('a ', '<?'), 'open <!A': lines('a ', '<!A'), 'open cdata': lines('a ', '<![CDATA['),
  'nested brackets around text': (n) => [['[', f(n / 4)], ['a ', f(n / 4)], [']', f(n / 4)]], 'ticks of each length': (n) => [[Array.from({ length: f(Math.sqrt(2 * n)) }, (_, i) => '`'.repeat(i + 1)).join(' ')]],
  'open attribute': lines('a ', '<a b="'), 'many attributes': (n) => [['a <a'], [' b', f(n / 2)], ['>']], 'dest parens': lines('a', ']('), 'links': lines('', '[a](b) '), 'title open': lines('a', '](b "'), 'long dest': (n) => [['[a]('], ['b', n], [')']], 'long title': (n) => [['[a](b "'], ['b', n], ['")']],
  'soft breaks spaces': (n) => [['a'], [' ', n], ['\n']], 'spaces': (n) => [['a'], [' ', n], ['a']], 'one long word': (n) => [['a', n]], 'unknown refs': lines('a', '&zzzz;'), 'known refs': lines('a', '&zwnj;'), 'long refs': lines('a', '&aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa;'),
  // autolinks
  'www': lines('', 'www.a.b '), 'www bad domain': lines('', '_www.'), 'emails': lines('', 'a@b.c '), 'at signs': lines('', 'a@'), 'dots at': (n) => [['.', f(n / 2)], ['@', f(n / 2)]], 'www then ;': (n) => [['www.a.b'], ['&a;', f(n / 3)]], 'www then )': (n) => [['www.a.b'], [')', n]], 'open parens': lines('', '('), 'angle uris': lines('', '<ab:c>'),
  // tables
  'table n x n': (n) => { const c = f(n / 5); return [['|', c], ['\n'], ['|-', c - 1], ['|\n'], ['a\n', c]]; },
  'cells': lines('|a|a|a|a|a|\n|-|-|-|-|-|\n', '|a|a|a|a|a|\n'),
  // our mapping
  'b pairs': lines('a ', '<b>x</b> '), 'open b': lines('a ', '<b>'), 'pre: b pairs and blanks': lines('<pre>\n', '<b>x</b>\n\n'), 'pre: h1 pairs': lines('<pre>\n', '<h1>x</h1>\n'), 'pre: img': lines('<pre>\n', '<img src=a>\n'), 'div: many attributes': (n) => [['<div'], [' b', f(n / 2)], ['>\n']], 'div: open comments': lines('<div>\n', '<!--'), 'div: open quote': lines('<div>\n', '<a b="'), 'div: script': lines('<div>\n', '<script>'), 'div: refs': lines('<div>\n', '&amp;'), 'div: &': lines('<div>\n', '&'),
  'images': lines('', '![a](b) '), 'control bytes': lines('', '\u0001'), 'quotes': lines('```\n', '"'),
};
if (process.argv[1].endsWith('growth.mjs')) for (const [k, mk] of Object.entries(cases)) {
  if (process.argv[2] && !k.includes(process.argv[2])) continue;
  for (const mode of (process.env.MODES ?? 'md,page').split(',')) {
    const out = []; let last = 0;
    for (const kb of [4, 8, 16, 32, 64, 128]) {
      if (last * 4 > 3500) { out.push('stop'); break; }
      const r = run(mode, mk(kb * 1024 - 16));
      out.push(r.ok ? `${r.ms}ms ${r.mb}M` : `FAIL ${r.code} ${r.ms}ms ${r.mb}M`);
      if (!r.ok || r.ms > 3000 || r.mb > 700) break;
      last = r.ms;
    }
    console.log(k.padEnd(32), mode.padEnd(5), out.join(' | '));
  }
}
