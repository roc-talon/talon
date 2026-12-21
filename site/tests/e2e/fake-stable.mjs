// A fake registry for the preview of slice 323 (rule S-90, the stable compiler numbers): node fake-stable.mjs [port]
// It passes each GET to the live registry (read only). For `GET /v1/artifacts/{hash}/compat` of the releases of roc-lang/basic-cli below,
// it removes the real stable runs and adds fake runs on the stable compilers 0.1.0, 0.2.0 and 0.3.0. The nightly runs do not change.
// Use: node tests/e2e/fake-stable.mjs 8802
//      wrangler dev --local --test-scheduled --port 8799 --persist-to <a new directory> --var REGISTRY_URL:http://localhost:8802
import { createServer } from 'node:http';

const [port = '8802'] = process.argv.slice(2);
const LIVE = 'https://registry.roc-talon.org';

// hash -> [version of basic-cli, the case of S-90, the fake stable runs as [result, from, to]]
export const CASES = {
  '9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC': ['0.29.0', 'only passes: 0.3.0 green', [['pass', '0.1.0', '0.3.0']]],
  '7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr': ['0.28.1', 'a failure below G: 0.1.0 red, 0.3.0 green', [['fail', '0.1.0', '0.1.0'], ['pass', '0.2.0', '0.3.0']]],
  '2yhxoR7cZPSYbyUzPWULFw8AA6QEcdsgFNRmzu7pZbst': ['0.28.0', 'no stable run: no number', []],
  '9yjxqdGTP4xSpSEmDazwTmRsehfRZzA19pwEKkR6fj1g': ['0.27.0', 'a failure above G: 0.2.0 green, 0.3.0 red', [['pass', '0.1.0', '0.2.0'], ['fail', '0.3.0', '0.3.0']]],
  'GddgvsGjiNXrHFW6au5i5dUDbTs8FinQdrgE2Gqmw53t': ['0.26.0', 'a failure above G: 0.1.0 green, 0.3.0 red (0.2.0 also failed, not shown)', [['pass', '0.1.0', '0.1.0'], ['fail', '0.2.0', '0.3.0']]],
  'CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA': ['0.25.0', 'failures on the two sides of G: 0.2.0 green, 0.3.0 red (0.1.0 failed, not shown)', [['crash', '0.1.0', '0.1.0'], ['pass', '0.2.0', '0.2.0'], ['hang', '0.3.0', '0.3.0']]],
  'AEjfyaMFFbh8FJrkkHJy68riVNPr3Qp6c6PawWQjBwMH': ['0.24.0', 'no pass: 0.3.0 red', [['fail', '0.1.0', '0.3.0']]],
  'GNN5tt2gKdX4dhawg4915C4YB193woHFdcCkz31fhGxv': ['0.23.0', 'no pass, one compiler tested: 0.1.0 red', [['fail', '0.1.0', '0.1.0']]],
  '9zUBxb1LtXYVc4eR4hAtd1WQDwBYDhM6HQdZz1UFCm2m': ['0.22.2', 'a failure below G, the newest compiler not tested: 0.1.0 red, 0.2.0 green', [['fail', '0.1.0', '0.1.0'], ['pass', '0.2.0', '0.2.0']]],
  '4rAQg8kUYZ3Vksr4qMQHpaFYNiHSn9GgS7gVxghd1XYV': ['0.21.0', 'only passes, one compiler tested: 0.1.0 green', [['pass', '0.1.0', '0.1.0']]],
};

createServer(async (req, res) => {
  try {
    const live = await fetch(LIVE + req.url, { headers: { accept: 'application/json' } });
    let body = Buffer.from(await live.arrayBuffer());
    const m = /^\/v1\/artifacts\/([^/]+)\/compat$/.exec(req.url.split('?')[0]);
    if (m && CASES[m[1]] && live.status === 200) {
      const data = JSON.parse(body.toString());
      const fake = CASES[m[1]][2].map(([result, from, to]) => ({ error_digest: null, from, hash: m[1], result, source: 'bot', target: 'any', to }));
      data.runs = data.runs.filter((r) => r.from.startsWith('nightly-')).concat(fake);
      body = Buffer.from(JSON.stringify(data));
    }
    res.writeHead(live.status, { 'content-type': live.headers.get('content-type') ?? 'application/json' });
    res.end(body);
  } catch (e) {
    res.writeHead(502, { 'content-type': 'text/plain' });
    res.end(String(e));
  }
}).listen(Number(port), () => console.log(`fake-stable: http://localhost:${port}`));
