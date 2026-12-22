// growth.mjs <ssr binary>: the time of parse + rules for repeated patterns at 15, 30 and 60 KB. Bounded: 3 s for each run, stops a pattern at the first timeout.
import { spawnSync } from 'node:child_process';
const ssr = process.argv[2];
const cases = {
  'plain text': 'some words here ', 'same heading': '# a\n', 'headings, no text': '#\n', 'rules': '---\n\n', 'list items': '- a\n', 'nested quotes': null, 'nested list': null,
  'table rows': null, 'table cells': null, 'open brackets': '[', 'links': '[a](b) ', 'stars': '*a ', 'star runs': '**a*', 'underscores': '_a_ ', 'backticks': null, 'html b': '<b>', 'html b pairs': '<b>x</b> ', 'open tag': '<a ', 'comments': '<!-- ', 'html block': null, 'ampersands': '&amp;', 'www': 'www.a.b ', 'at signs': 'a@b.c ', 'dots': 'http://a.b/' , 'ref defs': null,
};
const fill = (s, n) => s.repeat(Math.ceil(n / s.length)).slice(0, n);
const make = (k, n) => k === 'nested quotes' ? '>'.repeat(200) + ' a\n' + fill('word ', n) : k === 'nested list' ? Array.from({ length: 100 }, (_, i) => ' '.repeat(2 * i) + '- a\n').join('') + fill('word ', n)
  : k === 'table rows' ? '|a|b|\n|-|-|\n' + fill('||\n', n) : k === 'table cells' ? fill('|a', 400) + '|\n' + fill('|-', 400) + '|\n' + fill('||\n', n)
  : k === 'backticks' ? Array.from({ length: Math.floor(Math.sqrt(2 * n)) }, (_, i) => '`'.repeat(i + 1)).join(' ').slice(0, n)
  : k === 'html block' ? '<div>\n' + fill('<p><b>x</b> &lt; <img src=a>\n', n) : k === 'ref defs' ? Array.from({ length: n / 12 | 0 }, (_, i) => `[a${i}]: b\n\n`).join('') : fill(cases[k], n);
for (const k of Object.keys(cases)) {
  const out = [];
  for (const kb of [15, 30, 60]) {
    const t = performance.now();
    const r = spawnSync(ssr, [make(k, kb * 1000)], { timeout: 3_000, maxBuffer: 1e8 });
    const ms = Math.round(performance.now() - t);
    if (r.status !== 0) { out.push(`${kb}KB: ${r.signal ?? r.status ?? r.error?.code} after ${ms}`); break; }
    const d = JSON.parse(r.stdout);
    out.push(`${kb}KB ${ms}ms html ${Math.round(d.html.length / 1000)}K${d.cut ? ' cut' : ''}`);
  }
  console.log(k.padEnd(18), out.join(' | '));
}
