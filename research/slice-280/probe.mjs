// Slice 280 probe (not product code, no mail, no network): does the W2 runner (startApp of the platform test helper) make a `send_email` binding?
//   node research/slice-280/probe.mjs [dir with .roc-cfw/test.mjs]      default dir: the newest .work/worker/<id>
// Result of 2026-12-02 (Miniflare 5.20261012.0-beta, platform test helper of nightly-2026-11-27): the loop over the bindings of the manifest in test.mjs
// has local forms for d1, kv, r2, queue, ratelimit and object only. Kind `email` has none: with a hooks module the loop goes on and `env.ALERT` is undefined.
// So worker/tests/hooks.js makes the fake `env.ALERT` (part 5). Miniflare itself has a local `send_email` service (workers/email/send_email.worker.js), which the helper does not use.
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
const root = join(process.cwd(), '.work/worker');
const dir = process.argv[2] ?? join(root, readdirSync(root).map((d) => [d, statSync(join(root, d)).mtimeMs]).sort((a, b) => b[1] - a[1])[0][0]);
const text = readFileSync(join(dir, '.roc-cfw/test.mjs'), 'utf8');
const kinds = [...text.matchAll(/b\.kind === '([a-z0-9_-]+)'/g)].map((m) => m[1]);
console.log('kinds with a local form:', [...new Set(kinds)].join(', '));
console.log('email has a local form:', kinds.includes('email'));
