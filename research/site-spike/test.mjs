// The browser checks of the spike, by CDP with no npm package: node test.mjs <base url> [chrome flags]
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { join } from 'node:path';
const [base = 'http://localhost:8799', ...extra] = process.argv.slice(2);
const dir = mkdtempSync(join(process.env.TMPDIR, 'chrome-'));
const chrome = spawn('google-chrome', ['--headless=new', '--no-first-run', '--remote-debugging-port=0', `--user-data-dir=${dir}`, '--window-size=1280,900', ...extra, 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
const wsUrl = await new Promise((ok, no) => { let t = ''; chrome.stderr.on('data', (d) => { t += d; const m = /ws:\/\/\S+/.exec(t); if (m) ok(m[0]); }); setTimeout(() => no(new Error('no chrome: ' + t)), 15000); });
const ws = new WebSocket(wsUrl); await new Promise((ok) => (ws.onopen = ok));
let id = 0; const waits = new Map(); const events = [];
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id) { waits.get(d.id)(d); waits.delete(d.id); } else events.push(d); };
const raw = (method, params = {}, sessionId) => new Promise((ok) => { waits.set(++id, ok); ws.send(JSON.stringify({ id, method, params, sessionId })); });
async function page({ js = true } = {}) {
  const { result: { targetId } } = await raw('Target.createTarget', { url: 'about:blank' });
  const { result: { sessionId } } = await raw('Target.attachToTarget', { targetId, flatten: true });
  const send = async (m, p) => { const r = await raw(m, p, sessionId); if (r.error) throw new Error(m + ' ' + r.error.message); return r.result; };
  for (const d of ['Page', 'Runtime', 'Network', 'Log']) await send(d + '.enable');
  if (!js) await send('Emulation.setScriptExecutionDisabled', { value: true });
  const ev = async (expression) => { const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails.exception?.description)); return r.result.value; };
  const until = async (e, ms = 8000) => { const t = Date.now(); for (;;) { let v; try { v = await ev(e); } catch {} if (v) return v; if (Date.now() - t > ms) { console.log('TIMEOUT', e, await ev('location.href + " " + document.body.innerText.slice(0,300)')); return false; } await new Promise((r) => setTimeout(r, 30)); } };
  const key = async (k) => { await send('Input.dispatchKeyEvent', { type: 'keyDown', key: k, code: k, windowsVirtualKeyCode: 13, text: '\r' }); await send('Input.dispatchKeyEvent', { type: 'keyUp', key: k, code: k, windowsVirtualKeyCode: 13 }); };
  return { send, ev, until, key, sessionId, goto: (u) => send('Page.navigate', { url: base + u }), type: (text) => send('Input.insertText', { text }), log: () => events.filter((e) => e.sessionId === sessionId) };
}
let bad = 0; const ok = (name, v, more = '') => { if (!v) bad++; console.log(v ? 'ok  ' : 'FAIL', name, more); };
const reqs = (p, type) => p.log().filter((e) => e.method === 'Network.requestWillBeSent' && (!type || e.params.type === type)).map((e) => e.params.request.url.replace(base, ''));
const problems = (p) => p.log().filter((e) => e.method === 'Runtime.exceptionThrown' || (e.method === 'Log.entryAdded' && e.params.entry.level === 'error') || (e.method === 'Runtime.consoleAPICalled')).map((e) => JSON.stringify(e.params.exceptionDetails?.exception?.description ?? e.params.entry?.text ?? e.params.args?.map((a) => a.value)));
try {
  let p = await page();
  // 1, 2: the Worker's data is in the page, and the browser adopts the same nodes
  await p.send('Page.addScriptToEvaluateOnNewDocument', { source: "addEventListener('DOMContentLoaded', () => { window.serverLi = document.querySelector('#results li'); window.serverCount = document.querySelectorAll('#results li').length; window.loadedAt = performance.now(); })" });
  await p.goto('/search?q=roc');
  const up = await p.until('window.app?.hydration');
  ok('hydrated', up?.hydrated === true, JSON.stringify(up));
  ok('the server node is kept', await p.ev("serverLi === document.querySelector('#results li')"), 'items ' + await p.ev('serverCount'));
  await new Promise((r) => setTimeout(r, 500));
  ok('no second fetch of the data', !reqs(p).some((u) => u.startsWith('/api/')));
  ok('CSS applied: 3 columns, opacity of the moved item', (await p.ev("getComputedStyle([...document.querySelectorAll('#results li')].find(a => a.textContent.includes('roc-fuzz'))).opacity")) === '0.5' && (await p.ev("getComputedStyle(document.querySelector('#results')).gridTemplateColumns")).split(' ').length === 3);
  ok("moved item has before:content-['moved:_']", (await p.ev("getComputedStyle([...document.querySelectorAll('#results a')].find(a => a.textContent.includes('roc-fuzz')), '::before').content")) === '"moved: "');
  ok('the stylesheet blocks the first paint', await p.ev("(performance.getEntriesByName('first-contentful-paint')[0]?.startTime ?? 1e9) >= performance.getEntriesByType('resource').find(r => r.name.includes('site.')).responseEnd"));
  console.log('     problems:', problems(p).join(' | ') || 'none');
  // 3: type and submit on /
  p = await page(); await p.goto('/'); await p.until('window.app?.hydration?.hydrated');
  await p.ev("window.mark = 1; document.querySelector('#q').focus()"); await p.type('ascii'); await p.key('Enter');
  ok('search from /', await p.until("location.pathname + location.search === '/search?q=ascii' && document.querySelectorAll('#results li').length === 1"), await p.ev('document.title'));
  ok('no full page load', (await p.ev('window.mark')) === 1 && reqs(p, 'Document').length === 1, reqs(p).filter((u) => u.startsWith('/api/')).join());
  await p.ev("document.querySelector('#q').select()"); await p.type('a b&c'); await p.key('Enter');
  ok('a query with special characters', await p.until("location.search === '?q=a%20b%26c' && document.querySelector('#q').value === 'a b&c' && document.querySelector('#results')?.children.length === 0"));
  // 5: back and forward, and a link to a package
  await p.ev('history.back()');
  ok('back to the results', await p.until("location.search === '?q=ascii' && document.querySelectorAll('#results li').length === 1 && document.querySelector('#q').value === 'ascii'"));
  await p.ev("document.querySelector('#results a').click()");
  ok('package page', await p.until("location.pathname === '/packages/hasnep/roc-ascii' && document.querySelector('#package h1')"), await p.ev('document.title'));
  await p.ev('history.go(-2)'); ok('back to /', await p.until("location.pathname === '/' && document.querySelector('#index')"));
  await p.ev('history.forward()'); ok('forward', await p.until("location.search === '?q=ascii' && document.querySelectorAll('#results li').length === 1"));
  ok('still one document', (await p.ev('window.mark')) === 1);
  console.log('     api requests:', reqs(p).filter((u) => u.startsWith('/api/')).join(' '), '| problems:', problems(p).join(' | ') || 'none');
  // 4: JavaScript off
  p = await page({ js: false }); await p.goto('/'); await p.until("document.querySelector('#q')");
  await p.ev("document.querySelector('#q').focus()"); await p.type('ascii'); await p.key('Enter');
  ok('JS off: GET form gives results', await p.until("location.search === '?q=ascii' && document.querySelectorAll('#results li').length === 1"), reqs(p, 'Document').join(' '));
  ok('JS off: no app', (await p.ev('window.app.hydration === undefined')))
  // A browser with no JSPI: the app does not start, and the links and the form are plain HTML
  p = await page(); await p.send('Page.addScriptToEvaluateOnNewDocument', { source: 'delete WebAssembly.Suspending; delete WebAssembly.promising;' });
  await p.goto('/'); await p.until("document.readyState === 'complete' && document.querySelector('#q')"); await new Promise((r) => setTimeout(r, 500));
  console.log('     no JSPI, hydration:', await p.ev('JSON.stringify(window.app.hydration)'), problems(p).join(' | '));
  await p.ev("document.querySelector('#q').focus()"); await p.type('ascii'); await p.key('Enter');
  ok('no JSPI: GET form gives results', await p.until("location.search === '?q=ascii' && document.querySelectorAll('#results li').length === 1"), reqs(p, 'Document').join(' '));
} finally { chrome.kill(); await new Promise((r) => chrome.on('exit', r)); rmSync(dir, { recursive: true, force: true, maxRetries: 5 }); }
console.log(bad ? `${bad} FAILED` : 'all passed'); process.exit(bad ? 1 : 0);
