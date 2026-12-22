// e2e-site.mjs <base url>: the README in a copy of the real site (site.patch) with fake-readme.mjs. Limit 60 s. Needs TMPDIR.
import { launch, sleep } from '../../../site/tests/e2e/browser.mjs';
setTimeout(() => { console.log('FAIL time limit'); process.exit(1); }, 60_000).unref();
const chrome = await launch(process.argv[2]);
const facts = `(() => { const all = [...document.querySelectorAll('#readme *')]; return { elements: all.length, bad: all.filter((e) => ['script', 'iframe', 'style', 'svg'].includes(e.localName) || e.getAttributeNames().some((n) => n.startsWith('on')) || /^(javascript|data|vbscript):/i.test(e.href || e.src || '')).length, h: [...document.querySelectorAll('#readme h2, #readme h3')].map((e) => e.id).slice(0, 4).join(' '), copyShown: (() => { const b = document.querySelector('#readme [data-copy]'); return !!b && getComputedStyle(b.parentElement).display; })(), kept: window.first ? document.querySelector('#readme .readme') === window.first : null }; })()`;
for (const u of ['/packages/lukewilliamboswell/roc-parser', '/packages/roc-lang/basic-cli', '/packages/lukewilliamboswell/roc-fuzz', '/packages/lukewilliamboswell/roc-graph-layout']) {
  const p = await chrome.page();
  await p.send('Network.setBlockedURLs', { urls: ['https://*'] });
  await p.send('Page.addScriptToEvaluateOnNewDocument', { source: "new MutationObserver((_, o) => { const e = document.querySelector('#readme .readme'); if (e) { window.first = e; o.disconnect(); } }).observe(document, { childList: true, subtree: true });" });
  let dialogs = 0; p.on('Page.javascriptDialogOpening', () => { dialogs++; p.send('Page.handleJavaScriptDialog', { accept: true }); });
  const up = await p.open(u); await sleep(200);
  console.log(u, JSON.stringify(up), 'dialogs', dialogs, JSON.stringify(await p.ev(facts)), JSON.stringify(p.problems().filter((x) => !x.includes('BLOCKED'))));
  await p.close();
}
const p = await chrome.page();
await p.send('Network.setBlockedURLs', { urls: ['https://*'] });
await p.open('/search?q=roc-parser');
await p.ev('window.mark = 1');
await p.ev(`document.querySelector('#results a[href="/packages/lukewilliamboswell/roc-parser"]').click(); 1`);
console.log('client navigation:', await p.until("document.querySelector('#readme .readme table')?.localName"), JSON.stringify(await p.ev(facts)), 'same document:', await p.ev('window.mark === 1'), JSON.stringify(p.requests('Document')), JSON.stringify(p.requests().filter((x) => x.startsWith('/api'))), JSON.stringify(p.problems().filter((x) => !x.includes('BLOCKED'))));
await chrome.close(); process.exit(0);
