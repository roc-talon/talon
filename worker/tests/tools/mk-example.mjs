// The W2 cases of slice 322a (docs/slices/322-example-and-module-docs.md): the keys `example` and `module_docs` of `package.toml` (rules K1 to K5, P1, F1, F2, S1).
//   node worker/tests/tools/mk-example.mjs     writes the case dirs `a322-*` of `ingest` (it removes and writes only those dirs)
// The helpers (the Case class, the bundles) are a copy of mk-package-meta.mjs of slice 320: that file writes its cases when it is imported, so it cannot be imported.
// The expected values come from the rules of the slice file, computed here with no Roc code. Never run the other generators for these cases.
import { mkdirSync, writeFileSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tar, zstd } from './mk-bundle.mjs';
import { rocHash } from './blake3.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const casesDir = join(here, '..', 'cases');
const mod = (name) => `${name} :: [].{\n\tx : U64\n\tx = 1\n}\n`;
const f = (path, data) => ({ path, data });
const mainRoc = f('main.roc', 'package [Zeta] {}\n');
const zeta = f('Zeta.roc', mod('Zeta'));
const B = (bytes) => ({ bytes, hash: rocHash(bytes), file: `${rocHash(bytes)}.tar.zst` });
// one package bundle: the members in the given order. `meta` are the members of the metadata (a package.toml and others), `at` is where they go: 'first', 'between', 'last'.
const bundle = (meta, at = 'last') => {
  const base = at === 'first' ? [...meta, mainRoc, zeta] : at === 'between' ? [mainRoc, ...meta, zeta] : [mainRoc, zeta, ...meta];
  return B(zstd(tar(base)));
};
const tomlOf = (data) => f('package.toml', data);

const NOW = 1767225630000;
const PUB = '2026-10-20T12:00:00Z';
const PUBMS = 1792497600000;
const OWNER = 'acme';
const REPO = 'joy';
const FULL = 'acme/joy';
const FORM = (prefix = '') => `github.com/acme/joy/releases/download/{v}/${prefix}`;
const dl = (tag, file) => `https://github.com/${FULL}/releases/download/${tag}/${file}`;
const repoJson = JSON.stringify({ id: 500, name: REPO, full_name: FULL, private: false, owner: { login: OWNER, id: 50, type: 'Organization' }, description: null, visibility: 'public', default_branch: 'main' });
const releaseJson = (tag, names, id = 9001) => JSON.stringify({ id, tag_name: tag, name: null, draft: false, prerelease: false, created_at: PUB, published_at: PUB, body: null, assets: names.map((name, i) => ({ id: i + 1, name, label: null, content_type: 'application/octet-stream', state: 'uploaded', size: 10, digest: null })) });
const gh = (u) => `GET ${u}`;
const api = (p) => `https://api.github.com/${p}`;
const encodeName = (s) => s.replace(/[%?:\\*<>|"]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase().padStart(2, '0')}`);

class Case {
  constructor(name, rules, notes) {
    this.name = name; this.rules = rules; this.notes = notes;
    this.files = new Map(); this.reqs = []; this.exp = []; this.calls = []; this.log = []; this.db = '';
    this.files.set(...this.put(api(`repos/${FULL}`), repoJson));
    this.files.set(...this.put(api('repositories/500'), repoJson));
  }
  put(url, body) {
    const u = new URL(url);
    return [[encodeName(u.host), ...u.pathname.split('/').filter(Boolean).map(encodeName)].join('/'), body];
  }
  add(url, body, meta) { const [k, v] = this.put(url, body); this.files.set(k, v); if (meta) this.files.set(`${k}.meta.json`, JSON.stringify(meta)); }
  // the release of a tag: the assets are the file names; each one has its bundle
  tag(tag, items) {
    this.add(api(`repos/${FULL}/releases/tags/${tag}`), releaseJson(tag, items.map((i) => i.file)));
    for (const i of items) this.add(dl(tag, i.file), i.b.bytes);
    this.add(`https://raw.githubusercontent.com/${FULL}/${tag}/.roc-version`, 'Not Found', { status: 404 });
  }
  // an ingest of the asset `i` of the tag, then the read of its artifact. `about` is the subset that the read must have (an object), or null for none (only the db tells it).
  ingest(tag, i, logIndex, about) {
    this.reqs.push({ method: 'POST', path: '/v1/releases', json: { url: dl(tag, i.file) }, now: NOW });
    this.exp.push({ status: 201, headers: { 'content-type': 'application/json', 'cache-control': 'no-store', location: `/v1/artifacts/${i.b.hash}` }, d1_session: 'first-primary', headers_set: ['talon-bookmark'], json: { release: { log_index: logIndex, provenance: ['ingest'], hash: i.b.hash, group: FORM(i.prefix ?? ''), version: tag.replace(/^v/, ''), tag, url: dl(tag, i.file), repo: FULL } } });
    this.calls.push('2');
    this.log.push(gh(api(`repos/${FULL}`)), gh(api(`repos/${FULL}/releases/tags/${tag}`)), gh(dl(tag, i.file)), gh(`https://raw.githubusercontent.com/${FULL}/${tag}/.roc-version`));
    this.reqs.push({ method: 'GET', path: `/v1/artifacts/${i.b.hash}`, now: NOW + 1000 });
    const json = { artifact: { hash: i.b.hash, kind: 'package', exposed: ['Zeta'], platform_hash: null, roc_pin: null, size: i.b.bytes.length, target_names: [], deps: [] }, releases: [{ log_index: logIndex, hash: i.b.hash, group: FORM(i.prefix ?? ''), tag }], repos: [{ name: FULL, state: 'active', successor: null }] };
    if (about) json.about = about;
    this.exp.push({ status: 200, json });
    this.calls.push('1');
  }
  write() {
    const dir = join(casesDir, 'ingest', this.name);
    rmSync(dir, { recursive: true, force: true });
    for (const [k, v] of this.files) {
      const base = k.replace(/(\.meta\.json)?$/, '');
      const isDir = [...this.files.keys()].some((o) => o.startsWith(`${base}/`));
      const name = isDir ? `${base}/%2F${k.slice(base.length)}` : k;
      mkdirSync(dirname(join(dir, 'github', name)), { recursive: true });
      writeFileSync(join(dir, 'github', name), v);
    }
    mkdirSync(join(dir, 'expect'), { recursive: true });
    writeFileSync(join(dir, 'rules'), `${this.rules}\n`);
    writeFileSync(join(dir, 'notes.txt'), `${this.notes}\n`);
    writeFileSync(join(dir, 'requests.jsonl'), this.reqs.map((r) => JSON.stringify(r)).join('\n') + '\n');
    writeFileSync(join(dir, 'expect', 'responses.jsonl'), this.exp.map((r) => JSON.stringify(r)).join('\n') + '\n');
    writeFileSync(join(dir, 'expect', 'd1-calls'), this.calls.join('\n') + '\n');
    writeFileSync(join(dir, 'expect', 'github.log'), this.log.join('\n') + '\n');
    writeFileSync(join(dir, 'expect', 'db.tsv'), this.db);
    console.log(`wrote ingest/${this.name}`);
  }
}

const RULES = 'R-MD1 R-MD3 R-MD5 R-MD7 R-PU38 R-AP2 R-RE29';
// The stored keys, by the text of the row (the artifact id is the 64-bit id of the hash).
const Q = '@ SELECT description, tags, license, docs, example, module_docs FROM artifact_about ORDER BY description, tags, example, license, module_docs\n';
const N = (v) => (v === null || v === undefined ? '\\N' : v.replace(/\\/g, '\\\\').replace(/\n/g, '\\n').replace(/\t/g, '\\t'));
const row = (r) => [r.description, JSON.stringify(r.tags), r.license, r.docs, r.example, r.module_docs].map((v, i) => (i === 1 ? v : N(v))).join('\t');
const F = '```';
const CLI_TEMPLATE = 'https://roc-lang.github.io/basic-cli/{version}/{module}/';
// The clean text of the example of FILE_A (rule X9: the two text lines are one paragraph, one blank line between the parts, no CR).
const EXAMPLE_A = `Read a line and print it:\n\n${F}roc\nmain! = |_args| {\n\tline = Stdin.line!()?\n\tStdout.line!(line)\n}\n${F}`;
const FILE_A = ['description = "Read and print"', 'tags = ["cli"]', "example = '''", 'Read a line', 'and print it:', '', `${F}roc`, 'main! = |_args| {', '\tline = Stdin.line!()?', '\tStdout.line!(line)', '}', F, "'''", `module_docs = "${CLI_TEMPLATE}"`, ''].join('\r\n');

// ---- K1, K2, K3, K4, P1, F1, F2: the keys are stored and served; a bad key is absent; no key, no row ----
{
  const c = new Case('a322-ingest-example', RULES + ' K1 K2 K3 K4 P1 F1 F2', 'Slice 322a K1 to K4, P1, F1, F2: 1.0.0 a file with description, tags, a multi-line example (CRLF) and the basic-cli template: the row has the clean example and the template, and the read has both in about. 1.0.1 only an example (a basic string with escapes): a row with the example only, tags []. 1.0.2 an example that is not closed, a template with http:// and a licence: the row has the licence only. 1.0.3 only a bad example and a bad template: no row, no about. 1.0.4 only a template with no {version}: a row. Each ingest is 201.');
  const none = { description: null, tags: [], license: null, docs: null };
  const items = [
    ['1.0.0', FILE_A, { description: 'Read and print', tags: ['cli'], license: null, docs: null, example: EXAMPLE_A, module_docs: CLI_TEMPLATE }],
    ['1.0.1', `example = "${F}roc\\n\\tx = 1\\n${F}"\n`, { ...none, example: `${F}roc\n\tx = 1\n${F}`, module_docs: null }],
    ['1.0.2', `example = "${F}roc\\nx"\nmodule_docs = "http://a.org/{module}/"\nlicense = "MIT"\n`, { ...none, license: 'MIT', example: null, module_docs: null }],
    ['1.0.3', `example = 5\nmodule_docs = "https://a.org/docs/"\n`, null],
    ['1.0.4', 'module_docs = "https://karakatiza666.github.io/roc-reify-squealbee/squealbee/{module}/"\n', { ...none, example: null, module_docs: 'https://karakatiza666.github.io/roc-reify-squealbee/squealbee/{module}/' }],
  ];
  const rows = [];
  items.forEach(([tag, text, want], n) => {
    const b = bundle([tomlOf(text)]);
    const i = { file: b.file, b };
    c.tag(tag, [i]);
    // the subset of the read: an absent key of slice 322 is left out (F2), so the subset has only the present ones
    let about = null;
    if (want) {
      about = { description: want.description, docs: want.docs, license: want.license, tags: want.tags };
      if (want.example !== null) about.example = want.example;
      if (want.module_docs !== null) about.module_docs = want.module_docs;
      rows.push(want);
    }
    c.ingest(tag, i, n + 1, about);
  });
  const key = (r) => [r.description ?? '', JSON.stringify(r.tags), r.example ?? '', r.license ?? '', r.module_docs ?? ''];
  rows.sort((a, b) => { const x = key(a), y = key(b); for (let k = 0; k < 5; k++) { if (x[k] < y[k]) return -1; if (x[k] > y[k]) return 1; } return 0; });
  c.db = Q + rows.map(row).join('\n') + '\n';
  c.write();
}

// ---- X8 in the Worker: the clean text at most 4096 bytes, at most 8 blocks ----
{
  const c = new Case('a322-ingest-example-limits', RULES + ' K3 X8', 'Slice 322a X8: 1.0.0 an example whose clean text has 4096 bytes is stored; 1.0.1 4097 bytes: absent (the description stays); 1.0.2 8 code blocks are stored; 1.0.3 9 blocks: absent. Each ingest is 201.');
  const long = (n) => `${F}roc\n${'a'.repeat(n)}\n${F}`;
  const blocks = (n) => Array(n).fill(`${F}roc\nx\n${F}`).join('\n\n');
  const lit = (t) => `example = '''\n${t}\n'''\n`;
  const items = [
    ['1.0.0', `description = "d0"\n${lit(long(4085))}`, long(4085)],
    ['1.0.1', `description = "d1"\n${lit(long(4086))}`, null],
    ['1.0.2', `description = "d2"\n${lit(blocks(8))}`, blocks(8)],
    ['1.0.3', `description = "d3"\n${lit(blocks(9))}`, null],
  ];
  const rows = [];
  items.forEach(([tag, text, ex], n) => {
    const b = bundle([tomlOf(text)]);
    const i = { file: b.file, b };
    c.tag(tag, [i]);
    const d = `d${n}`;
    const about = { description: d, docs: null, license: null, tags: [] };
    if (ex !== null) about.example = ex;
    c.ingest(tag, i, n + 1, about);
    rows.push({ description: d, tags: [], license: null, docs: null, example: ex, module_docs: null });
  });
  c.db = Q + rows.map(row).join('\n') + '\n';
  c.write();
}
