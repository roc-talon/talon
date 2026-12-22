// The browser and HTTP checks of the site: node e2e.mjs <base url> [filter]
// The server: `wrangler dev --local` with the data of the registry (read only). The tests read what is there, so they do not name versions.
import { readFileSync } from 'node:fs';
import { launch, sleep } from './browser.mjs';
import { CODE } from './fake-readme.mjs';

const [base = 'http://localhost:8799', filter = ''] = process.argv.slice(2);
const axe = readFileSync(new URL('../../node_modules/axe-core/axe.min.js', import.meta.url), 'utf8');
let bad = 0, good = 0;
const ok = (name, v, more = '') => { v ? good++ : bad++; console.log(v ? 'ok  ' : 'FAIL', name, more); };
const limit = setTimeout(() => { console.log('FAIL time limit'); process.exit(1); }, 280_000);
const chrome = await launch(base);
const PKG = '/packages/lukewilliamboswell/roc-parser';

// Holds or changes the answers of /api/: f(url) gives { ms } to delay, { fail } to break, { status, body } to answer.
async function route(p, f) {
  await p.send('Fetch.enable', { patterns: [{ urlPattern: '*/api/*' }] });
  p.on('Fetch.requestPaused', async (e) => {
    const r = f(e.request.url.replace(base, '')) ?? {};
    if (r.ms) await sleep(r.ms);
    const send = (m, q) => p.send(m, { requestId: e.requestId, ...q }).catch(() => {});
    if (r.fail) await send('Fetch.failRequest', { errorReason: 'InternetDisconnected' });
    else if (r.status) await send('Fetch.fulfillRequest', { responseCode: r.status, body: Buffer.from(r.body ?? '{}').toString('base64') });
    else await send('Fetch.continueRequest');
  });
}
const q = "document.querySelector('#q')";
const cards = "document.querySelectorAll('#results > li').length";
const frames = (p) => p.ev('new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(() => r(1))))');
const at = 'location.pathname + location.search';
const clean = (name, p, allow = () => false) => { const l = p.problems().filter((x) => !allow(x)); ok(`${name}: no console errors`, l.length === 0, l.join(' | ')); };

const tests = {
  async http() {
    const get = (u, o = {}) => fetch(base + u, { redirect: 'manual', ...o });
    let r = await get('/');
    ok('/ is 200 html', r.status === 200 && r.headers.get('content-type').startsWith('text/html'));
    ok('cache, policy and safety headers', r.headers.get('cache-control').includes('max-age=60') && r.headers.get('content-security-policy').includes("default-src 'none'") && r.headers.get('x-content-type-options') === 'nosniff' && r.headers.get('referrer-policy'));
    const tag = r.headers.get('etag');
    ok('304 for the same tag', tag && (await get('/', { headers: { 'if-none-match': tag } })).status === 304);
    const html = await r.text();
    ok('head: description, canonical, Open Graph', /<meta name="description" content="[^"]{20,}/.test(html) && html.includes('<link rel="canonical" href="https://') && html.includes('og:image'));
    ok('no style attribute but the root of the router, no <style>', !html.includes('<style') && (html.match(/ style="/g) ?? []).length === 1, (html.match(/ style="[^"]*"/g) ?? []).join());
    for (const m of ['POST', 'PUT', 'DELETE']) ok(`${m} is 405`, (await get('/', { method: m })).status === 405);
    r = await get('/', { method: 'HEAD' }); ok('HEAD is 200 with no body', r.status === 200 && (await r.text()) === '');
    for (const u of ['/nope', '/packages/no/such', '/packages/a', '/packages/a/b/c/d', '/index.html', '/search.html', '/404.html', '/api/packages/no/such', '/api/x', '/packages/%zz/x', '/packages/..%2f/x']) ok(`404 ${u}`, (await get(u)).status === 404);
    const loc = async (u) => { const x = await get(u); return `${x.status} ${new URL(x.headers.get('location') ?? '/', base).pathname}${new URL(x.headers.get('location') ?? '/', base).search}`; };
    ok('letter case goes to the canonical name', (await loc(PKG.toUpperCase().replace('/PACKAGES', '/packages'))) === `301 ${PKG}`);
    ok('trailing slash', (await loc('/search/?q=a')) === '301 /search?q=a');
    ok('no open redirect', !(await loc('//evil.example/')).startsWith('301'));
    for (const u of ['/search?page=0', '/search?page=99999999999999999999', '/search?kind=x&sort=y', '/search?q=%zz', '/search?q=' + 'a'.repeat(5000), '/search?&&=&q', '/search?q=%00', '/search?page=-1']) ok(`odd query is 200: ${u.slice(0, 40)}`, (await get(u)).status === 200);
    const evil = await (await get('/search?q=' + encodeURIComponent('"><script>alert(1)</script></script>'))).text();
    ok('the query is escaped', !evil.includes('<script>alert') && !evil.includes('alert(1)</script>'));
    const robots = await (await get('/robots.txt')).text();
    ok('staging: robots refuse all, noindex header', robots.includes('Disallow: /\n') && (await get('/')).headers.get('x-robots-tag') === 'noindex');
    const map = await (await get('/sitemap.xml')).text();
    ok('sitemap has the packages', map.includes(`${PKG}</loc>`) && map.split('<url>').length > 50, map.split('<url>').length - 1);
    const css = /\/site\.\w+\.css/.exec(html)[0];
    for (const u of [css, /\/fonts\/[\w.-]+woff2/.exec(html)[0]]) ok(`immutable ${u}`, (await get(u)).headers.get('cache-control')?.includes('immutable'));
    r = await get('/about');
    const about = await r.text();
    ok('/about is 200 html with title, description, canonical', r.status === 200 && r.headers.get('content-type').startsWith('text/html') && about.includes('<title>About Talon</title>') && /<meta name="description" content="[^"]{20,}/.test(about) && about.includes('<link rel="canonical" href="https://roc-talon.org/about">'), about.match(/<title>[^<]*/)?.[0]);
    ok('/about: the 3 headings and the target of the link', about.includes('>About Talon</h1>') && about.includes('>What Talon indexes</h2>') && about.includes('id="publish"') && about.includes('>Publish your package</h2>'));
    for (const m of ['POST', 'PUT', 'DELETE']) ok(`/about ${m} is 405`, (await get('/about', { method: m })).status === 405);
    r = await get('/about', { method: 'HEAD' }); ok('/about HEAD is 200 with no body', r.status === 200 && (await r.text()) === '');
    ok('/about/ goes to /about, /about.html is 404', (await get('/about/')).status === 301 && (await get('/about.html')).status === 404);
    ok('sitemap has /about', map.includes('/about</loc>'));
    // S-105 to S-107, S-109: the files for search engines and for language models.
    let rr = await get('/robots.txt');
    ok('S-105 robots.txt: 200, text/plain, a User-agent line', rr.status === 200 && rr.headers.get('content-type').startsWith('text/plain') && robots.startsWith('User-agent: *\n'), rr.headers.get('content-type'));
    rr = await get('/sitemap.xml');
    ok('S-106 sitemap.xml: 200, application/xml, urlset, absolute https loc, lastmod date', rr.status === 200 && rr.headers.get('content-type').startsWith('application/xml') && map.includes('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">') && map.includes('<loc>https://roc-talon.org/</loc>') && /<lastmod>\d{4}-\d\d-\d\d<\/lastmod>/.test(map) && !map.includes('<loc>/'), rr.headers.get('content-type'));
    rr = await get('/llms.txt');
    const llms = await rr.text();
    ok('S-107 llms.txt: 200, text/plain, H1, blockquote, install links', rr.status === 200 && rr.headers.get('content-type').startsWith('text/plain') && llms.startsWith('# Talon\n\n> ') && llms.includes('https://roc-talon.org/install.sh') && llms.includes('https://roc-talon.org/install.ps1') && llms.includes('/v1/'), rr.headers.get('content-type'));
    rr = await get('/favicon.ico');
    ok('S-109 favicon.ico: 200 image', rr.status === 200 && rr.headers.get('content-type').includes('image'), rr.headers.get('content-type'));
    ok('S-105 llms.txt and sitemap.xml HEAD: 200', (await get('/llms.txt', { method: 'HEAD' })).status === 200 && (await get('/sitemap.xml', { method: 'HEAD' })).status === 200);
    const home = await (await get('/api/home')).json();
    ok('/api/home has only what the page needs', Object.keys(home).sort().join() === 'pkgs,plats,recent,tools' && home.recent.length === 6);
  },
  async hydrate() {
    for (const u of ['/', '/about', '/search', '/search?q=roc', '/search?q=zzzznothing', '/search?kind=tools&q=unicode', '/search?page=99', PKG, '/packages/roc-lang/basic-cli', '/packages/Karakatiza666/roc-boink/boink', '/packages/lukewilliamboswell/roc-fuzz', '/packages/no/such', '/a/b/c']) {
      const p = await chrome.page();
      const up = await p.open(u);
      await sleep(250);
      ok(`hydrated ${u}`, up?.hydrated === true && !(up.repairs > 0), JSON.stringify(up));
      ok(`  no request for data`, !p.requests().some((x) => x.startsWith('/api/')), p.requests().filter((x) => x.startsWith('/api/')).join());
      clean(' ', p, (x) => x.includes('404') && ['/packages/no/such', '/a/b/c'].includes(u));
      await p.close();
    }
  },
  async seamless() {
    const p = await chrome.page();
    await p.open('/');
    await p.ev(`window.mark = 1; window.field = ${q}; window.moves = 0; const s = document.startViewTransition.bind(document); document.startViewTransition = (f) => { moves++; return s(f); }; 1`);
    ok('the field has the focus on /', await p.ev(`document.activeElement === ${q}`));
    const box = "document.querySelector('#search').getBoundingClientRect().top";
    const before = await p.ev(box);
    await p.type('ascii'); await p.key('Enter');
    ok('Enter opens the results', await p.until(`${at} === '/search?q=ascii' && ${cards} > 0`), await p.ev('document.title'));
    ok('the bar moved to the top', (await p.ev(box)) < 100 && before > 200, `${before} -> ${await p.ev(box)}`);
    ok('the same field, still with focus and caret', await p.ev(`${q} === field && document.activeElement === field && field.selectionStart === 5 && field.value === 'ascii'`));
    ok('no page load, one view transition', (await p.ev('mark')) === 1 && p.requests('Document').length === 1 && (await p.ev('moves')) === 1, `transitions ${await p.ev('moves')}`);
    ok('one request for data', p.requests().filter((u) => u.startsWith('/api/')).length === 1);
    ok('the title', (await p.ev('document.title')) === 'ascii - Talon search');
    await p.ev("document.querySelector('#results a').click()");
    ok('a click opens the page of the package', await p.until("location.pathname.startsWith('/packages/') && document.querySelector('#versions')"));
    ok('the field is empty there, the focus is not in it', await p.ev(`${q}.value === '' && document.activeElement !== ${q}`), await p.ev('document.activeElement.id || document.activeElement.tagName'));
    ok('the title of the package', (await p.ev('document.title')).endsWith(' - Talon'), await p.ev('document.title'));
    await p.ev('history.back()');
    ok('back: the results and the text', await p.until(`${at} === '/search?q=ascii' && ${cards} > 0 && ${q}.value === 'ascii'`));
    await p.ev('history.back()');
    ok('back: the home page', await p.until(`location.pathname === '/' && document.querySelector('#recent') && ${q}.value === ''`));
    await p.ev('history.forward()');
    ok('forward', await p.until(`${at} === '/search?q=ascii' && ${cards} > 0 && ${q}.value === 'ascii'`));
    ok('still one document', (await p.ev('window.mark')) === 1 && p.requests('Document').length === 1);
    clean('seamless', p);
    await p.close();
  },
  async typing() {
    const p = await chrome.page();
    await p.open('/search?q=roc');
    const entries = await p.ev('history.length');
    await p.ev(`${q}.focus(); ${q}.setSelectionRange(3, 3); window.grid = document.querySelector('#results'); 1`);
    for (const c of '-pdf') { await p.type(c); await sleep(40); }
    ok('the URL waits for a pause', (await p.ev(at)) === '/search?q=roc');
    ok('typing shows the results', await p.until(`${at} === '/search?q=roc-pdf' && ${cards} < 24 && ${cards} > 0`), `${await p.ev(cards)} cards`);
    ok('one request for the 4 keys, no history entry', p.requests().filter((u) => u.startsWith('/api/')).length === 1 && (await p.ev('history.length')) === entries);
    ok('focus and caret stay', await p.ev(`document.activeElement === ${q} && ${q}.selectionStart === 7`));
    ok('the heading and the status say it', (await p.ev("document.querySelector('h1').textContent")).includes('roc-pdf') && (await p.ev("document.querySelector('[role=status]').textContent")).includes('roc-pdf'));
    for (let i = 0; i < 7; i++) await p.key('Backspace');
    ok('an empty field shows all', await p.until(`${at} === '/search' && ${cards} === 24`));
    await p.type('pdf'); await p.key('Enter');
    ok('Enter makes a history entry', await p.until(`${at} === '/search?q=pdf' && ${cards} > 0`) && (await p.ev('history.length')) === entries + 1);
    await sleep(350);
    ok('the pause after Enter does nothing more', (await p.ev('history.length')) === entries + 1 && (await p.ev(at)) === '/search?q=pdf');
    await p.ev("[...document.querySelectorAll('nav[aria-label=Kind] a')][2].click()");
    ok('a filter is a link and keeps the text', await p.until(`${at} === '/search?q=pdf&kind=platforms' && ${q}.value === 'pdf'`));
    await p.until("document.querySelector('[aria-busy=false]')");
    ok('nothing of this kind: a link to all', await p.until("document.querySelector('main').innerText.includes('Show all')"));
    await p.ev(`${q}.focus(); ${q}.select()`); await p.type('template');
    ok('typing keeps the filter', await p.until(`${at} === '/search?q=template&kind=platforms' && ${cards} > 0`));
    clean('typing', p);
    await p.close();
  },
  async module_text() {
    const p = await chrome.page();
    const exposes = "[...document.querySelectorAll('li')].filter((li) => li.innerText.includes('Exposes ')).length";
    await p.open('/search?q=sqlite');
    ok('sqlite: a card says it exposes Sqlite', await p.until("[...document.querySelectorAll('#results > li')].some((li) => li.innerText.includes('Exposes Sqlite'))"), `${await p.ev(cards)} cards`);
    await p.open('/search?q=sql');
    ok('sql: a card of roc-ray says what else it exposes', await p.until("[...document.querySelectorAll('#results > li')].some((li) => li.querySelector('a').getAttribute('href').includes('/roc-ray') && /Exposes Sqlite and \\d+ more\\./.test(li.innerText))"), `${await p.ev(cards)} cards`);
    await p.open('/');
    ok('home: the cards have no module text', await p.until("document.querySelector('#recent li')") && (await p.ev(exposes)) === 0);
    await p.open('/search');
    ok('an empty query: the cards have no module text', await p.until(`${cards} > 0`) && (await p.ev(exposes)) === 0);
    await p.open('/packages/roc-lang/basic-cli');
    ok('the package page has no text that starts with Exposes', await p.until("document.querySelector('#versions')") && (await p.ev("[...document.querySelectorAll('main *')].some((e) => [...e.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim().startsWith('Exposes ')))")) === false);
    clean('module_text', p);
    await p.close();
  },
  async stale() {
    const p = await chrome.page();
    await route(p, (u) => u.includes('q=slow') ? { ms: 900 } : u.includes('q=quick') ? { ms: 50 } : {});
    await p.open('/search?q=roc');
    await p.ev(`${q}.focus(); ${q}.select()`); await p.type('slow');
    await p.until("location.search === '?q=slow'");
    ok('the old grid stays, marked as busy', (await p.ev(cards)) === 24 && (await p.ev("document.querySelector('#results').closest('[aria-busy]').getAttribute('aria-busy')")) === 'true' && !(await p.ev("!!document.querySelector('#skeleton')")));
    ok('the status says that it loads', (await p.ev("document.querySelector('[role=status]').textContent")) === 'Loading results');
    await p.ev(`${q}.select()`); await p.type('quick');
    ok('the newer answer shows', await p.until("document.querySelector('h1').textContent.includes('quick')"));
    await sleep(1100);
    ok('the late answer does not replace it', (await p.ev("document.querySelector('h1').textContent")).includes('quick') && (await p.ev(at)) === '/search?q=quick');
    await p.close();
  },
  async loading() {
    const p = await chrome.page();
    await route(p, () => ({ ms: 600 }));
    await p.open('/');
    await p.type('pdf'); await p.key('Enter');
    ok('nothing to show: the skeleton', await p.until("document.querySelector('#skeleton') && document.querySelector('h1').textContent.includes('Searching for')"));
    ok('then the results', await p.until(`${cards} > 0 && !document.querySelector('#skeleton')`));
    await p.ev("document.querySelector('#results a').click()");
    ok('a package: its name while it loads', await p.until("location.pathname.startsWith('/packages/') && document.querySelector('main[aria-busy=true] h1')"), await p.ev("document.querySelector('h1').textContent"));
    ok('then the page', await p.until("document.querySelector('#versions')"));
    await p.close();
  },
  async trouble() {
    const p = await chrome.page();
    let mode = 'offline';
    await route(p, () => mode === 'offline' ? { fail: 1 } : mode === 'broken' ? { status: 503 } : {});
    await p.open('/');
    await p.type('pdf'); await p.key('Enter');
    ok('offline: a text', await p.until("document.querySelector('[role=alert]')?.innerText.includes('offline')"));
    mode = 'broken'; await p.ev("document.querySelector('#retry').click()");
    ok('a broken server: another text', await p.until("document.querySelector('[role=alert]')?.innerText.includes('registry does not answer')"));
    mode = 'well'; await p.ev("document.querySelector('#retry').click()");
    ok('the retry shows the results', await p.until(`${cards} > 0`));
    mode = 'broken'; await p.ev("document.querySelector('#results a').click()");
    ok('a package: the text', await p.until("location.pathname.startsWith('/packages/') && document.querySelector('[role=alert]')"));
    mode = 'well'; await p.ev("document.querySelector('#retry').click()");
    ok('a package: the retry', await p.until("document.querySelector('#versions')"));
    await p.close();
  },
  async scroll() {
    const p = await chrome.page({ height: 700 });
    await p.open('/search?q=roc');
    await p.ev("document.querySelectorAll('#results a')[17].scrollIntoView({ block: 'center' })");
    const y = await p.ev('scrollY');
    const href = await p.ev("document.querySelectorAll('#results a')[17].getAttribute('href')");
    await p.ev("document.querySelectorAll('#results a')[17].click()");
    await p.until(`location.pathname === '${href}' && document.querySelector('#versions')`);
    ok('a new page starts at the top', (await p.ev('scrollY')) === 0);
    await p.ev('history.back()');
    ok('back restores the scroll', await p.until(`${cards} === 24 && Math.abs(scrollY - ${y}) < 3`), `${y} ${await p.ev('scrollY')}`);
    // A scroll directly after Back stays (Boink 0.0.6: the router restores the scroll one time only, finding B8).
    await p.ev("document.querySelector('a[rel=next]').scrollIntoView(); 1"); const low = await p.ev('scrollY');
    await frames(p);
    ok('a scroll directly after back stays', Math.abs((await p.ev('scrollY')) - low) < 3, `${low} ${await p.ev('scrollY')}`);
    await p.ev("document.querySelector('a[rel=next]').click()");
    ok('page 2: the heading has the focus and is in view', await p.until("location.search.includes('page=2') && document.activeElement.id === 'results-title' && scrollY < 200"), await p.ev('scrollY'));
    ok('page 2 has other cards', await p.until("document.querySelector('a[rel=prev]')"));
    await p.ev('history.back()');
    ok('back to page 1 restores the scroll', await p.until(`!location.search.includes('page') && Math.abs(scrollY - ${low}) < 3`), `${low} ${await p.ev('scrollY')}`);
    await frames(p);
    ok('and it stays', Math.abs((await p.ev('scrollY')) - low) < 3);
    clean('scroll', p);
    await p.close();
  },
  async keyboard() {
    const p = await chrome.page();
    await p.open(PKG);
    await p.key('Tab');
    ok('the first Tab is the skip link, and it shows', await p.ev("document.activeElement.getAttribute('href') === '#main' && document.activeElement.getBoundingClientRect().height > 20"));
    await p.key('/');
    ok('/ goes to the field', await p.ev(`document.activeElement === ${q} && ${q}.value === ''`));
    await p.type('unicode'); await p.key('Enter');
    ok('a search from a package page', await p.until(`${at} === '/search?q=unicode' && ${cards} > 0`));
    await p.key('/');
    ok('/ in the field is a letter', await p.until(`${q}.value === 'unicode/'`));
    await p.key('Backspace'); await sleep(400);
    const seen = [];
    for (let i = 0; i < 14; i++) { await p.key('Tab'); seen.push(await p.ev("document.activeElement.textContent.trim().replace(/\\s+/g, ' ').slice(0, 30)")); if (await p.ev("!!document.activeElement.closest('#results')")) break; }
    ok('Tab goes through the filters to the first card', await p.ev("!!document.activeElement.closest('#results')"), seen.join(' > '));
    ok('the focused card has an outline', (await p.ev("getComputedStyle(document.activeElement.closest('article')).outlineStyle")) === 'solid');
    await p.key('Enter');
    ok('Enter opens it', await p.until("location.pathname.startsWith('/packages/') && document.querySelector('#versions')"));
    await p.close();
  },
  async copy() {
    const p = await chrome.page();
    await p.open(PKG);
    await p.ev("navigator.clipboard.writeText = async (t) => { window.copied = t; }; document.querySelector('[data-copy]').click(); 1");
    ok('copy', await p.until(`copied === 'tln add lukewilliamboswell/roc-parser' && document.querySelector('[data-copy-label]').textContent === 'Copied'`));
    ok('the label comes back', await p.until("document.querySelector('[data-copy-label]').textContent === 'Copy'", 3000));
    await p.close();
  },
  async plain() {
    for (const [name, o] of [['JavaScript off', { js: false }], ['no JSPI', {}]]) {
      const p = await chrome.page(o);
      if (o.js !== false) await p.send('Page.addScriptToEvaluateOnNewDocument', { source: 'delete WebAssembly.Suspending; delete WebAssembly.promising;' });
      await p.goto('/'); await p.until(`document.readyState === 'complete' && ${q}`); await sleep(300);
      await p.ev(`${q}.focus()`); await p.type('ascii'); await p.key('Enter');
      ok(`${name}: the form gives results`, await p.until(`${at} === '/search?q=ascii' && ${cards} > 0`), p.requests('Document').join(' '));
      await p.ev("document.querySelector('#results a').click()");
      ok(`${name}: a link opens the package`, await p.until("location.pathname.startsWith('/packages/') && document.querySelector('#versions')"));
      const shown = await p.ev("[...document.querySelectorAll('[data-copy]')].filter((b) => b.checkVisibility({ visibilityProperty: true })).length");
      ok(`${name}: copy buttons ${o.js === false ? 'do not show' : 'still work, so they show'}`, o.js === false ? shown === 0 : shown > 0, shown);
      await p.goto('/search?q=a&kind=platforms&sort=name'); await p.until(`${at}.includes('sort=name') && document.readyState === 'complete' && ${q}`);
      await p.ev(`${q}.focus(); ${q}.select()`); await p.type('roc'); await p.key('Enter');
      // Slice 321 (S-20, S-21): `sort=name` is an old link for Relevance, so the form keeps the sort as `sort=relevance`.
      ok(`${name}: the form keeps the filters`, await p.until(`location.search.includes('q=roc') && location.search.includes('kind=platforms') && location.search.includes('sort=relevance')`), await p.ev(at));
      await p.close();
    }
  },
  async about() {
    const heads = "[...document.querySelectorAll('main h1, main h2')].map((h) => h.textContent).join('|')";
    const want = 'About Talon|What Talon indexes|Publish your package';
    const inView = "(() => { const t = document.querySelector('#publish').getBoundingClientRect().top; return t >= -2 && t < innerHeight / 2; })()";
    for (const dark of [false, true]) for (const width of [360, 1280]) {
      const p = await chrome.page({ width, dark });
      await p.open('/about'); await sleep(250);
      ok(`about ${width}${dark ? ' dark' : ''}: title, 3 headings, 3 steps, command`, await p.ev(`document.title === 'About Talon' && ${heads} === '${want}' && document.querySelectorAll('#publish ol > li').length === 3 && document.querySelector('#publish-command').textContent.startsWith('curl https://registry.roc-talon.org/v1/releases --json ') && document.documentElement.scrollWidth <= ${width}`), await p.ev(heads));
      await p.close();
    }
    let p = await chrome.page({ width: 1280 });
    await p.open('/'); await sleep(250);
    await p.ev("window.mark = 1; document.querySelector('#register a[href=\"/about#publish\"]').click()");
    ok('the link of the home section opens /about at the publish section', await p.until(`location.pathname === '/about' && location.hash === '#publish' && document.querySelector('#publish') && ${inView}`), await p.ev('location.href + " " + scrollY'));
    ok('one document, the title is About Talon', (await p.ev('mark')) === 1 && (await p.ev('document.title')) === 'About Talon');
    await frames(p);
    ok('it stays at the section', await p.ev(inView));
    await p.ev('history.back()');
    ok('back: the home page, the section of the link', await p.until("location.pathname === '/' && document.querySelector('#register')"));
    await frames(p);
    ok('back: the hero link and the section are there', await p.ev("!!document.querySelector('#register a[href=\"/about#publish\"]')"));
    // the About link of the header, and of the footer
    await p.ev("document.querySelector('header nav a[href=\"/about\"]').click()");
    ok('the About link of the home header', await p.until(`location.pathname === '/about' && ${heads} === '${want}'`));
    ok('a new page starts at the top', await p.ev('scrollY') === 0);
    ok('on /about the header has no hero link and the footer has About', await p.ev("!document.querySelector('a[href=\"#register\"]') && !!document.querySelector('footer a[href=\"/about\"]')"));
    clean('about', p);
    await p.close();
    p = await chrome.page({ width: 1280 });
    await p.open('/about#publish'); await sleep(300);
    ok('a direct load of /about#publish shows the section', await p.ev(inView), await p.ev('scrollY'));
    await p.close();
    for (const [name, o] of [['JavaScript off', { js: false }], ['no JSPI', {}]]) {
      const n = await chrome.page({ width: 1280, ...o });
      if (o.js !== false) await n.send('Page.addScriptToEvaluateOnNewDocument', { source: 'delete WebAssembly.Suspending; delete WebAssembly.promising;' });
      await n.goto('/'); await n.until("document.readyState === 'complete' && document.querySelector('#register')"); await sleep(300);
      await n.ev("document.querySelector('#register a[href=\"/about#publish\"]').click()");
      ok(`${name}: the link opens /about at the publish section`, await n.until(`location.pathname === '/about' && document.readyState === 'complete' && ${inView}`), await n.ev('location.href + " " + scrollY'));
      await n.close();
    }
  },
  async register() {
    const p = await chrome.page({ width: 1280 });
    await p.open('/');
    await sleep(250);
    const link = "[...document.querySelectorAll('header a')].find((a) => a.textContent === 'Make your package discoverable')";
    ok('home: the link with the exact text, href #register', await p.ev(`!!(${link}) && ${link}.getAttribute('href') === '#register'`));
    ok('home: the link is below the counts, on its own line', await p.ev(`(() => { const l = ${link}.getBoundingClientRect(); const c = document.querySelector('a[href="/search?kind=tools"]').getBoundingClientRect(); return l.top >= c.bottom - 1 && l.height >= 44; })()`));
    ok('home: the section has the heading, the text and the link to /about#publish', await p.ev("(() => { const s = document.querySelector('section#register'); return !!s && s.querySelector('h2').textContent === 'Make your package discoverable' && !s.querySelector('ol') && s.textContent.includes('tln add you/your-package') && s.querySelector('a[href=\"https://github.com/roc-lang/release-package\"]') && [...s.querySelectorAll('a')].some((a) => a.textContent === 'How publishing works' && a.getAttribute('href') === '/about#publish'); })()"));
    await p.ev(`${link}.click()`);
    ok('a click shows the section, the URL has the hash', await p.until("location.hash === '#register' && document.querySelector('#register').getBoundingClientRect().top < innerHeight && document.querySelector('#register').getBoundingClientRect().top >= -2"), await p.ev("[location.hash, scrollY, innerHeight, document.documentElement.scrollHeight, document.querySelector('#register').getBoundingClientRect().top].join()"));
    ok('no page load', p.requests('Document').length === 1);
    await p.ev('history.back()');
    ok('back: no hash, the top of the page', await p.until("location.hash === '' && scrollY < 50"), await p.ev('location.hash + scrollY'));
    clean('register', p);
    await p.close();
    for (const u of ['/about', '/search?q=roc', PKG, '/nope']) {
      const o = await chrome.page({ width: 1280 });
      await o.open(u);
      ok(`not on ${u}`, await o.ev("![...document.querySelectorAll('a')].some((a) => a.textContent === 'Make your package discoverable') && !document.querySelector('#register')"));
      await o.close();
    }
    const html = await (await fetch(base + '/')).text();
    ok('no JavaScript: the server page has the link and the target', html.includes('href="#register"') && html.includes('id="register"'));
  },
  // Slice 314c3 (Design Q724): the author text of /about says what a release can have. It needs no registry (the text is in the template). The text is a proposal for the review: see section 6 of docs/slices/314c3-site.md.
  async about_text() {
    const html = await (await fetch(base + '/about')).text();
    const section = /<section id="publish"[\s\S]*?<\/section>/.exec(html)?.[0] ?? '';
    const plain = section.replace(/<[^>]+>/g, '').replace(/\s+/g, ' ');
    ok('publish: step 1 names the three kinds', plain.includes('Bundle your package, platform or app with roc bundle.'), plain.slice(0, 160));
    ok('publish: a release has one package or platform file and one app file', plain.includes('One release can have one package or platform file and one app file.'));
    ok('publish: the app gets its name from the repository', plain.includes('Talon names the app from the repository: the app in you/joy is you/joy/joy.'));
    ok('publish: no rule about file prefixes', !/prefix/i.test(plain));
    ok('publish: the link to release-package stays, 3 steps stay', section.includes('href="https://github.com/roc-lang/release-package"') && (section.match(/<li[ >]/g) ?? []).length === 3);
  },
  // Slice 314c3 (Design Q724, N9): an app in a bare file is in the member `apps` of the registry, never in `releases`. Needs the fake registry with `APPS=1`:
  //   APPS=1 node tests/e2e/fake-registry.mjs 8801, a site on it (see the top of fake-registry.mjs), the cron run until `left: 0`, then:
  //   FAKE_REGISTRY=1 FAKE_APPS=1 node tests/e2e/e2e.mjs http://localhost:8799 app_bare
  // fake-joy: a platform in `releases` and an app in `apps`. fake-solo: an app alone (`releases` empty, the last row of its page is in `apps`). fake-yanked: an app alone, yanked.
  async app_bare() {
    if (!process.env.FAKE_REGISTRY || !process.env.FAKE_APPS) { console.log('     skipped: set FAKE_REGISTRY=1 FAKE_APPS=1 (needs APPS=1 node tests/e2e/fake-registry.mjs)'); return; }
    const get = (u) => fetch(base + u, { redirect: 'manual' });
    const api = async (u) => { const r = await get(u); return r.status === 200 ? r.json() : { status: r.status }; };
    const JOY = 'fake-owner/fake-joy', APP = `${JOY}/fake-joy`, SOLO = 'fake-owner/fake-solo/fake-solo', YANKED = 'fake-owner/fake-yanked/fake-yanked';
    // The pair: 2 packages. The app has the words of a tool and the install line with its full name (S-55).
    const app = await api(`/api/packages/${APP}`);
    ok('pair: the app has a page, its kind is a tool', app.card?.name === APP && app.card.fact === 'Tool', JSON.stringify(app.card ?? app));
    ok('pair: the install line is `tln tool install` with the full name', JSON.stringify(app.install ?? '').includes(`tln tool install ${APP}`), JSON.stringify(app.install));
    const plat = await api(`/api/packages/${JOY}`);
    ok('pair: the platform has a page and names the app as a sibling', plat.card?.name === JOY && (plat.siblings ?? []).some((r) => r.path && JSON.stringify(r.path).includes(`/packages/${APP}`)), JSON.stringify(plat.siblings));
    // An app alone: its page is there, `owner/repo` is not a page.
    const solo = await api(`/api/packages/${SOLO}`);
    ok('app alone (the last row of a page is in apps): the page is there', solo.card?.name === SOLO && solo.card.fact === 'Tool', JSON.stringify(solo.card ?? solo));
    ok('app alone: owner/repo is 404', (await get('/packages/fake-owner/fake-solo')).status === 404);
    // A yanked app: the page says so, the search does not list it.
    const yanked = await api(`/api/packages/${YANKED}`);
    ok('yanked app: the page is there and says that no version is left', yanked.gone === true, JSON.stringify(yanked.gone));
    // Slice 333 (C3c, S-111, S-112): an app that the operator yanked is a retired group: no package. The page and the API path answer 404 with `noindex`; the search and the sitemap do not have it. C3d: the author yank above stays Gone.
    const RETIRED = 'fake-owner/fake-retired/fake-retired';
    const page404 = await get(`/packages/${RETIRED}`);
    const body404 = await page404.text();
    ok('retired app (operator yank): the page answers 404 with noindex', page404.status === 404 && (body404.includes('noindex') || (page404.headers.get('x-robots-tag') ?? '').includes('noindex')), String(page404.status));
    ok('retired app: the API path answers 404', (await get(`/api/packages/${RETIRED}`)).status === 404);
    ok('retired app: not in the sitemap', !(await (await get('/sitemap.xml')).text()).includes('fake-retired'));
    const found = await api('/api/search?q=fake&kind=tools');
    const names = (found.items ?? []).map((c) => c.name);
    ok('search, tools: the app of the pair and the app alone are found, the yanked app is not', names.includes(APP) && names.includes(SOLO) && !names.includes(YANKED) && !names.includes(RETIRED), names.join());
    ok('search, packages: no app', ((await api('/api/search?q=fake&kind=packages')).items ?? []).every((c) => !c.name.endsWith('/fake-joy') || c.name === JOY));
    // The browser: the page of the app shows the install line.
    const p = await chrome.page();
    await p.open(`/packages/${APP}`);
    ok('page: the install line is on the page', await p.until(`document.body.innerText.includes('tln tool install ${APP}')`), await p.ev('document.body.innerText.slice(0, 300)'));
    clean('app_bare', p);
    await p.close();
    // The home page counts the tools: at least the 2 of the fake registry.
    ok('home: the count of tools has the 2 apps', (await api('/api/home')).tools >= 2);
  },
  // Slice 312b (R-MD1, R-MD8, G8): needs the fake registry of `fake-registry.mjs` (the live one has no `/v1/repos` yet). Run it as `FAKE_REGISTRY=1 node e2e.mjs <base> repo_text`.
  // Proposals for the layout (the code agent may change them with the test): the tags of a package are links inside an element with aria-label="Tags"; the licence is in the Fact "License".
  async repo_text() {
    if (!process.env.FAKE_REGISTRY) { console.log('     skipped: set FAKE_REGISTRY=1 (needs tests/e2e/fake-registry.mjs)'); return; }
    const PARSER = '/packages/lukewilliamboswell/roc-parser';
    const get = (u) => fetch(base + u, { redirect: 'manual' });
    // The card of a search result: the description of the repository, with the text as text (R-MD1, hostile text).
    let p = await chrome.page();
    await p.open('/search?q=roc-boink');
    const card = "document.querySelector('#results li').innerText";
    ok('card: shows the description', await p.until(`${card}.includes('Native <desktop> apps in Roc')`), await p.ev(card));
    await p.close();
    p = await chrome.page();
    await p.open('/search?q=roc-parser');
    ok('card: hostile description is text, no element', await p.until(`${card}.includes('<script>alert(1)</script>')`) && await p.ev("document.querySelector('#results li p').children.length === 0 && !document.querySelector('#results li script')"), await p.ev(card));
    ok('card: the hole, the entity and the quotes stay as text', await p.ev(`${card}.includes('{hole}') && ${card}.includes('&amp; end')`));
    clean('card', p);
    await p.close();
    // A package with no text keeps the stub of today (null fields, R-MD1).
    p = await chrome.page();
    await p.open('/packages/roc-lang/path');
    ok('null fields: the page still has its stubs', await p.ev("document.body.innerText.includes('No description yet')") && await p.ev("document.body.innerText.includes('Not known yet')"));
    await p.close();
    // The search: by the whole tag, and by a word of the description (R-MD8).
    p = await chrome.page();
    await p.open('/search?q=parsing');
    ok('search: the tag finds the package (the description has no such word)', await p.until("[...document.querySelectorAll('#results a')].some((a) => a.getAttribute('href') === '/packages/lukewilliamboswell/roc-parser')"));
    await p.open('/search?q=parsin');
    ok('search: a part of a tag finds nothing by the tag (the whole tag only)', !(await p.until("[...document.querySelectorAll('#results a')].some((a) => a.getAttribute('href') === '/packages/lukewilliamboswell/roc-parser')", 1500)));
    await p.open('/search?q=NATIVE');
    ok('search: a word of the description, with no letter case', await p.until("[...document.querySelectorAll('#results a')].some((a) => a.getAttribute('href').toLowerCase().startsWith('/packages/karakatiza666/roc-boink'))"));
    await p.open('/search?q=ative');
    ok('search: the text inside a word of the description', await p.until("[...document.querySelectorAll('#results a')].some((a) => a.getAttribute('href').toLowerCase().startsWith('/packages/karakatiza666/roc-boink'))"));
    clean('search', p);
    await p.close();
    // The module text of a card (R-MD8) is its own line, visible in full: measure the boxes, a text match does not see a clamp.
    const boxes = `(() => {
      const li = [...document.querySelectorAll('#results > li')].find((x) => x.querySelector('a').getAttribute('href').toLowerCase().includes('roc-parser'));
      if (!li) return 'no card';
      const art = li.querySelector('article');
      const el = [...art.querySelectorAll('p, span')].find((e) => [...e.childNodes].some((n) => n.nodeType === 3 && n.textContent.includes('Exposes ')));
      if (!el) return 'no module text';
      const r = el.getBoundingClientRect(), a = art.getBoundingClientRect(), facts = art.querySelector('.mt-auto').getBoundingClientRect();
      const out = [];
      if (r.height < 1 || r.width < 1) out.push('no box');
      if (r.top < a.top - 0.5 || r.bottom > a.bottom + 0.5 || r.left < a.left - 0.5 || r.right > a.right + 0.5) out.push('outside the card');
      for (let n = el.parentElement; n && n !== art; n = n.parentElement) { const c = getComputedStyle(n); if (c.overflow !== 'visible') { const b = n.getBoundingClientRect(); if (r.top < b.top - 0.5 || r.bottom > b.bottom + 0.5 || r.right > b.right + 0.5) out.push('cut by ' + n.tagName); } }
      if (el.scrollWidth > el.clientWidth + 1) out.push('truncated');
      if (el.closest('p').innerText.includes('Parser combinators')) out.push('shares the paragraph with the description');
      if (r.bottom > facts.top + 0.5) out.push('over the facts');
      return out.join(', ');
    })()`;
    for (const width of [360, 768, 1440]) {
      p = await chrome.page({ width });
      await p.open('/search?q=parser');
      ok(`card at ${width}: the module text is visible in full, in its own line`, await p.until("[...document.querySelectorAll('#results > li')].some((x) => x.innerText.includes('Exposes '))") && (await p.ev(boxes)) === '', await p.ev(boxes));
      await p.close();
    }
    // A package with a file prefix (roc-boink/boink) has the text of its repository (R-MD1).
    p = await chrome.page();
    await p.open('/packages/Karakatiza666/roc-boink/boink');
    ok('prefixed package: the description of the repository', await p.ev("document.body.innerText.includes('Native <desktop> apps in Roc')"));
    await p.close();
    // The package page: description, tags as links to the search, licence (R-MD1, R-MD8).
    p = await chrome.page();
    await p.open(PARSER);
    ok('page: the hostile description is text', await p.ev("document.body.innerText.includes('Parser combinators </script><script>alert(1)</script> \"quoted\"')"));
    ok('page: the licence', await p.ev("[...document.querySelectorAll('dt')].some((dt) => dt.textContent.trim() === 'License' && dt.nextElementSibling?.textContent.trim() === 'UPL-1.0')"), await p.ev("document.querySelector('aside')?.innerText"));
    const tags = await p.ev("[...document.querySelectorAll('[aria-label=\"Tags\"] a')].map((a) => a.textContent.trim() + ' ' + a.getAttribute('href'))");
    ok('page: each tag links to the search for it', JSON.stringify(tags) === JSON.stringify(['parsing /search?q=parsing', 'combinators /search?q=combinators']), JSON.stringify(tags));
    await p.ev("document.querySelector('[aria-label=\"Tags\"] a').click()");
    ok('page: a tag opens the search, which finds this package', await p.until(`${at} === '/search?q=parsing' && document.querySelectorAll('#results > li').length > 0`));
    clean('page', p);
    await p.close();
    // The head: the description of the repository, escaped, in `meta description` and `og:description` (R-MD1).
    const html = await (await get(PARSER)).text();
    const metas = [...html.matchAll(/<meta (?:name="description"|property="og:description") content="([^"]*)"/g)].map((m) => m[1]);
    ok('head: both descriptions have the text, escaped', metas.length === 2 && metas.every((m) => m.includes('Parser combinators &lt;/script&gt;&lt;script&gt;alert(1)&lt;/script&gt; &quot;quoted&quot;')), metas.join(' | '));
    ok('head: no raw script in the page from the text', !html.includes('alert(1)</script><script>') && !html.includes('</script><script>alert'));
    const plain = await (await get('/packages/roc-lang/path')).text();
    ok('head: no description: the text of today', /<meta name="description" content="roc-lang\/path [^"]* for the Roc language\./.test(plain) || /<meta name="description" content="roc-lang\/path [^"]*Package/.test(plain), (/<meta name="description"[^>]*>/.exec(plain) ?? [''])[0]);
    // The seed in the page: the hostile text cannot close the script (R-MD1, hostile text).
    ok('hydrate: the page with a hostile description hydrates', await (async () => { const q2 = await chrome.page(); const up = await q2.open(PARSER); await sleep(250); const good = up?.hydrated === true && !(up.repairs > 0); await q2.close(); return good; })());
  },
  // Slice 325 (docs/slices/325-readme.md 7.2, E1 to E12): the README of a package. Needs the 2 fakes and a new `--persist-to` directory, see the top of fake-readme.mjs:
  //   FAKE_REGISTRY=1 FAKE_APPS=1 FAKE_README=http://127.0.0.1:8805 node tests/e2e/e2e.mjs http://localhost:8799 readme
  // No check loads an outside host: the browser blocks each https URL, and the checks read `src` and `href`.
  async readme() {
    const fake = process.env.FAKE_README;
    if (!fake || !process.env.FAKE_REGISTRY || !process.env.FAKE_APPS) { console.log('     skipped: set FAKE_README=<url of fake-readme.mjs> FAKE_REGISTRY=1 FAKE_APPS=1'); return; }
    const FULL = '/packages/roc-lang/basic-cli', IMAGES = '/packages/fake-owner/fake-yanked/fake-yanked', HOSTILE = '/packages/fake-owner/fake-solo/fake-solo', LONG = '/packages/niclas-ahden/roc-pg', FAILS = '/packages/niclas-ahden/roc-zip';
    const asked = async (pkg) => (await (await fetch(`${fake}/__log`)).json()).filter((u) => u.toLowerCase().startsWith(`/${pkg.split('/').slice(2, 4).join('/')}/`.toLowerCase()));
    const view = async (pkg) => { const r = await fetch(base + pkg); return { status: r.status, csp: r.headers.get('content-security-policy') ?? '', html: await r.text() }; };
    const blocked = (x) => x.includes('BLOCKED');
    const page = async (o) => { const p = await chrome.page(o); await p.send('Network.setBlockedURLs', { urls: ['https://*'] }); return p; };
    const text = "document.querySelector('#readme').innerText";

    // E10: the Cache API keeps an answer, and does not keep a failure.
    await view(IMAGES);
    const once = (await asked(IMAGES)).length;
    await view(IMAGES); await view(IMAGES);
    ok('E10: the second view sends no request to the host', once >= 1 && (await asked(IMAGES)).length === once, `${once} then ${(await asked(IMAGES)).length}`);
    await view(PKG);
    const none = (await asked(PKG)).length;
    await view(PKG);
    ok('E10: a 404 is kept too', none >= 1 && (await asked(PKG)).length === none, `${none} then ${(await asked(PKG)).length}`);
    const before = (await asked(FAILS)).length;
    await view(FAILS); await view(FAILS);
    ok('E10: after a 500 the next view asks again', (await asked(FAILS)).length === before + 2, `${before} then ${(await asked(FAILS)).length}`);

    // E4: the hydration keeps the nodes of the server. E1, E2: the README and the layout.
    let p = await page();
    await p.send('Page.addScriptToEvaluateOnNewDocument', { source: "new MutationObserver((_, o) => { const e = document.querySelector('#readme .readme'); if (e) { window.first = e; window.table = e.querySelector('table'); if (window.table) o.disconnect(); } }).observe(document, { childList: true, subtree: true });" });
    const up = await p.open(FULL); await sleep(250);
    ok('E4: hydrated with no repair', up?.hydrated === true && !(up.repairs > 0), JSON.stringify(up));
    ok('E4: the README nodes of the server are still there', await p.ev("!!window.first && document.querySelector('#readme .readme') === first && !!window.table && document.querySelector('#readme table') === table"));
    const tag = (await asked(FULL))[0].split('/')[3];
    ok('E1: the headings, one level down, with `readme-` ids', await p.ev("[...document.querySelectorAll('#readme :is(h1, h2, h3, h4, h5, h6)')].map((h) => h.localName + ' ' + h.id).join()") === 'h2 readme-sample-platform,h3 readme-install,h3 readme-install-1,h3 ', await p.ev("[...document.querySelectorAll('#readme :is(h1, h2, h3, h4, h5, h6)')].map((h) => h.localName + ' ' + h.id).join()"));
    ok('E1: a table with a head and a padded row', await p.ev("document.querySelectorAll('#readme thead th').length === 2 && document.querySelectorAll('#readme tbody tr').length === 2 && document.querySelectorAll('#readme tbody td').length === 4"));
    ok('E1: a list of 4 levels, and a list that starts at 3', await p.ev("document.querySelector('#readme ul ul ul ul > li')?.textContent === 'level four' && document.querySelector('#readme ol').start === 3"));
    const hrefs = await p.ev("[...document.querySelectorAll('#readme .readme a')].map((a) => a.getAttribute('href'))");
    const blob = `https://github.com/roc-lang/basic-cli/blob/${tag}`;
    ok('E1: a relative link goes to the file at the tag', [`${blob}/docs/a.md#x`, `${blob}/x.md`, `${blob}/LICENSE`, `${blob}/docs/x.md`, '#readme-install', 'https://example.com/a_(b)'].every((h) => hrefs.includes(h)), hrefs.join(' '));
    ok('S-102: each link of the README has the rel', await p.ev("[...document.querySelectorAll('#readme .readme a')].every((a) => a.getAttribute('rel') === 'nofollow ugc noopener')"));
    ok('E2: no heading Overview', await p.ev("![...document.querySelectorAll('h1, h2, h3')].some((h) => h.textContent.trim() === 'Overview') && !document.querySelector('#overview')"));
    const tabs = await p.ev("[...document.querySelectorAll('nav[aria-label=\"On this page\"] a')].map((a) => a.childNodes[0].textContent + ' ' + a.getAttribute('href')).join()");
    ok('E2: the tabs', tabs === 'README #readme,Modules #modules,Dependencies #dependencies,Versions #versions', tabs);
    ok('E2: README, Modules, Dependencies in this order', await p.ev("(() => { const at = ['readme', 'modules', 'dependencies'].map((i) => document.getElementById(i)); return at.every((e, i) => e && (i === 0 || (at[i - 1].compareDocumentPosition(e) & Node.DOCUMENT_POSITION_FOLLOWING) && at[i - 1].parentElement === e.parentElement)); })()"));
    ok('E2: the tags are in the facts, after the repository', await p.ev("[...document.querySelectorAll('aside dt')].map((d) => d.textContent).slice(0, 2).join() === 'Repository,Tags' && [...document.querySelectorAll('aside [aria-label=\"Tags\"] a')].map((a) => a.textContent).join() === 'cli,platform' && document.querySelectorAll('[aria-label=\"Tags\"]').length === 1"), await p.ev("[...document.querySelectorAll('aside dt')].map((d) => d.textContent).join()"));
    ok('E2: the header line is in the hero, after the install command', await p.ev("(() => { const h = [...document.querySelectorAll('main h2')].filter((x) => x.textContent === 'In the app header'); const hero = document.querySelector('main > div'); const line = hero.querySelector('pre'); return h.length === 1 && hero.contains(h[0]) && line.textContent.startsWith('pf: platform \"https://github.com/') && hero.querySelector('code').textContent.startsWith('tln ') && !!(hero.querySelector('code').compareDocumentPosition(line) & Node.DOCUMENT_POSITION_FOLLOWING) && hero.querySelectorAll('[data-copy]').length === 2; })()"));
    ok('E2: with a README the description is not on the page', !(await p.ev("document.querySelector('main').innerText")).includes('Command-line platform for Roc'));
    // E11
    await p.ev("navigator.clipboard.writeText = async (t) => { window.copied = t; }; document.querySelector('#readme [data-copy]').click(); 1");
    ok('E11: Copy copies the exact code and says Copied', await p.until(`window.copied === ${JSON.stringify(CODE)} && document.querySelector('#readme [data-copy-label]').textContent === 'Copied'`), await p.ev('window.copied'));
    ok('E11: the button shows, and the code has the same text', await p.ev(`document.querySelector('#readme [data-copy]').checkVisibility() && document.querySelector('#readme pre code').textContent === ${JSON.stringify(CODE)}`));
    clean('E1', p);
    await p.close();

    // E9, and the images of E1
    ok('E9: the policy', (await view(IMAGES)).csp.includes("img-src 'self' https:;"));
    p = await page();
    await p.open(IMAGES); await sleep(250);
    const imgs = await p.ev("[...document.querySelectorAll('#readme img')].map((i) => ({ src: i.getAttribute('src'), alt: i.alt, width: i.getAttribute('width'), lazy: i.getAttribute('loading'), policy: i.getAttribute('referrerpolicy') }))");
    const raw = `https://raw.githubusercontent.com/fake-owner/fake-yanked/${(await asked(IMAGES))[0].split('/')[3]}`;
    ok('E1: a relative image is the raw file at the tag', imgs[0]?.src === `${raw}/img/a%20b.png` && imgs[2]?.src === `${raw}/logo.png` && imgs[2].width === '200' && imgs[2].alt === 'Logo', JSON.stringify(imgs));
    ok('E9: an https image of another host is an image with no referrer', imgs[1]?.src === 'https://img.example/b.svg?a=1&b=2' && imgs.length === 5 && imgs.every((i) => i.policy === 'no-referrer' && i.lazy === 'lazy'));
    ok('E9: an http image is a link', await p.ev("[...document.querySelectorAll('#readme a')].some((a) => a.getAttribute('href') === 'http://img.example/c.png' && a.textContent === 'plain')"));
    ok('E9: an image in a link keeps the link', await p.ev("document.querySelector('#readme a[href=\"https://ci.example/\"] > img')?.alt === 'badge'"));
    ok('E9: the browser sends no request to an http host', !p.requests().some((u) => u.startsWith('http://img.example')));
    clean('E9', p, blocked);
    await p.close();

    // E3
    p = await page();
    let dialogs = 0;
    p.on('Page.javascriptDialogOpening', () => { dialogs++; p.send('Page.handleJavaScriptDialog', { accept: true }); });
    const evil = await p.open(HOSTILE); await sleep(400);
    ok('E3: hydrated with no repair', evil?.hydrated === true && !(evil.repairs > 0), JSON.stringify(evil));
    const found = await p.ev("[...document.querySelectorAll('#readme .readme *')].filter((e) => ['script', 'iframe', 'style', 'svg', 'plaintext', 'object'].includes(e.localName) || e.getAttributeNames().some((n) => n.startsWith('on') || n === 'style' || n === 'srcdoc') || ['href', 'src'].some((n) => e.hasAttribute(n) && !/^(https:\\/\\/|http:\\/\\/|mailto:|#readme-)/i.test(e.getAttribute(n)))).map((e) => e.outerHTML)");
    ok('E3: no script, no handler, no other scheme', found.length === 0 && await p.ev("document.querySelectorAll('#readme .readme *').length > 20"), found.join(' '));
    ok('E3: no dialog, the page is whole', dialogs === 0 && await p.ev("getComputedStyle(document.body).display !== 'none' && !!document.querySelector('#versions') && !document.querySelector('#readme #dependencies')"), dialogs);
    ok('E3: no link in a link', await p.ev("!document.querySelector('#readme a a') && document.querySelectorAll('#readme .readme a').length > 0"));
    clean('E3', p, blocked);
    await p.close();

    // E5
    p = await page();
    await p.open('/search?q=basic-cli');
    await p.ev(`window.mark = 1; document.querySelector('#results a[href="${FULL}"]').click(); 1`);
    ok('E5: a search result opens the page with its README, in the same document', await p.until("location.pathname === '" + FULL + "' && document.querySelector('#readme .readme table') && document.querySelector('#readme-install')") && (await p.ev('window.mark')) === 1 && p.requests('Document').length === 1);
    clean('E5', p);
    await p.close();

    // E6
    const shows = async (name, pkg, wants, not = []) => {
      const { status } = await view(pkg);
      const q2 = await page();
      const u = await q2.open(pkg);
      const t = await q2.ev(text);
      ok(name, status === 200 && u?.hydrated === true && !(u.repairs > 0) && wants.every((w) => t.includes(w)) && not.every((w) => !t.includes(w)) && await q2.ev("!!document.querySelector('#dependencies') && !!document.querySelector('#versions')"), `${status} ${t.slice(0, 200).replace(/\n/g, ' / ')}`);
      const link = await q2.ev("[...document.querySelectorAll('#readme a')].at(-1)?.getAttribute('href')");
      await q2.close();
      return link;
    };
    const to = (pkg) => `https://github.com${pkg.replace('/packages', '')}`;
    ok('E6: the stub links to the README on GitHub', (await shows('E6: 404: the description and the stub', PKG, ['Parser combinators', 'No README yet', 'README on GitHub'], ['could not be loaded'])) === `${to(PKG)}#readme`);
    await shows('E6: 500: the README could not be loaded', FAILS, ['The README could not be loaded', 'README on GitHub']);
    const start = Date.now();
    const late = await view('/packages/niclas-ahden/roc-vcr');
    ok('E6: an answer after 6 s: the page comes before it, with the stub', late.status === 200 && Date.now() - start < 5900 && late.html.includes('The README could not be loaded') && late.html.includes('id="versions"'), `${Date.now() - start} ms`);

    // E7
    const link = await shows('E7: over the budget: the README continues on GitHub', LONG, ['Some words of a long text.', 'The README continues on GitHub']);
    ok('E7: the link goes to the file at the tag', link === `${to(LONG)}/blob/${(await asked(LONG))[0].split('/')[3]}/README.md`, link);
    for (const [name, pkg] of [['work', 'roc-url'], ['bytes', 'roc-xml'], ['depth', 'roc-md5'], ['cells', 'roc-crc32']]) await shows(`E7: over the guard (${name}): the stub`, `/packages/niclas-ahden/${pkg}`, ['The README is too large to show here', 'README on GitHub'], ['continues on GitHub', 'will load']);
    await shows('E7: at the limit of the guard the README is parsed', '/packages/niclas-ahden/roc-xlsx', ['a!!!!!!!!'], ['too large', 'continues on GitHub']);
    // 4.6: only `Loading` is `no-store`.
    for (const u of [FULL, PKG, FAILS, '/packages/niclas-ahden/roc-url']) for (const path of [u, `/api${u}`]) { const c = (await fetch(base + path)).headers.get('cache-control'); ok(`4.6: the cache-control of ${path} is as before`, c === 'public, max-age=60, stale-while-revalidate=600', c); }

    // E8: 2 packages of one repository and one tag have one answer in the cache, in the two orders of the requests.
    const JOY = '/packages/fake-owner/fake-joy', FROM = 'From the README of the repository fake-owner/fake-joy';
    await shows('E8: a package with no prefix has no such line', JOY, ['The text of the repository.'], [FROM]);
    await shows('E8: a prefixed package names the repository', `${JOY}/fake-joy`, [FROM, 'The text of the repository.']);
    await shows('E8: and the package with no prefix still has no such line', JOY, ['The text of the repository.'], [FROM]);

    // E12
    for (const dark of [false, true]) for (const u of [FULL, IMAGES, HOSTILE, LONG, `${JOY}/fake-joy`, FAILS]) {
      p = await page({ dark, width: dark ? 360 : 1280 });
      await p.open(u); await p.ev('document.fonts.ready.then(() => 1)');
      ok(`E12: ${u} is not wider than the window`, (await p.ev('document.documentElement.scrollWidth')) <= (dark ? 360 : 1280), await p.ev('document.documentElement.scrollWidth'));
      await p.ev(axe + ';1');
      const r = await p.ev("axe.run({ resultTypes: ['violations'] }).then((r) => r.violations.map((v) => `${v.id} (${v.impact}): ${v.nodes.length} ${v.nodes[0].target} ${v.nodes[0].failureSummary.slice(0, 160)}`))");
      ok(`E12: axe ${dark ? 'dark 360' : 'light 1280'} ${u}`, r.length === 0, r.join('\n     '));
      await p.close();
    }
  },
  // Slice 325, 4.6 and E13: a parse that is not complete, and one that kills its request. Needs a test build with no guard, made in a copy of site/ with test-build.mjs, and the fakes as `readme`:
  //   FAKE_TEST_BUILD=1 FAKE_README=http://127.0.0.1:8805 node tests/e2e/e2e.mjs http://localhost:8799 readme_marker
  // The marker of 60 s is a real one: the check waits 61 s after the request that dies.
  async readme_marker() {
    const fake = process.env.FAKE_README;
    if (!fake || !process.env.FAKE_TEST_BUILD) { console.log('     skipped: set FAKE_README=<url of fake-readme.mjs> FAKE_TEST_BUILD=1 (needs a build of test-build.mjs)'); return; }
    const LOADING = 'The README will load in about a minute. Refresh the page to see it.', LARGE = 'The README is too large to show here';
    const SLOW = '/packages/niclas-ahden/roc-hmac', SOON = '/packages/niclas-ahden/roc-prng', DIES = '/packages/niclas-ahden/roc-md5';
    const asked = async (pkg) => (await (await fetch(`${fake}/__log`)).json()).filter((u) => u.startsWith(pkg.replace('/packages', '') + '/')).length;
    const view = async (path) => { const t = performance.now(); const r = await fetch(base + path); const html = await r.text(); return { status: r.status, cache: r.headers.get('cache-control'), html, ms: Math.round(performance.now() - t) }; };
    const say = (r) => `${r.status} ${r.ms} ms ${r.cache}`;
    // The first view of a package, and its marker is in the cache: a short time after the GET of the README.
    const started = async (pkg) => { const box = {}; const first = view(pkg).then((r) => { box.done = true; return r; }); while (!(await asked(pkg))) await sleep(10); await sleep(100); return { first, box }; };

    // A new marker.
    const slow = await started(SLOW);
    const [page, api] = await Promise.all([view(SLOW), view(`/api${SLOW}`)]);
    ok('E13: a new marker: the page says that the README will load, after 500 ms', page.status === 200 && page.ms >= 500 && page.html.includes(LOADING) && !page.html.includes(LARGE) && page.html.includes('id="versions"') && !slow.box.done, say(page));
    ok('E13: the page is no-store', page.cache === 'no-store', page.cache);
    ok('E13: the /api answer too', api.status === 200 && api.ms >= 500 && api.cache === 'no-store' && JSON.parse(api.html).readme === 'Loading', say(api));
    const p = await chrome.page();
    const up = await p.open(SLOW);
    ok('E13: the text and the link in the browser, hydrated with no repair', up?.hydrated === true && !(up.repairs > 0) && await p.ev(`document.querySelector('#readme').innerText.includes('${LOADING}') && document.querySelector('#readme a').getAttribute('href') === 'https://github.com/niclas-ahden/roc-hmac#readme'`), await p.ev("document.querySelector('#readme').innerText"));
    clean('E13', p);
    await p.close();
    const first = await slow.first;
    ok('E13: the view that parses waits and shows the README', first.status === 200 && first.html.includes('id="readme-slow"') && first.cache.includes('max-age=60'), say(first));
    const later = await view(SLOW);
    ok('E13: then each view shows it, from one GET', later.html.includes('id="readme-slow"') && later.cache.includes('max-age=60') && (await asked(SLOW)) === 1, `${say(later)}, ${await asked(SLOW)} GET`);

    // A marker that is replaced in the wait.
    const soon = await started(SOON);
    const second = await view(SOON);
    ok('E13: a marker that is replaced in the wait: the README', second.status === 200 && second.html.includes('id="readme-slow"') && second.cache.includes('max-age=60') && (await asked(SOON)) === 1, `${say(second)}, ${await asked(SOON)} GET`);
    ok('E13: and the first view has it', (await soon.first).html.includes('id="readme-slow"'));

    // A parse that dies.
    const dead = await view(DIES);
    const died = Date.now();
    ok('E13: the README kills its request (the test build has no guard)', dead.status >= 500, say(dead));
    const next = await view(DIES);
    ok('E13: the next view is 200 and says that the README will load', next.status === 200 && next.html.includes(LOADING) && next.cache === 'no-store' && next.html.includes('id="versions"') && (await asked(DIES)) === 1, `${say(next)}, ${await asked(DIES)} GET`);
    await sleep(Math.max(0, died + 61_000 - Date.now()));
    const old = await view(DIES);
    ok('E13: a marker of 60 s: too large', old.status === 200 && old.html.includes(LARGE) && !old.html.includes(LOADING) && old.cache.includes('max-age=60') && (await asked(DIES)) === 1, `${say(old)}, ${await asked(DIES)} GET`);
  },
  // Slice 340: the test results stay in the Cache API (CC1 to CC3). Needs the fake registry of `fake-compat.mjs`, which counts the GETs for each path:
  //   node tests/e2e/fake-compat.mjs 8806, a site on it with a new `--persist-to` directory (see the top of fake-compat.mjs), the cron run until `left: 0`, then:
  //   FAKE_COMPAT=http://localhost:8806 node tests/e2e/e2e.mjs http://localhost:8799 compat_cache
  // CC4 and CC5 have no check: nothing in a local run makes the put fail.
  async compat_cache() {
    const fake = process.env.FAKE_COMPAT;
    if (!fake) { console.log('     skipped: set FAKE_COMPAT=<url of fake-compat.mjs>'); return; }
    // A different package for each check: the results of one do not help the next.
    const TWICE = '/packages/roc-lang/basic-cli', BROKEN = PKG, CLIENT = '/packages/niclas-ahden/roc-pg';
    const UNREAD = 'The test results could not be read.';
    // The count of the GETs of `/v1/artifacts/{hash}/compat` since the last reset, for each hash. 2 versions can have one hash,
    // so "one time for each tested version" is: the sum of the counts is the number of versions with a result.
    const sum = (n) => n.reduce((a, b) => a + b, 0);
    const asked = async () => Object.entries(await (await fetch(`${fake}/__log`)).json()).filter(([path]) => path.endsWith('/compat')).map(([, n]) => n);
    const reset = () => fetch(`${fake}/__reset`);
    // `rows`: the versions with a result (the green stable number of the fixture). `results`: the bars and the numbers, to compare 2 views.
    const view = async (path) => { const r = await fetch(base + path); const html = await r.text(); return { status: r.status, html, rows: (html.match(/class="text-pass"/g) ?? []).length, results: (html.match(/<rect class="[^>]*>|class="text-(pass|fail)"[^>]*>[^<]*/g) ?? []).join() }; };
    const say = (r, n) => `${r.status}, ${r.rows} rows, GETs ${n.length ? n.join() : 'none'}`;

    // K1 (CC1, CC2).
    await reset();
    const one = await view(TWICE);
    const first = await asked();
    ok('K1 CC1: view 1 asks for each tested version one time', one.status === 200 && one.rows > 0 && one.html.includes('9.9.9') && sum(first) === one.rows, say(one, first));
    await reset();
    const two = await view(TWICE);
    const second = await asked();
    ok('K1 CC2: view 2 asks for none', second.length === 0, say(two, second));
    ok('K1 CC1: view 2 shows the same results', two.status === 200 && two.rows === one.rows && two.results === one.results, say(two, second));

    // K2 (CC3): one version gets 500, so the answer of the registry is `NoAnswer`.
    await reset();
    await fetch(`${fake}/__fail?n=1`);
    const bad1 = await view(BROKEN);
    const failed = await asked();
    ok('K2 CC3: a 500 for a version: the page is 200 with no results', bad1.status === 200 && bad1.html.includes(UNREAD) && bad1.rows === 0 && failed.length > 0, say(bad1, failed));
    await reset();
    const good1 = await view(BROKEN);
    const again = await asked();
    ok('K2 CC3: the next view asks again and shows the results', good1.status === 200 && !good1.html.includes(UNREAD) && good1.rows > 0 && sum(again) === good1.rows, say(good1, again));
    await reset();
    const good2 = await view(BROKEN);
    const after = await asked();
    ok('K2 CC1, CC2: the view after it asks for none, with the same results', after.length === 0 && good2.rows === good1.rows && good2.results === good1.results, say(good2, after));

    // K3 (CC2): a page view, then client navigation to the same package.
    await reset();
    const page = await view(CLIENT);
    const seen = await asked();
    ok('K3 the page view shows the results', page.status === 200 && page.rows > 0 && sum(seen) === page.rows, say(page, seen));
    const p = await chrome.page();
    await p.open('/search?q=roc-pg');
    await reset();
    await p.ev(`document.querySelector('#results a[href="${CLIENT}"]').click()`);
    const shown = await p.until(`location.pathname === '${CLIENT}' && document.querySelectorAll('#versions .text-pass').length === ${page.rows}`);
    const data = p.requests().filter((u) => u.startsWith('/api/packages/'));
    ok('K3 client navigation shows the results from /api/packages/...', shown && data.length === 1 && p.requests('Document').length === 1, data.join());
    const nav = await asked();
    ok('K3 CC2: client navigation asks for none', nav.length === 0, `GETs ${nav.length ? nav.join() : 'none'}`);
    clean('K3', p);
    await p.close();
  },
  async axe() {
    for (const dark of [false, true]) for (const u of ['/', '/about', '/search?q=roc', '/search?q=zzzz', PKG, '/packages/roc-lang/basic-cli', '/nope']) {
      const p = await chrome.page({ dark, width: dark ? 360 : 1280 });
      await p.open(u); await p.ev('document.fonts.ready.then(() => 1)');
      await p.ev(axe + ';1');
      const r = await p.ev("axe.run({ resultTypes: ['violations'] }).then((r) => r.violations.map((v) => `${v.id} (${v.impact}): ${v.nodes.length} ${v.nodes[0].target} ${v.nodes[0].failureSummary.slice(0, 160)}`))");
      ok(`axe ${dark ? 'dark 360' : 'light 1280'} ${u}`, r.length === 0, r.join('\n     '));
      await p.close();
    }
  },
};
try {
  for (const [name, f] of Object.entries(tests)) {
    if (filter && !filter.split(',').includes(name)) continue;
    console.log(`-- ${name}`);
    try { await f(); } catch (e) { ok(name, false, e.stack); }
  }
} finally { await chrome.close(); clearTimeout(limit); }
console.log(bad ? `${bad} FAILED, ${good} passed` : `all ${good} passed`);
process.exit(bad ? 1 : 0);
