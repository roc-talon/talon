// Runs the archive test app (worker/archive-test.roc, built wasm) on local archives.
// Usage: node archive-run.mjs <archive-test.wasm> <miniflare dir> <url> <file> [<url> <file> ...]
// The fake GitHub serves each <file> at its <url>, with content-length. No other network.
import { createRequire } from 'node:module';
import { readFileSync, statSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { join, resolve } from 'node:path';
const [wasm, mfDir, ...pairs] = process.argv.slice(2);
const root = resolve(new URL('../..', import.meta.url).pathname);
const tests = join(root, 'worker/tests');
const shim = process.env.SHIM;
const { startApp } = await import(pathToFileURL(join(shim, 'test.mjs')).href);
const files = new Map();
for (let i = 0; i < pairs.length; i += 2) files.set(pairs[i], pairs[i + 1]);
const seen = [];
const app = await startApp({
  dir: tests, shim, wasm: resolve(wasm), config: join(tests, 'wrangler-test.toml'), hooks: 'hooks.js',
  now: 1767225600000, count: [], bindings: {}, ratelimits: {},
  outbound: async (req) => {
    seen.push(`${req.method} ${req.url}`);
    const f = files.get(req.url);
    if (!f) return new Response('no route', { status: 599 });
    return new Response(readFileSync(f), { status: 200, headers: { 'content-type': 'application/octet-stream', 'content-length': String(statSync(f).size) } });
  },
  miniflare: mfDir,
});
try {
  for (const url of files.keys()) {
    const res = await app.fetch(`/archive?url=${encodeURIComponent(url)}`, { method: 'GET' });
    const text = Buffer.from(await res.arrayBuffer()).toString('utf8');
    console.log(`URL ${url}\nSTATUS ${res.status}\nBODY ${text.slice(0, 1500)}\n`);
  }
  console.log('OUTBOUND', JSON.stringify(seen));
} finally {
  await app.close().catch(() => {});
}
