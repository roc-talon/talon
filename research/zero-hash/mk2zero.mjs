// Make a .tar.zst whose BLAKE3 starts with N zero bytes, outside roc.
// Input: a tar made by roc bundle whose main.roc holds "# try 0000000". Each try writes a 7-digit counter there,
// fixes the tar header checksum (same text form as roc: 7 chars right-aligned, then NUL), and wraps the tar
// in one zstd frame with one raw (stored) block. Try and time limits stop the loop.
// Usage: node mk2zero.mjs TEMPLATE.tar ZEROS MAX_TRIES MAX_SECONDS OUTDIR
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { blake3 } from '../../worker/tests/tools/blake3.mjs';
import { rocName, stdName } from './b3.mjs';
const [tplPath, zerosS, maxS, secsS, out] = process.argv.slice(2);
const tar = readFileSync(tplPath); const zeros = +zerosS, max = +maxS, end = Date.now() + 1000 * +secsS;
const marker = Buffer.from('# try 0000000'); const at = tar.indexOf(marker) + 6;
if (at < 6) throw new Error('marker not found');
const hdr = Math.floor(at / 512) * 512 - 512; // header of the file that holds the marker
function fixSum(t) {
  t.fill(0x20, hdr + 148, hdr + 156); let s = 0; for (let i = hdr; i < hdr + 512; i++) s += t[i];
  Buffer.from(s.toString(8).padStart(7, ' ') + '\0').copy(t, hdr + 148);
}
function frame(t) {
  const fcs = t.length - 256; if (fcs < 0 || fcs > 0xffff) throw new Error('size');
  const h = Buffer.from([0x28, 0xb5, 0x2f, 0xfd, 0x60, fcs & 255, fcs >> 8]);
  const bh = (t.length << 3) | 1; // last block, raw
  return Buffer.concat([h, Buffer.from([bh & 255, (bh >> 8) & 255, (bh >> 16) & 255]), t]);
}
const t = Buffer.from(tar);
for (let i = 0; i < max; i++) {
  if (Date.now() > end) { console.log(`time limit at try ${i}`); process.exit(3); }
  Buffer.from(String(i).padStart(7, '0')).copy(t, at); fixSum(t);
  const z = frame(t); const h = blake3(z);
  let ok = true; for (let k = 0; k < zeros; k++) if (h[k] !== 0) ok = false;
  if (ok && h[zeros] !== 0) {
    mkdirSync(out, { recursive: true }); const name = rocName(h);
    writeFileSync(`${out}/${name}.tar.zst`, z);
    console.log(`hit try ${i} hex ${Buffer.from(h).toString('hex')} roc ${name} (${name.length}) std ${stdName(h)} (${stdName(h).length})`);
    process.exit(0);
  }
}
console.log(`no hit in ${max} tries`); process.exit(1);
