// A small driver of headless Chrome over CDP, with no npm package.
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { join } from 'node:path';

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export async function launch(base) {
  if (!process.env.TMPDIR) throw new Error('set TMPDIR: the Chrome profile goes there');
  const dir = mkdtempSync(join(process.env.TMPDIR, 'chrome-'));
  const chrome = spawn('google-chrome', ['--headless=new', '--no-first-run', '--remote-debugging-port=0', `--user-data-dir=${dir}`, '--window-size=1280,900', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  const wsUrl = await new Promise((ok, no) => {
    let t = '';
    chrome.stderr.on('data', (d) => { t += d; const m = /ws:\/\/\S+/.exec(t); if (m) ok(m[0]); });
    setTimeout(() => no(new Error('no chrome: ' + t)), 15000);
  });
  const ws = new WebSocket(wsUrl);
  await new Promise((ok) => (ws.onopen = ok));
  let id = 0;
  const waits = new Map();
  const events = [];
  const handlers = [];
  ws.onmessage = (m) => {
    const d = JSON.parse(m.data);
    if (d.id) { waits.get(d.id)?.(d); waits.delete(d.id); return; }
    events.push(d);
    for (const h of handlers) if (h.sessionId === d.sessionId && h.method === d.method) h.f(d.params);
  };
  const raw = (method, params = {}, sessionId) => new Promise((ok) => { waits.set(++id, ok); ws.send(JSON.stringify({ id, method, params, sessionId })); });

  async function page({ js = true, width = 1280, height = 900, dark = false, reduced = false } = {}) {
    const { result: { targetId } } = await raw('Target.createTarget', { url: 'about:blank' });
    const { result: { sessionId } } = await raw('Target.attachToTarget', { targetId, flatten: true });
    const send = async (m, p) => { const r = await raw(m, p, sessionId); if (r.error) throw new Error(m + ' ' + r.error.message); return r.result; };
    for (const d of ['Page', 'Runtime', 'Network', 'Log']) await send(d + '.enable');
    await send('Page.bringToFront');
    await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
    await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: dark ? 'dark' : 'light' }, { name: 'prefers-reduced-motion', value: reduced ? 'reduce' : 'no-preference' }] });
    if (!js) await send('Emulation.setScriptExecutionDisabled', { value: true });
    const ev = async (expression) => {
      const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
      if (r.exceptionDetails) throw new Error(`${expression}: ${r.exceptionDetails.exception?.description}`);
      return r.result.value;
    };
    const until = async (e, ms = 8000) => {
      const t = Date.now();
      for (;;) {
        let v;
        try { v = await ev(e); } catch {}
        if (v) return v;
        if (Date.now() - t > ms) { console.log('     TIMEOUT', e, '| at', await ev('location.href + " " + document.body.innerText.slice(0, 200).replace(/\\n/g, " / ")')); return false; }
        await sleep(25);
      }
    };
    const CODES = { Enter: 13, Tab: 9, Backspace: 8, '/': 191, Escape: 27 };
    const key = async (k, modifiers = 0) => {
      const text = k === 'Enter' ? '\r' : k === '/' ? '/' : undefined;
      await send('Input.dispatchKeyEvent', { type: 'keyDown', key: k, code: k === '/' ? 'Slash' : k, windowsVirtualKeyCode: CODES[k], text, modifiers });
      await send('Input.dispatchKeyEvent', { type: 'keyUp', key: k, code: k === '/' ? 'Slash' : k, windowsVirtualKeyCode: CODES[k], modifiers });
    };
    const log = () => events.filter((e) => e.sessionId === sessionId);
    return {
      send, ev, until, key, log,
      goto: (u) => send('Page.navigate', { url: base + u }),
      open: async (u) => { await send('Page.navigate', { url: base + u }); return until("document.readyState === 'complete' && window.app?.hydration"); },
      type: (text) => send('Input.insertText', { text }),
      on: (method, f) => handlers.push({ sessionId, method, f }),
      close: () => raw('Target.closeTarget', { targetId }),
      requests: (type) => log().filter((e) => e.method === 'Network.requestWillBeSent' && (!type || e.params.type === type)).map((e) => e.params.request.url.replace(base, '')),
      // Exceptions, errors in the log, and each console message.
      problems: () => log().filter((e) => e.method === 'Runtime.exceptionThrown' || (e.method === 'Log.entryAdded' && e.params.entry.level === 'error') || e.method === 'Runtime.consoleAPICalled').map((e) => e.params.exceptionDetails?.exception?.description ?? e.params.entry?.text ?? e.params.args.map((a) => a.value ?? a.description).join(' ')),
    };
  }
  return { page, close: async () => { chrome.kill(); await new Promise((r) => chrome.on('exit', r)); rmSync(dir, { recursive: true, force: true, maxRetries: 5 }); } };
}
