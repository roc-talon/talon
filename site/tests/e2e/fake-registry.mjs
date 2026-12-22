// A fake registry for the checks of slice 312b (description, tags, licence): node fake-registry.mjs <port> [page size]
// It gives `GET /v1/repos` (Registry R-AP84, G8) from the fixtures below, 2 items to a page, and passes every other GET to the live registry.
// The live registry has no `/v1/repos` yet. `FAIL=404|500|json` makes the route fail, for the check of the keep-the-texts rule.
// It removes the member `about` (R-AP2) from each live artifact: the `package.toml` of a live release wins over the fixtures (R-MD1) and would change with each release.
// The site keeps `about` in its catalogue, so use a `--persist-to` directory that has no catalogue from another registry.
// Slice 314c3 (Design Q724): `APPS=1` adds 3 fake repositories to `GET /v1/releases?after=`: an app in a bare file is in the member `apps`, never in `releases`. See `FAKE_APPS` below.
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

// Slice 314c3: the fake rows of `APPS=1`. The registry gives a bare app in `apps` with the derived group (`.../{v}/<derived>-`) and the real URL (`.../<hash>.tar.zst`).
// fake-joy: a platform in `releases` and an app in `apps` (log indexes BASE+1, BASE+2, in the last live page).
// fake-solo: an app alone, `releases` empty, on a page of its own (BASE+4): the last row of the page is in `apps`.
// fake-yanked: an app alone and yanked by the author (BASE+5): still Gone (S-6, C3d).
// fake-retired: an app alone and yanked by the operator (BASE+6): a retired group (Site S-111, S-112, slice 333, C3c): no package, 404.
const BASE = 900_000;
const row = (log_index, owner, repo, group_tail, hash, kind, extra = {}) => ({
  group: `github.com/${owner}/${repo}/releases/download/{v}/${group_tail}`, hash, kind, log_index, provenance: ['ingest'], published_at: 1_795_000_000_000 + log_index,
  repo: `${owner}/${repo}`, roc_version: null, series: '1.0', tag: '1.0.0', url: `https://github.com/${owner}/${repo}/releases/download/1.0.0/${hash}.tar.zst`,
  version: '1.0.0', withdrawn: null, yank_reason: null, yanked: false, ...extra,
});
export const FAKE_APPS = {
  platform: row(BASE + 1, 'fake-owner', 'fake-joy', '', 'FakeJoyPlatformHash1111111111111111111111111', 'platform'),
  app: row(BASE + 2, 'fake-owner', 'fake-joy', 'fake-joy-', 'FakeJoyAppHash1111111111111111111111111111', 'app'),
  solo: row(BASE + 4, 'fake-owner', 'fake-solo', 'fake-solo-', 'FakeSoloAppHash11111111111111111111111111', 'app'),
  yanked: row(BASE + 5, 'fake-owner', 'fake-yanked', 'fake-yanked-', 'FakeYankedAppHash111111111111111111111111', 'app', { yanked: true, yank_reason: 'broken', yanked_by: 'author' }),
  retired: row(BASE + 6, 'fake-owner', 'fake-retired', 'fake-retired-', 'FakeRetiredAppHash11111111111111111111111', 'app', { yanked: true, yank_reason: 'superseded by the renamed group', yanked_by: 'operator' }),
};
const FACTS = {
  [FAKE_APPS.platform.hash]: { kind: 'platform', exposed: ['Joy'], target_names: ['x64mac'] },
  [FAKE_APPS.app.hash]: { kind: 'app', exposed: [], target_names: [] },
  [FAKE_APPS.solo.hash]: { kind: 'app', exposed: [], target_names: [] },
  [FAKE_APPS.yanked.hash]: { kind: 'app', exposed: [], target_names: [] },
  [FAKE_APPS.retired.hash]: { kind: 'app', exposed: [], target_names: [] },
};

createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');
  if (process.env.APPS) {
    const hash = /^\/v1\/artifacts\/([^/]+)$/.exec(url.pathname)?.[1];
    if (hash && FACTS[hash]) {
      const f = FACTS[hash];
      res.writeHead(200, { 'content-type': 'application/json', 'cache-control': 'max-age=0' });
      return res.end(JSON.stringify({ artifact: { deps: [], exposed: f.exposed, hash, kind: f.kind, platform_hash: null, roc_pin: null, size: 1000, target_names: f.target_names }, releases: [], repos: [] }));
    }
    if (url.pathname === '/v1/releases') {
      const after = Number(url.searchParams.get('after') ?? '0');
      const live = await fetch(LIVE + req.url, { headers: { accept: 'application/json' } });
      const page = await live.json();
      // Rows of the fake repositories with a larger index. The first page (the last live page) ends with the app of fake-joy; the second page has only apps.
      const all = [FAKE_APPS.platform, FAKE_APPS.app, FAKE_APPS.solo, FAKE_APPS.yanked, FAKE_APPS.retired].filter((r) => r.log_index > after);
      const fake = after < BASE ? (page.releases.length < 1000 ? all.filter((r) => r.log_index <= BASE + 2) : []) : all;
      const add = { releases: fake.filter((r) => r.kind !== 'app'), apps: fake.filter((r) => r.kind === 'app') };
      const apps = add.apps;
      const body = { releases: [...page.releases, ...add.releases], ...(apps.length ? { apps } : {}), repos: page.repos };
      res.writeHead(200, { 'content-type': 'application/json', 'cache-control': 'max-age=0' });
      return res.end(JSON.stringify(body));
    }
  }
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
  if (r.status === 200 && /^\/v1\/artifacts\/[^/]+$/.test(url.pathname)) {
    const { about, ...body } = await r.json();
    res.writeHead(200, { 'content-type': 'application/json', 'cache-control': 'max-age=0' });
    return res.end(JSON.stringify(body));
  }
  res.writeHead(r.status, { 'content-type': r.headers.get('content-type') ?? 'application/json' });
  res.end(Buffer.from(await r.arrayBuffer()));
}).listen(Number(port), () => console.log(`fake registry on ${port}`));
