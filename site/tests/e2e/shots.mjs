// Screenshots of each page: node shots.mjs <base url> <out dir> [filter]
import { mkdirSync, writeFileSync } from 'node:fs';
import { launch, sleep } from './browser.mjs';

const [base = 'http://localhost:8799', out = 'shots', filter = ''] = process.argv.slice(2);
const PAGES = {
  home: '/', about: '/about', search: '/search?q=roc', 'search-empty': '/search?q=graphql',
  package: '/packages/lukewilliamboswell/roc-parser', platform: '/packages/roc-lang/basic-cli', tool: '/packages/Karakatiza666/roc-boink/boink',
  'package-withdrawn': '/packages/roc-lang/path', notfound: '/packages/no/such',
};
mkdirSync(out, { recursive: true });
const chrome = await launch(base);
try {
  for (const [name, url] of Object.entries(PAGES)) for (const width of [1440, 768, 360]) for (const dark of [false, true]) {
    const file = `${name}-${width}-${dark ? 'dark' : 'light'}`;
    if (!file.includes(filter)) continue;
    const p = await chrome.page({ width, height: 900, dark });
    const up = await p.open(url);
    await p.ev('document.fonts.ready.then(() => 1)');
    await p.ev('document.activeElement?.blur()');
    await sleep(80);
    const wide = await p.ev('document.documentElement.scrollWidth');
    const height = await p.ev('document.documentElement.scrollHeight');
    const { data } = await p.send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true, clip: { x: 0, y: 0, width, height: Math.min(height, 6000), scale: 1 } });
    writeFileSync(`${out}/${file}.png`, Buffer.from(data, 'base64'));
    console.log(file, up?.hydrated === true ? 'hydrated' : `NOT HYDRATED ${JSON.stringify(up)}`, wide > width ? `TOO WIDE ${wide}` : '', p.problems().join(' | '));
    await p.close();
  }
} finally { await chrome.close(); }
