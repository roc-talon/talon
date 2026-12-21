// A fake registry for the preview of slice 322 (the module links, the Docs link): node fake-about.mjs [port] [full|derived]
// It passes each GET to the live registry (read only), and adds what the live registry has not got yet:
// - `GET /v1/repos`: the member `homepage` of roc-lang/basic-cli (rule H3).
// - `GET /v1/artifacts/{hash}` of basic-cli 0.29.0: the member `about` (R-AP2). Mode `full`: description, tags, docs and `module_docs`, and also a member `example`,
//   which the site must ignore (the key `example` is dropped, Design Q730 (7)).
//   Mode `derived`: no `about` and no `module_docs`, so the site derives the module links from the homepage and checks them with HEAD requests (S-87).
// Use: node tests/e2e/fake-about.mjs 8803 full
//      wrangler dev --local --test-scheduled --port 8799 --persist-to <a new directory> --var REGISTRY_URL:http://localhost:8803
import { createServer } from 'node:http';

const [port = '8803', mode = 'full'] = process.argv.slice(2);
const LIVE = 'https://registry.roc-talon.org';
const HASH = '9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC';
const HOMEPAGE = 'https://roc-lang.github.io/basic-cli/';

const ABOUT = {
  description: 'Command line programs for Roc: files, network, processes.',
  docs: 'https://roc-lang.github.io/basic-cli/0.29.0/',
  example: [
    'Read a line from the terminal and print it back <b>with no HTML</b>:',
    '',
    '```roc',
    'app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.29.0/x.tar.zst" }',
    '',
    'import pf.Stdin',
    'import pf.Stdout',
    '',
    'main! = |_args| {',
    '\tline = Stdin.line!()?',
    '\tStdout.line!("You said: ${line}")',
    '}',
    '```',
    '',
    'Run it with `roc main.roc`. Print a list of numbers with a loop:',
    '',
    '```roc',
    'for n in [1, 2, 3] {',
    '\tStdout.line!(n.to_str())?',
    '}',
    '```',
  ].join('\n'),
  license: 'UPL-1.0',
  module_docs: 'https://roc-lang.github.io/basic-cli/{version}/{module}/',
  tags: ['cli', 'platform'],
};

createServer(async (req, res) => {
  try {
    const live = await fetch(LIVE + req.url, { headers: { accept: 'application/json' } });
    let body = Buffer.from(await live.arrayBuffer());
    const path = req.url.split('?')[0];
    if (live.status === 200 && path === '/v1/repos') {
      const data = JSON.parse(body.toString());
      for (const item of data.repos ?? []) {
        if (item.name.toLowerCase() === 'roc-lang/basic-cli') item.homepage = HOMEPAGE;
      }
      body = Buffer.from(JSON.stringify(data));
    }
    if (live.status === 200 && mode === 'full' && path === `/v1/artifacts/${HASH}`) {
      const data = JSON.parse(body.toString());
      data.about = ABOUT;
      body = Buffer.from(JSON.stringify(data));
    }
    res.writeHead(live.status, { 'content-type': live.headers.get('content-type') ?? 'application/json' });
    res.end(body);
  } catch (e) {
    res.writeHead(502, { 'content-type': 'text/plain' });
    res.end(String(e));
  }
}).listen(Number(port), () => console.log(`fake-about (${mode}): http://localhost:${port}`));
