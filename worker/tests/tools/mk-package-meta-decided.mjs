// The W2 cases of the decisions Q-320-6 and Q-320-7 of slice 320 (Design Q728, docs/slices/320-package-toml.md section 8). Same helpers as mk-package-meta.mjs (a copy: that file runs on import): `package.toml` in the release archive (Registry R-MD1 to R-MD3, R-MD5, R-MD7, R-PU38).
//   node worker/tests/tools/mk-package-meta-decided.mjs   writes the case dirs `a320d-*` of `ingest` (it removes and writes only those dirs)
// The expected values come from the rules P1 to P16 of the slice file, computed here with no Roc code. The bundles are made here (tar and zstd of mk-bundle.mjs, the BLAKE3 of blake3.mjs).
// The texts of the real files are those of roc-reify-squealbee (src/package.toml and adapters/*/package.toml, copied 2026-12-20).
// Never run mk-path-entries.mjs, mk-bundle.mjs or the other older generators for these cases: they write other dirs.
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
  // statements that run on the DB between two requests (no line in responses and d1-calls)
  sql(stmts) { this.reqs.push({ sql: stmts }); }
  // a release that is refused: 422 not-a-candidate, one D1 call, no .roc-version read
  refuse(tag, i, detail) {
    this.reqs.push({ method: 'POST', path: '/v1/releases', json: { url: dl(tag, i.file) }, now: NOW });
    this.exp.push({ status: 422, problem: { type: '/errors/not-a-candidate', detail } });
    this.calls.push('1');
    this.log.push(gh(api(`repos/${FULL}`)), gh(api(`repos/${FULL}/releases/tags/${tag}`)), gh(dl(tag, i.file)));
  }
  // like ingest, for a second label of a hash that is in the index already: the D1 calls are not checked
  ingestAgain(tag, i, logIndex, about, firstTag) {
    this.ingest(tag, i, logIndex, about);
    this.calls[this.calls.length - 2] = '-';
    const last = this.exp[this.exp.length - 1].json;
    last.releases = [{ log_index: 1, hash: i.b.hash, group: FORM(''), tag: firstTag }, ...last.releases];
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

const RULES = 'R-MD1 R-MD2 R-MD3 R-MD5 R-MD7 R-PU38 R-AP2 R-AP9 R-AP41 R-AP68 R-RE19';
// The query of the stored fields. The artifact id is the 64-bit id of the hash, so the rows are shown by their text, in the order of the description.
const ABOUT_Q = '@ SELECT description, tags, license, docs FROM artifact_about ORDER BY description, tags\n';
const NO_REPO_ABOUT = '@ SELECT count(*) FROM repo_about\n0\n';
const row = (d, t, l, o) => [d ?? '\\N', t, l ?? '\\N', o ?? '\\N'].join('\t');
const wireAbout = (d, t, l, o) => ({ description: d, tags: t, license: l, docs: o });

// the real files of squealbee
const CORE = 'description = "Typed SQL query builder and migrations for PostgreSQL, SQLite, DuckDB, MySQL and SQL Server, written as plain Roc lambdas. Needs the reify fork of Roc"\ntags = ["sql", "query-builder", "postgresql", "sqlite", "duckdb", "mysql", "sql-server", "migrations"]\nlicense = "UPL-1.0"\ndocs = "https://karakatiza666.github.io/roc-reify-squealbee/"\n';
const CORE_W = wireAbout('Typed SQL query builder and migrations for PostgreSQL, SQLite, DuckDB, MySQL and SQL Server, written as plain Roc lambdas. Needs the reify fork of Roc', ['sql', 'query-builder', 'postgresql', 'sqlite', 'duckdb', 'mysql', 'sql-server', 'migrations'], 'UPL-1.0', 'https://karakatiza666.github.io/roc-reify-squealbee/');
const CLI = 'description = "Runs squealbee queries in basic-cli apps: PostgreSQL and SQLite drivers, and a database migration tool. Needs the reify fork of Roc"\ntags = ["squealbee", "basic-cli", "database-driver", "postgresql", "sqlite", "migrations"]\nlicense = "UPL-1.0"\ndocs = "https://karakatiza666.github.io/roc-reify-squealbee/"\n';
const CLI_W = wireAbout('Runs squealbee queries in basic-cli apps: PostgreSQL and SQLite drivers, and a database migration tool. Needs the reify fork of Roc', ['squealbee', 'basic-cli', 'database-driver', 'postgresql', 'sqlite', 'migrations'], 'UPL-1.0', 'https://karakatiza666.github.io/roc-reify-squealbee/');


// ---- Q-320-6 (Design Q728 (6)): a new ingest of an old hash writes the row ----
{
  const c = new Case('a320d-ingest-old-hash-gets-row', RULES + ' P1 P12 P14', 'Slice 320 Q-320-6: the artifact is in the index with no artifact_about row (the first ingest, then the row is deleted, as a release of before the slice). A new ingest of the same file under another tag (1.0.1, a new label of the same hash) is 201, and the row is written: the read of the artifact has about, and the table has one row. No backfill runs by itself: the row comes with the ingest only.');
  const b = bundle([tomlOf(CORE)]);
  const i = { file: b.file, b };
  c.tag('1.0.0', [i]);
  c.tag('1.0.1', [i]);
  c.ingest('1.0.0', i, 1, CORE_W);
  c.sql(['DELETE FROM artifact_about']);
  c.ingestAgain('1.0.1', i, 2, CORE_W, '1.0.0');
  c.db = ABOUT_Q + row(CORE_W.description, JSON.stringify(CORE_W.tags), 'UPL-1.0', CORE_W.docs) + '\n' + NO_REPO_ABOUT;
  c.write();
}

// ---- Q-320-7 (Design Q728 (7)): package.toml and PACKAGE.TOML in one archive: refused by R-PU38 row 17, in each order ----
{
  const c = new Case('a320d-ingest-both-letter-cases', RULES.replace('R-MD7', 'R-MD7 R-PU38') + ' P2 P11', 'Slice 320 Q-320-7: an archive with package.toml and PACKAGE.TOML is refused (R-PU38 row 17: the 2 paths have one key, because roc unbundle writes one file over the other on macOS and Windows). 422 not-a-candidate, the detail names the later path, in each order. No artifact_about row. One name in another letter case alone is no fault (a320-ingest-file-faults).');
  const a = bundle([tomlOf(CORE), f('PACKAGE.TOML', CLI)]);
  const z = bundle([f('PACKAGE.TOML', CLI), tomlOf(CORE)]);
  const ia = { file: a.file, b: a };
  const iz = { file: z.file, b: z };
  c.tag('1.0.0', [ia]);
  c.tag('1.0.1', [iz]);
  c.refuse('1.0.0', ia, 'the archive has the path PACKAGE.TOML two times');
  c.refuse('1.0.1', iz, 'the archive has the path package.toml two times');
  c.db = ABOUT_Q + NO_REPO_ABOUT;
  c.write();
}
