// The cost of one SSR request in Node (V8, as workerd), with a registry that answers at once: node bench.mjs
import { readFileSync } from 'node:fs';
import { registerHooks } from 'node:module';
registerHooks({ resolve: (s, c, n) => s.startsWith('cloudflare:') ? { url: 'data:text/javascript,export class DurableObject{};export class WorkerEntrypoint{};export class RpcTarget{};export class WorkflowEntrypoint{};export const env={};export const connect=()=>{}', shortCircuit: true } : n(s, c) });
const { makeHandler } = await import('./.roc-cfw/index.js');
const items = (n) => JSON.stringify({ packages: Array.from({ length: n }, (_, i) => ({ first_log_index: i, name: `owner${i}/roc-package-${i}`, state: 'active' })) });
let body = items(20);
globalThis.fetch = async () => new Response(body, { status: 200, headers: { 'content-type': 'application/json' } });
const t0 = performance.now();
const module = await WebAssembly.compile(readFileSync(new URL('./app.wasm', import.meta.url)));
const h = makeHandler(module);
const env = { ASSETS: {} };
const ctx = { waitUntil() {}, passThroughOnException() {} };
const get = async (p) => { const r = await new h(ctx, env).fetch(new Request('https://x.test' + p)); const t = await r.text(); if (r.status >= 500) throw new Error(t); return t; };
await get('/'); console.log(`compile and first page: ${(performance.now() - t0).toFixed(1)} ms`);
for (const [p, n] of [['/', 0], ['/api/packages?q=roc', 20], ['/search?q=roc', 20], ['/search?q=roc', 100]]) {
  body = items(n);
  for (let i = 0; i < 300; i++) await get(p);
  const ts = []; let len = 0;
  for (let i = 0; i < 300; i++) { const t = performance.now(); len = (await get(p)).length; ts.push(performance.now() - t); }
  ts.sort((a, b) => a - b);
  console.log(`${p} (${n} items, ${len} bytes): p50 ${ts[150].toFixed(2)} ms, p99 ${ts[297].toFixed(2)} ms`);
}
