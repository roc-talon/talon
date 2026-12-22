// show.mjs: reads the JSON of `ssr` and prints the sizes, and the HTML with -v.
import { readFileSync } from 'node:fs';
import { brotliCompressSync } from 'node:zlib';
const d = JSON.parse(readFileSync(0, 'utf8'));
console.log(JSON.stringify({ equal: d.equal, cut: d.cut, flags: Buffer.byteLength(d.flags), html: Buffer.byteLength(d.html), br: brotliCompressSync(d.flags + d.html).length }));
if (process.argv[2]) console.log(d.html.replace(/ class="[^"]*"/g, ''));
