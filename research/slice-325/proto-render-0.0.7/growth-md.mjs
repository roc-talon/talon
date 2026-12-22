// growth-md.mjs <mdonly binary>: the time of `Md.parse` alone, ids on and off, at 7.5, 15, 30 and 60 KB. Each run at most 5 s.
import { spawnSync } from 'node:child_process';
const cases = { 'plain text': 'some words here ', 'same heading': '# a\n', 'rules': '---\n\n', 'list items': '- a\n', 'one-line paragraphs': 'a\n\n', 'links': '[a](b) ', 'emphasis': '_a_ ', 'html tags': '<b>x</b> ', 'www': 'www.a.b ' };
for (const [k, s] of Object.entries(cases)) for (const mode of ['ids', 'noids']) {
  if (mode === 'ids' && !k.includes('heading')) continue;
  const out = [];
  for (const kb of [7.5, 15, 30, 60]) {
    const text = s.repeat(kb * 1000 / s.length);
    const t = performance.now();
    const r = spawnSync(process.argv[2], [text, mode], { timeout: 5000 });
    out.push(`${kb}KB ${r.status === 0 ? Math.round(performance.now() - t) + 'ms' : r.signal}`);
    if (r.status !== 0) break;
  }
  console.log(k.padEnd(20), mode.padEnd(6), out.join(' | '));
}
