// The W2 cases of slice 320 (docs/slices/320-package-toml.md): `package.toml` in the release archive (Registry R-MD1 to R-MD3, R-MD5, R-MD7, R-PU38).
//   node worker/tests/tools/mk-package-meta.mjs     writes the case dirs `a320-*` of `ingest` (it removes and writes only those dirs)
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

// ---- P3, P11: the file before main.roc, between the files, after main.roc: the same fields ----
{
  const c = new Case('a320-ingest-meta-order', RULES + ' P1 P3 P12 P14 P15', 'Slice 320 P3, P12: a package with package.toml before main.roc (tag 1.0.0), between main.roc and Zeta.roc (1.0.1) and after them (1.0.2). Each ingest is 201, and the read of the artifact has the member about with the 4 fields. The table artifact_about has one row for each artifact. No repo_about row (only the reconcile writes it, R-MD7).');
  const t = (d) => `description = "${d}"\ntags = ["sql"]\nlicense = "UPL-1.0"\ndocs = "https://a.org/x"\n`;
  const w = (d) => wireAbout(d, ['sql'], 'UPL-1.0', 'https://a.org/x');
  const items = [['1.0.0', 'first', 'before main'], ['1.0.1', 'between', 'between'], ['1.0.2', 'last', 'after main']].map(([tag, at, d]) => ({ tag, d, b: bundle([tomlOf(t(d))], at) }));
  items.forEach((i, n) => { i.file = i.b.file; c.tag(i.tag, [i]); c.ingest(i.tag, i, n + 1, w(i.d)); });
  c.db = ABOUT_Q + ['after main', 'before main', 'between'].map((d) => row(d, '["sql"]', 'UPL-1.0', 'https://a.org/x')).join('\n') + '\n' + NO_REPO_ABOUT;
  c.write();
}

// ---- P1, P12: 3 packages of one repository (2 prefixes with a file, 1 with none): each has its own fields ----
{
  const c = new Case('a320-ingest-two-packages', RULES + ' P1 P12 P14', 'Slice 320 P1, P12 (R-MD3): one release, 3 packages (the file prefixes sql-, cli- and web-). sql- and cli- have their own package.toml (the real texts of squealbee), web- has none. Each artifact has its own about (or none). The read of web- has no about, and no row is stored.');
  const sql = { prefix: 'sql-', b: bundle([tomlOf(CORE)]) };
  const cli = { prefix: 'cli-', b: bundle([tomlOf(CLI)], 'first') };
  const web = { prefix: 'web-', b: bundle([]) };
  for (const i of [sql, cli, web]) i.file = `${i.prefix}${i.b.file}`;
  c.tag('1.0.0', [sql, cli, web]);
  c.ingest('1.0.0', sql, 1, CORE_W);
  c.ingest('1.0.0', cli, 2, CLI_W);
  c.ingest('1.0.0', web, 3, null);
  const rows = [row(CORE_W.description, JSON.stringify(CORE_W.tags), 'UPL-1.0', CORE_W.docs), row(CLI_W.description, JSON.stringify(CLI_W.tags), 'UPL-1.0', CLI_W.docs)].sort((a, b) => (a.split('\t')[0] < b.split('\t')[0] ? -1 : 1));
  c.db = ABOUT_Q + rows.join('\n') + '\n' + NO_REPO_ABOUT;
  c.write();
}

// ---- P11, R-MD5: a fault of the file never refuses a release: no row, no about ----
{
  const c = new Case('a320-ingest-file-faults', RULES + ' P2 P3 P4 P11 P16', 'Slice 320 P2, P4, P11, P16 (R-MD5): the release is 201 and the artifact has no about (no row) for each of: bytes that are not UTF-8, text that is not TOML, a file of 16385 bytes, a hostile file (9000 open brackets), a file in a sub folder (sub/package.toml), a file with another letter case (Package.toml), a valid file with only unknown keys. The table artifact_about stays empty.');
  const over = `description = "ok"\n#${'c'.repeat(16385 - 'description = "ok"\n#'.length)}`;
  const cases = [
    ['1.0.0', [tomlOf(Buffer.concat([Buffer.from('description = "a'), Buffer.from([0xff]), Buffer.from('b"\n')]))]],
    ['1.0.1', [tomlOf('description = = =\nlicense = "MIT"\n')]],
    ['1.0.2', [tomlOf(over)]],
    ['1.0.3', [tomlOf(`x = ${'['.repeat(9000)}\ndescription = "a"\n`)]],
    ['1.0.4', [f('sub/package.toml', CORE)]],
    ['1.0.5', [f('Package.toml', CORE)]],
    ['1.0.6', [tomlOf('author = "me"\nversion = 3\nicon = "icon.svg"\n[extra]\ndescription = "a"\n')]],
  ];
  cases.forEach(([tag, meta], n) => { const b = bundle(meta); const i = { file: b.file, b }; c.tag(tag, [i]); c.ingest(tag, i, n + 1, null); });
  c.db = ABOUT_Q + NO_REPO_ABOUT;
  c.write();
}

// ---- P5 to P9, R-MD5: a bad value makes that one field absent; a bad tag, that one tag ----
{
  const c = new Case('a320-ingest-field-faults', RULES + ' P5 P6 P7 P8 P9 P10 P11 P14', 'Slice 320 P5 to P10 (R-MD5): a bad value gives that one field absent, and the row has the other fields. 1.0.0: description of 201 code points. 1.0.1: tags with bad items (a number, -x, A_B, a name that is too long, roc, a double) and the good tags in the order of the file. 1.0.2: wrong types (tags is text, license is a number, docs is a list), description stays. 1.0.3: license of 101 bytes and docs with http://, tags stay. 1.0.4: unknown keys and icon are ignored. 1.0.5: a file of exactly 16384 bytes is read. Each ingest is 201.');
  const L = (n) => 'L'.repeat(n);
  const cases = [
    ['1.0.0', `description = "${'a'.repeat(201)}"\ntags = ["sql"]\nlicense = "MIT"\ndocs = "https://a.org"\n`, wireAbout(null, ['sql'], 'MIT', 'https://a.org')],
    ['1.0.1', `description = "d1"\ntags = ["sql", 1, "-x", "A_B", "${'t'.repeat(31)}", "roc", "sql", "ok-2", true, "last"]\n`, wireAbout('d1', ['sql', 'ok-2', 'last'], null, null)],
    ['1.0.2', 'description = "d2"\ntags = "sql"\nlicense = 5\ndocs = ["https://a.org"]\n', wireAbout('d2', [], null, null)],
    ['1.0.3', `description = "d3"\ntags = ["a", "b"]\nlicense = "${L(101)}"\ndocs = "http://a.org"\n`, wireAbout('d3', ['a', 'b'], null, null)],
    ['1.0.4', 'description = "d4"\nauthor = "me"\nicon = "icon.svg"\n[extra]\nlicense = "GPL"\n', wireAbout('d4', [], null, null)],
    ['1.0.5', `description = "d5"\n#${'c'.repeat(16384 - 'description = "d5"\n#'.length)}`, wireAbout('d5', [], null, null)],
  ];
  const rows = [];
  cases.forEach(([tag, text, w], n) => {
    const b = bundle([tomlOf(text)]);
    const i = { file: b.file, b };
    c.tag(tag, [i]);
    // the subset of the read: an absent field is null, no tag is []
    c.ingest(tag, i, n + 1, w);
    rows.push([w.description, JSON.stringify(w.tags), w.license, w.docs]);
  });
  rows.sort((a, b) => ((a[0] ?? '') < (b[0] ?? '') ? -1 : (a[0] ?? '') > (b[0] ?? '') ? 1 : 0));
  c.db = ABOUT_Q + rows.map(([d, t, l, o]) => row(d, t, l, o)).join('\n') + '\n' + NO_REPO_ABOUT;
  c.write();
}
