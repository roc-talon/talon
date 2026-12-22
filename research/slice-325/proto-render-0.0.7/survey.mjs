// survey.mjs <ssr binary> <dir of READMEs (not committed)>: sizes and shapes of the data of each README. Prints numbers only.
import { execFileSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
import { brotliCompressSync } from 'node:zlib';
const [ssr, dir] = process.argv.slice(2);
const rows = [];
for (const f of readdirSync(dir).filter((x) => x.endsWith('.md'))) {
  const text = readFileSync(`${dir}/${f}`, 'utf8');
  const d = JSON.parse(execFileSync(ssr, [text], { maxBuffer: 1e8 }));
  const doc = JSON.parse(d.flags);
  let nodes = 0, elems = 0, deep = 0, rowsMax = 0, cols = 0, code = 0, chars = 0;
  const inl = (xs) => xs.forEach((x) => { nodes++; const [k, v] = typeof x === 'string' ? [x] : Object.entries(x)[0]; if (k === 'Emph' || k === 'Strong') inl(v); else if (k === 'Link') { chars += v.href.length; inl(v.content); } else if (k === 'Text' || k === 'Code') chars += v.length; });
  const blk = (xs, d) => xs.forEach((x) => { nodes++; const [k, v] = typeof x === 'string' ? [x] : Object.entries(x)[0];
    if (k === 'Para') inl(v); else if (k === 'Heading') inl(v.content); else if (k === 'Quote') blk(v, d);
    else if (k === 'Code') { code += v.text.length; chars += v.text.length; }
    else if (k === 'Items') { deep = Math.max(deep, d + 1); v.items.forEach((i) => { nodes++; blk(i, d + 1); }); }
    else if (k === 'Table') { rowsMax = Math.max(rowsMax, v.rows.length); cols = Math.max(cols, v.head.length); [v.head, ...v.rows].forEach((r) => { nodes++; r.forEach((c) => { nodes++; inl(c); }); }); } });
  blk(doc.blocks, 0);
  const wire = JSON.stringify(d.flags).replaceAll('<', '\\u003c');
  rows.push({ f, md: Buffer.byteLength(text), equal: d.equal, fits: d.fits, cut: d.cut, nodes, chars, deep, rowsMax, cols, json: Buffer.byteLength(d.flags), wire: Buffer.byteLength(wire), html: Buffer.byteLength(d.html), br: brotliCompressSync(wire + d.html).length, copy: code });
}
rows.sort((a, b) => a.md - b.md);
const at = (k, q) => rows.map((r) => r[k]).sort((a, b) => a - b)[Math.min(rows.length - 1, Math.floor(q * rows.length))];
console.log('READMEs', rows.length, 'round trip equal', rows.filter((r) => r.equal).length, 'pass the guard', rows.filter((r) => r.fits).length, 'cut', rows.filter((r) => r.cut).length);
for (const k of ['md', 'nodes', 'chars', 'deep', 'rowsMax', 'cols', 'json', 'wire', 'html', 'copy', 'br']) console.log(k.padEnd(8), 'median', at(k, 0.5), 'p90', at(k, 0.9), 'max', at(k, 1));
console.log('nodes per KB of Markdown, max', Math.max(...rows.map((r) => r.nodes / (r.md / 1024))).toFixed(0));
