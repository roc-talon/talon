// A fake registry for the checks of slice 312b (description, tags, licence): node fake-registry.mjs <port> [page size]
// It gives `GET /v1/repos` (Registry R-AP84, G8) from the fixtures below, 2 items to a page, and passes every other GET to the live registry.
// The live registry has no `/v1/repos` yet. `FAIL=404|500|json` makes the route fail, for the check of the keep-the-texts rule.
// Use: node tests/e2e/fake-registry.mjs 8801
//      REGISTRY_URL=http://localhost:8801 wrangler dev --local --test-scheduled --port 8799 --persist-to .tmp/wrangler-fake --var REGISTRY_URL:http://localhost:8801
//      then open http://localhost:8799/__scheduled?cron=*/5+*+*+*+*  until the log says `left: 0`, and run: FAKE_REGISTRY=1 node tests/e2e/e2e.mjs http://localhost:8799 repo_text
import { createServer } from 'node:http';

const [port = '8801', size = '2'] = process.argv.slice(2);
const LIVE = 'https://registry.roc-talon.org';

// Sorted by name in byte order (G8). The names are packages of the live registry.
export const REPOS = [
  { name: 'karakatiza666/roc-boink', description: 'Native <desktop> apps in Roc', tags: ['ui', 'desktop'], license: 'MIT' },
  { name: 'lukewilliamboswell/roc-parser', description: 'Parser combinators </script><script>alert(1)</script> "quoted" \'single\' {hole} &amp; end', tags: ['parsing', 'combinators'], license: 'UPL-1.0' },
  { name: 'roc-lang/basic-cli', description: 'Command-line platform for Roc', tags: ['cli', 'platform'], license: 'UPL-1.0' },
  { name: 'roc-lang/path', description: null, tags: [], license: null },
];

createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');
  if (url.pathname === '/v1/repos') {
    const fail = process.env.FAIL;
    if (fail === '404') { res.writeHead(404); return res.end('{"error":"not-found"}'); }
    if (fail === '500') { res.writeHead(500); return res.end('boom'); }
    if (fail === 'json') { res.writeHead(200, { 'content-type': 'application/json' }); return res.end('{"repos":['); }
    const after = (url.searchParams.get('after') ?? '').toLowerCase();
    const rest = REPOS.filter((r) => r.name > after);
    const page = rest.slice(0, Number(size));
    res.writeHead(200, { 'content-type': 'application/json', 'cache-control': 'max-age=0' });
    return res.end(JSON.stringify({ repos: page, more: rest.length > page.length }));
  }
  const r = await fetch(LIVE + req.url, { method: req.method, headers: { accept: req.headers.accept ?? '*/*' } });
  res.writeHead(r.status, { 'content-type': r.headers.get('content-type') ?? 'application/json' });
  res.end(Buffer.from(await r.arrayBuffer()));
}).listen(Number(port), () => console.log(`fake registry on ${port}`));
