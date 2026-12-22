// run.mjs: one run of the native probe. A text is a list of [piece, count]. A run has 5 s; the memory cap is that of the scope.
import { spawnSync } from 'node:child_process';
const PROBE = process.env.PROBE ?? new URL('../../../.tmp/s325-guard/native/probe', import.meta.url).pathname;
export const cut = (pieces) => pieces.flatMap(([s, c = 1]) => Buffer.byteLength(s) < 131000 ? [[s, c]] : s.match(/[^]{1,60000}/g).map((x) => [x, 1]));
export const run = (mode, pieces) => {
  const r = spawnSync('/usr/bin/time', ['-f', '%U %M', 'timeout', '5', PROBE, mode, ...cut(pieces).flatMap(([s, c]) => [s, String(c)])], { encoding: 'utf8', maxBuffer: 1e8 });
  const [s, kb] = r.stderr.trim().split('\n').at(-1).split(' ').map(Number);
  return { ok: r.status === 0, ms: Math.round(s * 1000), mb: Math.round(kb / 1024), out: r.stdout.trim(), code: r.status };
};
export const text = (pieces) => pieces.map(([s, c = 1]) => s.repeat(c)).join('');
export const size = (pieces) => pieces.reduce((n, [s, c = 1]) => n + Buffer.byteLength(s) * c, 0);
