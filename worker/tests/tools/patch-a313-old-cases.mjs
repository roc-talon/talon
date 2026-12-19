// Slice 313a (docs/slices/313-app-beside-platform.md section 12): 4 old W2 cases have a release with 2 package assets of one prefix and no bundle behind the names.
// Section 3 makes the Worker read both bundles of such a prefix, so each case gets 2 real package bundles (names, requests and `github.log` change; the answers stay).
//   node worker/tests/tools/patch-a313-old-cases.mjs     patches the 4 case dirs in place (a case that has its bundles is skipped)
import { readFileSync, writeFileSync, readdirSync, statSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tar, zstd } from './mk-bundle.mjs';
import { rocHash } from './blake3.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const cases = join(here, '..', 'cases');
const SEMVER = 'https://github.com/Karakatiza666/roc-semver/releases/download/0.2.0/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst';
const mod = (name) => `${name} :: [].{\n\tx : U64\n\tx = 1\n}\n`;
const makePkg = (n = '') => zstd(tar([{ path: 'main.roc', data: `## A made package of slice 313.\npackage\n\t[\n\t\tZeta${n},\n\t]\n\t{\n\t\tsemver: "${SEMVER}",\n\t}\n` }, { path: `Zeta${n}.roc`, data: mod(`Zeta${n}`) }]));
const P1 = makePkg(); const P2 = makePkg('2');
const H1 = rocHash(P1); const H2 = rocHash(P2);

function files(dir, out = []) { for (const e of readdirSync(dir)) { const p = join(dir, e); if (statSync(p).isDirectory()) files(p, out); else out.push(p); } return out; }
function patch(name, map, bundles, after) {
  const dir = join(cases, name);
  if (existsSync(join(dir, 'github', bundles[0][0]))) return; // patched already
  for (const f of files(dir)) {
    let t = readFileSync(f, 'utf8');
    let n = t;
    for (const [from, to] of map) n = n.split(from).join(to);
    if (n !== t) writeFileSync(f, n);
  }
  // the 2 new bundle files
  for (const [rel, bytes] of bundles) { const p = join(dir, 'github', rel); mkdirSync(dirname(p), { recursive: true }); writeFileSync(p, bytes); }
  // the 2 new GETs in the `github.log`, after the line `after`
  const logf = join(dir, 'expect', 'github.log');
  const lines = readFileSync(logf, 'utf8').split('\n');
  const out = [];
  for (const l of lines) { out.push(l); if (after.test(l)) for (const b of bundles) out.push(`GET https://${b[0]}`); }
  writeFileSync(logf, out.join('\n'));
}
// pu13-not-candidate: the first job (release 9001, tag 1.0.0, acme/lib)
patch('webhook/pu13-not-candidate', [['5nJzEgqe3Xu3HoYq9NcmHhtvJCQcZFhGgfTtFEs6KnPa', H1], ['4f7RNULd7gv7WDdvGHUScKmRHkg3x5GZRgZnWAFsVGbu', H2]],
  [[`github.com/acme/lib/releases/download/1.0.0/${H1}.tar.zst`, P1], [`github.com/acme/lib/releases/download/1.0.0/${H2}.tar.zst`, P2]], /releases\/9001$/);
// pu6-not-candidates: only the request and the release of t/two (the other cases of this dir use the same made hash text and need no bundle)
patch('ingest/pu6-not-candidates', [], [[`github.com/t/two/releases/download/1.0.0/${H1}.tar.zst`, P1], [`github.com/t/two/releases/download/1.0.0/${H2}.tar.zst`, P2]], /repos\/t\/two\/releases\/tags\/1\.0\.0$/);
const two = (f, a, b) => writeFileSync(f, readFileSync(f, 'utf8').split(a).join(b));
if (!existsSync(join(cases, 'ingest/pu6-not-candidates/github/github.com/t/two/releases/download/1.0.0', `${H1}.tar.zst`))) throw new Error('pu6 not patched');
two(join(cases, 'ingest/pu6-not-candidates/github/api.github.com/repos/t/two/releases/tags/1.0.0'), 'HC9DSdbmGx5JD46eh7PbaZ95QCW82L9JEYE2jh52Pa8U', H1);
const rq = join(cases, 'ingest/pu6-not-candidates/requests.jsonl');
writeFileSync(rq, readFileSync(rq, 'utf8').split('/t/two/releases/download/1.0.0/HC9DSdbmGx5JD46eh7PbaZ95QCW82L9JEYE2jh52Pa8U').join(`/t/two/releases/download/1.0.0/${H1}`));
// the second asset of t/two (a made hash text in the old case) is the second bundle
const tw = join(cases, 'ingest/pu6-not-candidates/github/api.github.com/repos/t/two/releases/tags/1.0.0');
writeFileSync(tw, readFileSync(tw, 'utf8').split('C6Jtcve7FRNtkwgmuyRBJnZfJyTrfJWhDcLp6gk4w4Gz').join(H2));
// r273b-two-of-prefix: 2 engine- bundles and a bare asset
patch('ingest/r273b-two-of-prefix', [['7XLjywmoYDZJNNrjftyqesb2Vy3sAmsUCi2K4fYH7C2J', H1], ['G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA', H2]],
  [[`github.com/acme/roc-thing/releases/download/1.2.3/engine-${H1}.tar.zst`, P1], [`github.com/acme/roc-thing/releases/download/1.2.3/engine-${H2}.tar.zst`, P2]], /roc-thing\/releases\/tags\/1\.2\.3$/);
// r273b-many-warn: 2 engine- bundles and a bare bundle that is a candidate
patch('webhook/r273b-many-warn', [['engine-GDEmHbkSpoRbt2HmNveu99RfF3CwmLgnGYn9vHFPsnk1', `engine-${H1}`], ['engine-GddgvsGjiNXrHFW6au5i5dUDbTs8FinQdrgE2Gqmw53t', `engine-${H2}`]],
  [[`github.com/Acme/Lib/releases/download/1.0.0/engine-${H1}.tar.zst`, P1], [`github.com/Acme/Lib/releases/download/1.0.0/engine-${H2}.tar.zst`, P2]], /releases\/9001$/);
console.log('patched 4 cases');
