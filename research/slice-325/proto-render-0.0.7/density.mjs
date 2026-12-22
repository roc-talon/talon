// density.mjs <ssr binary> <dir>: how dense real READMEs are, for the guard before the parse (S-93). Numbers only.
import { spawnSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
let block = 0, inline = 0, all = 0, slow = 0, lines = 0;
for (const f of readdirSync(process.argv[3])) {
  const t = readFileSync(`${process.argv[3]}/${f}`, 'utf8');
  lines = Math.max(lines, t.split('\n').length);
  block = Math.max(block, t.split('\n').filter((l) => /^[ \t>]*([-+*#>|_=]|\d+[.)])/.test(l)).length);
  for (const p of t.split(/\n[ \t]*\n/)) inline = Math.max(inline, (p.match(/[[\]*_`!<&]/g) ?? []).length);
  all = Math.max(all, (t.match(/[[\]*_`!<&]/g) ?? []).length);
  const a = performance.now(); spawnSync(process.argv[2], [t]); slow = Math.max(slow, performance.now() - a);
}
console.log({ 'lines, max': lines, 'lines that start with a block marker, max': block, 'inline markers in one paragraph, max': inline, 'inline markers in one file, max': all, 'slowest run ms (process start, parse, rules, JSON, render)': Math.round(slow) });
