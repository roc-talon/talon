// A fake `raw.githubusercontent.com` for the checks of slice 325 (the README of a package): node fake-readme.mjs [port]
// `GET /<owner>/<repo>/<tag>/README.md` gives the text of `READMES` for "owner/repo" (any tag), or its status or delay. Any other path: 404.
// `{ fail: n, text }`: the first n requests of the path give 500, the later ones the text. So start this server again for each run of `readme_later`.
// `GET /__log` gives the paths of all the requests until now (JSON), for the check of the cache (E10).
// The texts are written for these checks. No text is from a real package, and no check loads an image of them.
// Use: APPS=1 node tests/e2e/fake-registry.mjs 8801      (the prefixed package of E8 and the tags of E2)
//      node tests/e2e/fake-readme.mjs 8805
//      wrangler dev --local --test-scheduled --port 8799 --persist-to <a new directory> --var REGISTRY_URL:http://localhost:8801 --var README_BASE:http://127.0.0.1:8805
//      then the cron until `left: 0` (see fake-registry.mjs), and: FAKE_REGISTRY=1 FAKE_APPS=1 FAKE_README=http://127.0.0.1:8805 node tests/e2e/e2e.mjs http://localhost:8799 readme
// The site keeps a README for 24 h, so E10 needs a new `--persist-to` directory for each run.
import { createServer } from 'node:http';

export const CODE = 'main! = |_args| {\n\techo!("<b>&amp;</b> \\"quoted\\"")\n}';

const FULL = `# Sample platform

A paragraph with *em*, **strong *and em***, \`code <b>\` and
a soft break. Bare: https://example.com/a_(b).

## Install

- one
- two
  - two a
    - level three
      - level four

3. starts at 3
4. next

| Name | Right |
|:-----|------:|
| \`a\\|b\` | [link](docs/a.md#x) |
| short |

\`\`\`roc
${CODE}
\`\`\`

## Install

Go [up](../../../x.md), [to the part](#install), [root](/LICENSE).

> A quote
>
> - with a list

- text in a tight item
  <div>raw text in the same item</div>

---

<h2>HTML title</h2>

Inline <b>bold <i>both</i></b>, <a href="docs/x.md">html link https://in.example</a>, a&#13;b.
`;

const IMAGES = `# Images

![relative](./img/a%20b.png) ![other host](https://img.example/b.svg?a=1&b=2) ![plain](http://img.example/c.png)

<p align="center">
  <img src="logo.png" width="200" alt="Logo">
  <img src="small.png" height="40" alt="Small">
</p>

[![badge](https://img.example/badge.svg)](https://ci.example/)
`;

const HOSTILE = `# <script>alert(1)</script>

<script>alert(2)</script>

[a](javascript:alert(3)) [b](JaVaScRiPt:alert(4)) [c](&#106;avascript:alert(5)) [d](java&#9;script:alert(6)) [e](data:text/html,<script>alert(7)</script>) [f](vbscript:x) [g](//evil.example/x) [h](\\\\\\\\evil.example) [i](https:evil)

<img src=x onerror=alert(8)> <a href="javascript:alert(9)" onclick="alert(10)">html</a> <a href=" javascript:alert(11)">sp</a> <a href="javascript&colon;alert(12)">colon</a>

![x" onerror="alert(13)](https://i.example/a.png" onerror="alert(14))
![q](<https://i.example/a.png"onerror="alert(15)>) ![d](data:image/svg+xml,<svg onload=alert(1)>)

<iframe srcdoc="<script>alert(16)</script>"></iframe>

<style>body{display:none}</style>

<svg><script>alert(17)</script><a xlink:href="javascript:alert(18)">s</a></svg>

\`\`\`" onclick="alert(19)
</code></pre><script>alert(20)</script>
\`\`\`

| <img src=x onerror=alert(21)> | "><script>alert(22)</script> |
|---|---|
| [j](javascript:alert(23)) | <https://ok.example/"onmouseover="alert(24)> |

## " onmouseover="alert(25)

<a href="https://ok.example"><b>open [in](https://two.example) <a href="https://three.example">nest</a>

cr&#13;lf nul&#0; <b><b><b><b>deep</b></b> x

</main></div></script><!-- --><plaintext>
`;

// S-93, 4.3: the largest `a!!!...` that the guard lets through (49,990,561 units of work), and one byte more is too much.
export const AT_LIMIT = `a${'!'.repeat(3149)}`;
// It passes no guard: the parser is recursive, and the stack of the Worker ends. In a test build with no guard it kills its request (E13).
const DEEP = `${'>'.repeat(6000)}a\n`;

// Slice 342: the README of the section `readme_later`. Each of these packages is cold one time in a run, and no other section opens them.
const LATER = '# Later\n\nThe later text.\n';
const slow = (ms) => ({ ms, text: LATER });
const FILLER = 'Some words of a README before and after the part that a link names.\n\n'.repeat(30);

// "owner/repo" in lower case: a text, or { status }, or { ms, text }, or { fail, text }.
export const READMES = {
  'roc-lang/basic-cli': FULL,
  'niclas-ahden/roc-pg': `# Long\n\n${`${'Some words of a long text. '.repeat(40)}\n\n`.repeat(70)}`,
  'niclas-ahden/roc-url': `${AT_LIMIT}!`,
  'niclas-ahden/roc-xml': 'x'.repeat(131_073),
  'niclas-ahden/roc-xlsx': AT_LIMIT,
  'niclas-ahden/roc-md5': DEEP,
  'niclas-ahden/roc-crc32': `${'|'.repeat(4000)}\n${'|-'.repeat(3999)}|\n${'a\n'.repeat(4000)}`,
  // The test build of E13 (test-build.mjs) waits this time between the marker and the parse.
  'niclas-ahden/roc-hmac': '# Slow\n\nwait 4000 ms\n',
  'niclas-ahden/roc-prng': '# Slow\n\nwait 400 ms\n',
  'niclas-ahden/roc-zip': { status: 500 },
  'niclas-ahden/roc-vcr': { ms: 6000, text: '# Late\n' },
  // The 2 texts with images of other hosts are for packages that only the fake registry has, so no other section opens them.
  'fake-owner/fake-solo': HOSTILE,
  'fake-owner/fake-yanked': IMAGES,
  'fake-owner/fake-joy': '# Joy\n\nThe text of the repository.\n',
  'hasnep/roc-ascii': slow(3000),
  'kili-ilo/roc-random': slow(3000),
  'imclerran/roc-isodate': slow(3000),
  'niclas-ahden/roc-deflate': slow(3000),
  'lukewilliamboswell/weaver': slow(3000),
  'lukewilliamboswell/roc-ansi': { fail: 1, text: LATER },
  'lukewilliamboswell/roc-pdf': slow(4000),
  'lukewilliamboswell/plume': { ms: 4000, text: `# Later\n\n${FILLER}## Install\n\nInstall text.\n\n${FILLER}` },
};

if (process.argv[1] === new URL(import.meta.url).pathname) {
  const port = Number(process.argv[2] ?? '8805');
  const log = [];
  createServer((req, res) => {
    const path = decodeURIComponent(req.url);
    if (path === '/__log') { res.writeHead(200, { 'content-type': 'application/json' }); return res.end(JSON.stringify(log)); }
    log.push(path);
    const at = path.endsWith('/README.md') ? READMES[path.split('/').slice(1, 3).join('/').toLowerCase()] : undefined;
    const failing = at?.fail !== undefined && log.filter((u) => u === path).length <= at.fail;
    const { status = at === undefined ? 404 : failing ? 500 : 200, ms = 0, text = typeof at === 'string' ? at : `${status}` } = typeof at === 'object' ? at : {};
    setTimeout(() => { res.writeHead(status, { 'content-type': 'text/plain; charset=utf-8' }); res.end(failing ? `${status}` : text); }, ms);
  }).listen(port, '127.0.0.1', () => console.log(`fake readme on ${port}`));
}
