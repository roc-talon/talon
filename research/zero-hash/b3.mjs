// Print, for each file: blake3 hex, the roc name (base58 of the number, as roc bundle.zig encodes), and the standard base58 (a leading 1 per zero byte).
// Usage: node b3.mjs FILE...
import { readFileSync } from 'node:fs';
import { blake3, base58 } from '../../worker/tests/tools/blake3.mjs';
const A = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';
export function rocName(bytes) {
  let n = 0n; for (const b of bytes) n = n * 256n + BigInt(b);
  if (n === 0n) return '1';
  let s = ''; while (n > 0n) { s = A[Number(n % 58n)] + s; n /= 58n; } return s;
}
export function stdName(bytes) {
  let z = 0; while (z < bytes.length && bytes[z] === 0) z++;
  return '1'.repeat(z) + (z === bytes.length ? '' : rocName(bytes.slice(z)));
}
if ((process.argv[1] ?? '').endsWith('b3.mjs')) for (const f of process.argv.slice(2)) {
  const h = blake3(readFileSync(f));
  console.log([f, Buffer.from(h).toString('hex'), rocName(h), stdName(h), base58(h)].join(' '));
}
