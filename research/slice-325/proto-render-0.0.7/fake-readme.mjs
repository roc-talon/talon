// fake-readme.mjs <port>: GET /<owner>/<repo>/<tag>/README.md gives the text that `texts` has for "owner/repo", else 404.
import { createServer } from 'node:http';
import { readFileSync } from 'node:fs';
const fx = (f) => readFileSync(new URL(`fixtures/${f}`, import.meta.url), 'utf8');
export const texts = {
  'lukewilliamboswell/roc-parser': fx('full.md'),
  'roc-lang/basic-cli': fx('hostile.md'),
  'lukewilliamboswell/roc-fuzz': '_a_ '.repeat(1000),             // 2,000 marks in one paragraph
  'lukewilliamboswell/plume': '['.repeat(2000),
  'lukewilliamboswell/roc-graph-layout': '# a\n'.repeat(2000),     // 2,000 block marks, all one heading
  'lukewilliamboswell/roc-ray': ('[a](b) '.repeat(285) + '\n\n').repeat(10), // 8,600 marks in 10 paragraphs
  'roc-lang/basic-webserver': '['.repeat(128000),                  // over each guard: what the parser does with it
  'roc-lang/unicode': '[a](b) '.repeat(4300),                      // over each guard: 30 KB
};
if (process.argv[1] === new URL(import.meta.url).pathname) createServer((req, res) => {
  const t = texts[req.url.split('/').slice(1, 3).join('/')];
  console.log(req.method, req.url, t === undefined ? 404 : 200);
  res.writeHead(t === undefined ? 404 : 200, { 'content-type': 'text/plain' }).end(t ?? 'no');
}).listen(Number(process.argv[2]), '127.0.0.1');
