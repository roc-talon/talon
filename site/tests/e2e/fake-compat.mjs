// A fake registry for the checks of slice 340 (CC1 to CC3, the test results in the Cache API): node fake-compat.mjs [port]
// `GET /v1/toolchains` and `GET /v1/artifacts/{hash}/compat` come from the fixtures below, the same for each hash. Each other GET goes to the live registry (read only).
// `GET /__log` gives the number of GETs for each path since the last reset (JSON). `GET /__reset` clears it. `GET /__fail?n=1` makes the next n `/compat` answers 500.
// It gives 404 for each README.md, so that a site with `README_BASE` on it asks no other host.
// Use: node tests/e2e/fake-compat.mjs 8806
//      wrangler dev --local --test-scheduled --port 8799 --persist-to <a new directory> --var REGISTRY_URL:http://localhost:8806 --var README_BASE:http://localhost:8806
//      then the cron until `left: 0` (see fake-registry.mjs), and: FAKE_COMPAT=http://localhost:8806 node tests/e2e/e2e.mjs http://localhost:8799 compat_cache
// The site keeps the results for 5 minutes, so each run needs a new `--persist-to` directory.
import { createServer } from 'node:http';

const [port = '8806'] = process.argv.slice(2);
const LIVE = 'https://registry.roc-talon.org';
const NIGHTLIES = ['nightly-2026-11-01-aaaaaaa', 'nightly-2026-11-02-bbbbbbb'];
// No Roc release has the number 9.9.9, so a page that shows it has the results of this fake.
export const STABLE = '9.9.9';

let log = {};
let fail = 0;
const run = (hash, from, to) => ({ error_digest: null, from, hash, result: 'pass', source: 'bot', target: 'any', to });

createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');
  const send = (status, body) => { res.writeHead(status, { 'content-type': 'application/json', 'cache-control': 'max-age=0' }); res.end(JSON.stringify(body)); };
  if (url.pathname === '/__log') return send(200, log);
  if (url.pathname === '/__reset') { log = {}; fail = 0; return send(200, {}); }
  if (url.pathname === '/__fail') { fail = Number(url.searchParams.get('n') ?? '1'); return send(200, {}); }
  log[url.pathname] = (log[url.pathname] ?? 0) + 1;
  const hash = /^\/v1\/artifacts\/([^/]+)\/compat$/.exec(url.pathname)?.[1];
  if (hash) {
    if (fail > 0) { fail--; return send(500, { error: 'boom' }); }
    return send(200, { hints: [], runs: [run(hash, NIGHTLIES[0], NIGHTLIES[1]), run(hash, STABLE, STABLE)] });
  }
  if (url.pathname === '/v1/toolchains') return send(200, { toolchains: NIGHTLIES.map((tag) => ({ tag })) });
  if (url.pathname.endsWith('/README.md')) return send(404, {});
  try {
    const live = await fetch(LIVE + req.url, { headers: { accept: 'application/json' } });
    res.writeHead(live.status, { 'content-type': live.headers.get('content-type') ?? 'application/json' });
    res.end(Buffer.from(await live.arrayBuffer()));
  } catch (e) {
    send(502, { error: String(e) });
  }
}).listen(Number(port), () => console.log(`fake compat on ${port}`));
