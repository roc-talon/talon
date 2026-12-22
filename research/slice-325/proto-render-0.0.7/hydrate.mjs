// hydrate.mjs <ssr binary> <client dir (with dist/)> <check-repairs.js> <fixture.md | flags.json>...
// Serves the server render with its flags, hydrates it in headless Chrome, and prints what changed. Needs TMPDIR. Limit: 90 s.
import { execFileSync } from 'node:child_process';
import { createServer } from 'node:http';
import { readFileSync, existsSync } from 'node:fs';
import { launch, sleep } from '../../../site/tests/e2e/browser.mjs';

const [ssr, client, repairs, ...files] = process.argv.slice(2);
setTimeout(() => { console.log('FAIL time limit'); process.exit(1); }, 90_000).unref();
const script = (s) => JSON.stringify(s).replaceAll('<', '\\u003c');
const siteJs = readFileSync(new URL('../../../site/shell/site.js', import.meta.url));
const hook = `import '/repairs.js'; window.before = document.getElementById('app').innerHTML; window.nodes = [...document.querySelectorAll('#app *')]; window.t0 = performance.now();`;
const pages = {};
for (const f of files) pages['/' + f.split('/').pop()] = JSON.parse(execFileSync(ssr, [readFileSync(f, 'utf8')], { maxBuffer: 1e8 }));
const csp = "default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self'; img-src 'self' https:; connect-src 'self'; base-uri 'none'; form-action 'self'";
const server = createServer((req, res) => {
  const send = (type, body) => { res.writeHead(200, { 'content-type': type, 'content-security-policy': csp }); res.end(body); };
  const d = pages[req.url];
  if (d) {
    const shell = readFileSync(client + '/dist/index.html', 'utf8').replaceAll('"_boink/', '"/_boink/').replace(/<meta http-equiv[^>]*>/, '').replace('<script type="module"', '<script type="module" src="/hook.js"></script><script type="module" src="/site.js"></script><script type="module"');
    return send('text/html', shell.replace('<div id="app"></div>', () => `<script type="application/json" id="boink-flags">${script(d.flags)}</script><div id="app">${d.html}</div>`));
  }
  if (req.url === '/hook.js') return send('text/javascript', hook);
  if (req.url === '/site.js') return send('text/javascript', siteJs);
  if (req.url === '/repairs.js') return send('text/javascript', readFileSync(repairs));
  if (req.url === '/_boink/boot.js') return send('text/javascript', readFileSync(client + '/dist/_boink/boot.js', 'utf8').replace(/flags: '',/, "flags: JSON.parse(document.getElementById('boink-flags').textContent), hydrate: true,"));
  const p = client + '/dist' + req.url;
  if (req.url.includes('..') || !existsSync(p)) { res.writeHead(404); return res.end(); }
  send(p.endsWith('.js') ? 'text/javascript' : p.endsWith('.wasm') ? 'application/wasm' : 'text/plain', readFileSync(p));
}).listen(0, '127.0.0.1');
await new Promise((r) => server.on('listening', r));
const chrome = await launch(`http://127.0.0.1:${server.address().port}`);
for (const u of Object.keys(pages)) {
  const p = await chrome.page();
  const dialogs = [];
  p.on('Page.javascriptDialogOpening', (e) => { dialogs.push(e.message); p.send('Page.handleJavaScriptDialog', { accept: true }); });
  // No load of an outside host: the tests read the attributes only.
  await p.send('Network.setBlockedURLs', { urls: ['https://*', 'http://*.example/*'] });
  const up = await p.open(u);
  const ms = await p.ev('performance.now() - t0');
  await sleep(200);
  const r = await p.ev(`(() => {
    const root = document.getElementById('readme'), all = [...root.querySelectorAll('*')], live = [...document.querySelectorAll('#app *')];
    const names = (f) => [...new Set(all.flatMap(f))].sort().join(' ');
    let depth = 0; for (const e of live) { let d = 0; for (let x = e; x.id !== 'app'; x = x.parentElement) d++; depth = Math.max(depth, d); }
    return {
      sameHtml: document.getElementById('app').innerHTML.replace(/<!--.*?-->/g, '') === before.replace(/<!--.*?-->/g, ''), sameNodes: live.length === nodes.length && live.every((e, i) => e === nodes[i]), elements: live.length, depth,
      tags: names((e) => [e.localName]), attrs: names((e) => e.getAttributeNames()),
      schemes: [...new Set(all.flatMap((e) => [e.href, e.src]).filter(Boolean).map((x) => new URL(x, location).protocol))].sort().join(' '),
      on: all.filter((e) => e.getAttributeNames().some((n) => n.startsWith('on'))).length,
    };
  })()`);
  console.log(u, JSON.stringify({ hydration: up, ms: Math.round(ms), dialogs, ...r }));
  await p.ev("window.kept = document.querySelector('#readme .readme'); window.kid = kept.lastElementChild; document.getElementById('more').click(); 1"); await sleep(50);
  console.log('  write to another field: number', await p.ev("document.getElementById('more').textContent"), 'README nodes kept', await p.ev("document.querySelector('#readme .readme') === kept && kept.lastElementChild === kid"));
  const copied = await p.ev(`(async () => { const b = document.querySelector('[data-copy]'); if (!b) return 'no code'; let got; Object.defineProperty(navigator, 'clipboard', { value: { writeText: async (t) => { got = t; } } }); b.click(); await new Promise((r) => setTimeout(r, 50)); return got === b.closest('div.bg-sheet').querySelector('code').textContent && b.textContent; })()`);
  console.log('  copy button (site.js, no Boink handler):', JSON.stringify(copied));
  await p.ev("document.getElementById('drop').click(); 1"); await sleep(50);
  console.log('  drop:', await p.ev("document.getElementById('readme').textContent.trim()"));
  console.log('  console:', JSON.stringify(p.problems().filter((x) => !x.includes('BLOCKED')).slice(0, 12)));
  await p.close();
}
await chrome.close();
server.close();
process.exit(0);
