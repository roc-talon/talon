// worker.mjs <site directory of a built copy> <set>: the time of one page in local `wrangler dev`, for READMEs of this machine only.
// A local server is raw.githubusercontent.com, another one is the registry (404 for all). The catalogue is a KV directory of an earlier local run (SEED).
// Sets: `cal` (needs a copy with no guard and no cache: `fits` is not used, `keep_for` is `NoKeep`), `final` (WORST: the file of worst.mjs) and `holes` (the same copy), `stub` (the copy with the kept stub).
import { spawn, execSync } from 'node:child_process';
import { createServer } from 'node:http';
import { readFileSync, rmSync, cpSync, openSync } from 'node:fs';
import { text } from './run.mjs';
const [site, set] = process.argv.slice(2);
const T = new URL('../../..', import.meta.url).pathname, W = `${T}.tmp/s325-guard`, PKG = process.env.PKG ?? '/packages/niclas-ahden/roc-pg';
let now = 'a\n', hits = 0;
const s1 = createServer((q, r) => { hits++; r.end(now); }).listen(8805, '127.0.0.1');
const s2 = createServer((q, r) => { r.statusCode = 404; r.end('{}'); }).listen(8801, '127.0.0.1');
const kv = `${W}/kv-${set}`; rmSync(kv, { recursive: true, force: true }); cpSync(process.env.SEED ?? `${T}.tmp/repotext/kv-default`, kv, { recursive: true }); rmSync(`${kv}/v3/cache`, { recursive: true, force: true });
const logName = `${W}/logs/dev-${set}.log`, log = openSync(logName, 'w');
const dev = spawn('wrangler', ['dev', '--local', '--port', '8799', '--inspector-port', '8798', '--persist-to', kv, '--var', 'README_BASE:http://127.0.0.1:8805', '--var', 'REGISTRY_URL:http://127.0.0.1:8801'], { cwd: site, detached: true, stdio: ['ignore', log, log], env: { ...process.env, CI: '1', WRANGLER_SEND_METRICS: 'false' } });
const stop = () => { try { process.kill(-dev.pid, 'SIGTERM'); } catch {} s1.close(); s2.close(); setTimeout(() => process.exit(0), 1500); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export const get = async (path, ms = 20000) => { const t = performance.now(); try { const r = await fetch(`http://localhost:8799${path}`, { signal: AbortSignal.timeout(ms) }); const b = await r.text(); return { s: r.status, ms: Math.round(performance.now() - t), b }; } catch (e) { return { s: e.name, ms: Math.round(performance.now() - t), b: '' }; } };
const fresh = () => readFileSync(logName, 'utf8').split('\n').filter((l) => /denied|trap|memory|exceeded|stack|error/i.test(l) && !/"msg":"compat"/.test(l));
for (let i = 0; i < 60; i++) { if ((await get('/robots.txt', 3000)).s === 200) break; await sleep(1000); }
const rss = () => { try { return Math.round(execSync(`ps -eo rss,comm | awk '/workerd/ {if ($1>m) m=$1} END {print m/1024}'`)); } catch { return 0; } };
const rows = (await import('./sets.mjs')).default[set]();
let seen = 0;
const show = (k, r, extra = '') => { const l = fresh(); console.log(k.padEnd(40), String(r.s).padStart(5), String(r.ms).padStart(6) + 'ms', String(r.b.length).padStart(8) + 'B', extra, [...new Set(l.slice(seen).map((x) => x.replace(/\x1b\[[0-9;]*m/g, '').slice(0, 130)))].join(' ; ')); seen = l.length; };
if (set === 'stub') await (await import('./sets.mjs')).stub({ get, show, set: (t) => { now = t; }, hits: () => hits, sleep });
else for (const [k, p] of rows) {
  now = 'a\n'; await get(PKG);
  now = text(p); let r = await get(PKG); if (r.s === 200 && r.ms < 1500) { const q = await get(PKG); if (q.ms < r.ms) r = q; }
  now = 'a\n'; const a = await get(PKG); let t = 0; if (a.s !== 200) { const t0 = performance.now(); while ((await get(PKG)).s !== 200 && t < 60000) { await sleep(500); t = Math.round(performance.now() - t0); } }
  show(k, r, `then ${a.s} ${a.ms}ms${t ? `, good again after ${t}ms` : ''}`);
}
stop();
