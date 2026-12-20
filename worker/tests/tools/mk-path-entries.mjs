// The W2 cases of slice 314a (docs/slices/314a-path-entries.md): a path entry in the header of main.roc (Registry R-PU38 row 14, Design Q723).
//   node worker/tests/tools/mk-path-entries.mjs     writes the case dirs `p314-*` of archive, ingest, publish and webhook (it removes and writes only those dirs)
// The expected values come from the slice rules (P1 to P13), computed here with no Roc code. The bundles are made here (tar and zstd of mk-bundle.mjs, the BLAKE3 of blake3.mjs).
// The shapes are small synthetic copies of joy 0.35.0 (the app), kai `machine` and kai `std` 0.0.13. No third-party bundle is kept.
// Never run mk-bundle.mjs, mk-app-beside.mjs or the other older generators for these cases: they write other dirs.
import { mkdirSync, writeFileSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tar, zstd } from './mk-bundle.mjs';
import { rocHash } from './blake3.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const casesDir = join(here, '..', 'cases');
const SEMVER = 'https://github.com/Karakatiza666/roc-semver/releases/download/0.2.0/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst';
const SEMVER_021 = 'https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst';
const JSON_URL = 'https://github.com/t/json/releases/download/v0.25.1/7Hc1J9u5WrD1NGTHxmFr6t3CQ4F9VXPUCyRcZ1HGnFno.tar.zst';
const PLAT_URL = 'https://github.com/t/plat/releases/download/1.2.3/3wQ1i3oJpeXzvm6Sdb7KsQRrxmGiz2Rn4WpTnZcbXtfe.tar.zst';
const mod = (name) => `${name} :: [].{\n\tx : U64\n\tx = 1\n}\n`;

// ---- the headers ----
const ent = (alias, value) => `\t${alias}: "${value}",\n`;
const platEnt = (alias, value) => `\t${alias}: platform "${value}",\n`;
const pkgH = (entries) => `package [Zeta] {\n${entries.join('')}}\n`;
const bare = (name) => `package [${name}] {}\n`;
const f = (path, data) => ({ path, data });
const d = (path) => ({ path, type: '5' });
const utilEntry = ent('util', 'util/main.roc');
const utilMain = f('util/main.roc', bare('Util'));
const mainRoc = (entries) => f('main.roc', pkgH(entries));
const zeta = f('Zeta.roc', mod('Zeta'));
// one package bundle: main.roc, Zeta.roc, then the other members (the order of the archive is the order of the list)
const pkg = (entries, others = []) => zstd(tar([mainRoc(entries), zeta, ...others]));
const pe = (holder, alias, value, why) => `${holder} has a path entry ${alias} (${value}): ${why}`;
const hidden = (holder, alias, url) => `${holder} has a header entry ${alias} with the URL ${url} that main.roc does not have: a path entry must hide no URL`;

const B = (bytes) => ({ bytes, hash: rocHash(bytes), file: `${rocHash(bytes)}.tar.zst` });
const wire = (b, kind, exposed, platformHash, deps, targets = []) => ({ hash: b.hash, kind, exposed, platform_hash: platformHash, roc_pin: null, size: b.bytes.length, deps, target_names: targets });
const SEMVER_DEP = { alias: 'semver', hash: 'BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i', group: 'github.com/Karakatiza666/roc-semver/releases/download/{v}/', series: '0.2', version: '0.2.0', url: SEMVER, is_platform: false };
const JSON_DEP = { alias: 'json', hash: '7Hc1J9u5WrD1NGTHxmFr6t3CQ4F9VXPUCyRcZ1HGnFno', group: 'github.com/t/json/releases/download/v{v}/', series: '0.25', version: '0.25.1', url: JSON_URL, is_platform: false };
const PF_DEP = { alias: 'pf', hash: '3wQ1i3oJpeXzvm6Sdb7KsQRrxmGiz2Rn4WpTnZcbXtfe', group: 'github.com/t/plat/releases/download/{v}/', series: '1', version: '1.2.3', url: PLAT_URL, is_platform: true };
const PLAT_HASH = '3wQ1i3oJpeXzvm6Sdb7KsQRrxmGiz2Rn4WpTnZcbXtfe';

const NOW = 1767225630000;
const PUB = '2026-10-20T12:00:00Z';
const OWNER = 'acme';
const REPO = 'joy';
const FULL = 'acme/joy';
const FORM = (prefix = '') => `github.com/acme/joy/releases/download/{v}/${prefix}`;
const dl = (tag, file) => `https://github.com/${FULL}/releases/download/${tag}/${file}`;
const repoJson = JSON.stringify({ id: 500, name: REPO, full_name: FULL, private: false, owner: { login: OWNER, id: 50, type: 'Organization' }, description: null, visibility: 'public', default_branch: 'main' });
const releaseJson = (tag, names, id = 9001) => JSON.stringify({ id, tag_name: tag, name: null, draft: false, prerelease: false, created_at: PUB, published_at: PUB, body: null, assets: names.map((name, i) => ({ id: i + 1, name, label: null, content_type: 'application/octet-stream', state: 'uploaded', size: 10, digest: null })) });
const gh = (u) => `GET ${u}`;
const api = (p) => `https://api.github.com/${p}`;

class Case {
  constructor(area, name, rules, notes) {
    this.area = area; this.name = name; this.rules = rules; this.notes = notes;
    this.files = new Map(); this.reqs = []; this.exp = []; this.calls = []; this.log = []; this.db = ''; this.settings = null; this.extra = []; this.logs = [];
  }
  put(url, body, meta, nth) {
    const u = new URL(url);
    const enc = (s) => s.replace(/[%?:\\*<>|"]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase().padStart(2, '0')}`);
    const p = [enc(u.host), ...u.pathname.split('/').filter(Boolean).map(enc)].join('/') + (u.search ? enc(u.search) : '');
    const q = nth ? `${p}.${nth}` : p;
    this.files.set(q, body);
    if (meta) this.files.set(`${q}.meta.json`, JSON.stringify(meta));
  }
  repo() { this.put(api(`repos/${FULL}`), repoJson); this.put(api('repositories/500'), repoJson); }
  release(tag, names, id = 9001) { this.put(api(`repos/${FULL}/releases/tags/${tag}`), releaseJson(tag, names, id)); }
  releaseById(tag, names, id = 9001) { this.put(api(`repos/${FULL}/releases/${id}`), releaseJson(tag, names, id)); }
  bundle(tag, b) { this.put(dl(tag, b.file), b.bytes); }
  badBundle(tag, file, meta) { this.put(dl(tag, file), Buffer.from('x'), meta); }
  tooLarge(tag, file) { this.put(dl(tag, file), ''); this.put(`${dl(tag, file)}.gen.json`, JSON.stringify({ kind: 'zeros', bytes: 100000001, content_length: 100000001 })); }
  noRocVersion(tag) { this.put(`https://raw.githubusercontent.com/${FULL}/${tag}/.roc-version`, 'Not Found', { status: 404 }); }
  post(url, exp, calls, extra = {}) { this.reqs.push({ method: 'POST', path: '/v1/releases', json: { url }, now: NOW, ...extra }); this.exp.push(exp); this.calls.push(calls); }
  line(req, exp) { this.reqs.push(req); if (exp) { this.exp.push(exp); this.calls.push('-'); } }
  write() {
    const dir = join(casesDir, this.area, this.name);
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
    if (this.calls.length) writeFileSync(join(dir, 'expect', 'd1-calls'), this.calls.join('\n') + '\n');
    writeFileSync(join(dir, 'expect', 'github.log'), this.log.join('\n') + (this.log.length ? '\n' : ''));
    if (this.db) writeFileSync(join(dir, 'expect', 'db.tsv'), this.db);
    if (this.logs.length) writeFileSync(join(dir, 'expect', 'logs.jsonl'), this.logs.map((l) => JSON.stringify(l)).join('\n') + '\n');
    if (this.settings) writeFileSync(join(dir, 'settings.json'), this.settings);
    for (const [name, content] of this.extra) { mkdirSync(dirname(join(dir, name)), { recursive: true }); writeFileSync(join(dir, name), content); }
    console.log(`wrote ${this.area}/${this.name}`);
  }
}

const ok201 = (b, prefix = '', tag = '1.0.0') => ({ status: 201, headers: { 'content-type': 'application/json', 'cache-control': 'no-store', location: `/v1/artifacts/${b.hash}` }, d1_session: 'first-primary', headers_set: ['talon-bookmark'], json: { release: { log_index: 1, hash: b.hash, group: FORM(prefix), version: tag.replace(/^v/, ''), tag, url: dl(tag, `${prefix}${b.file}`), repo: FULL } } });
const nac = (detail) => ({ status: 422, problem: detail ? { type: '/errors/not-a-candidate', detail } : { type: '/errors/not-a-candidate' } });
const manyText = (tag, prefix, n) => `the release ${tag} has ${n} package assets ${prefix}<hash>.tar.zst, not 1`;
const appBeside = (tag, mine, other) => `the release ${tag} has the app ${mine} beside the package ${other}: only the package is a candidate. To publish the app as its own package, give its file a prefix that is its command name, for example mytool-<hash>.tar.zst`;
const logQuery = '@ SELECT idx, grp, version, hash FROM log ORDER BY idx\n';
const logRows = (rows) => logQuery + rows.map((r) => r.join('\t')).join('\n') + (rows.length ? '\n' : '');
const rowsQuery = '@ SELECT log_index, tag, withdrawn FROM releases ORDER BY log_index\n';
const N = '\\N';

// the reads of an ingest of `url` of the release with `assets`: repo, release, the URL asset, the other, .roc-version
const ingestLog = (c, tag, urlFile, otherFile, withRoc = true) => {
  c.log.push(gh(api(`repos/${FULL}`)), gh(api(`repos/${FULL}/releases/tags/${tag}`)), gh(dl(tag, urlFile)));
  if (otherFile) c.log.push(gh(dl(tag, otherFile)));
  if (withRoc) c.log.push(gh(`https://raw.githubusercontent.com/${FULL}/${tag}/.roc-version`));
};


const T = '1.0.0';
const RULES = 'R-PU38 R-RE19 R-H7 R-AP21';

// ---- the bundles of the shapes ----
const joyHeader = `app [main!] {\n${ent('http', JSON_URL)}${ent('joy_runtime', 'runtime/main.roc')}${platEnt('pf', PLAT_URL)}${ent('weaver', SEMVER)}}\n\nmain! = |_args| Ok({})\n`;
const joyApp = (before = false) => {
  const runtime = [d('runtime/'), f('runtime/main.roc', bare('JoyRuntime'))];
  const rest = [f('main.roc', joyHeader), f('Helper.roc', mod('Helper'))];
  return B(zstd(tar(before ? [...runtime, ...rest] : [...rest, ...runtime])));
};
const joyWire = (b) => wire(b, 'app', [], PLAT_HASH, [{ ...JSON_DEP, alias: 'http' }, { ...SEMVER_DEP, alias: 'weaver' }]);
const machine = B(zstd(tar([f('main.roc', `package [Machine] {\n${ent('json', JSON_URL)}${ent('services', 'services/main.roc')}}\n`), f('Machine.roc', mod('Machine')), f('services/main.roc', bare('Caddy')), f('services/Caddy.roc', mod('Caddy'))])));
const stdPf = platEnt('pf', PLAT_URL);
const stdMain = f('main.roc', `package [Std] {\n${stdPf}${ent('model', 'model/main.roc')}${ent('api', 'api/v1/main.roc')}}\n`);
const stdModel = f('model/main.roc', `package [Model] {\n${stdPf}}\n`);
const stdApi = f('api/v1/main.roc', `package [Api] {\n${stdPf}${ent('model', '../../model/main.roc')}}\n`);
const stdA = B(zstd(tar([stdMain, f('Std.roc', mod('Std')), stdModel, stdApi])));
const stdB = B(zstd(tar([stdApi, stdModel, stdMain, f('Std.roc', mod('Std'))])));
const platHeader = `platform ""\n\trequires {\n\t\tmain! : List(Str) => Try({}, [Exit(I32)])\n\t}\n\texposes [Stdout]\n\tpackages {\n\t\tutil: "util/main.roc",\n\t}\n\tprovides { "roc_main": main_for_host! }\n\ttargets: {\n\t\tfiles: "targets/",\n\t\texe: { x64mac: ["libhost.a", app] },\n\t}\n`;
const platB = B(zstd(tar([f('main.roc', platHeader), f('Stdout.roc', mod('Stdout')), utilMain, d('targets/'), f('targets/x64mac/libhost.a', 'a')])));
const many = (n, order = 'after') => {
  const entries = [], files = [];
  for (let i = 1; i <= n; i++) { entries.push(ent(`m${i}`, `m${i}/main.roc`)); files.push(f(`m${i}/main.roc`, bare(`M${i}`))); }
  return B(pkg(entries, files));
};
const withBig = (n, before) => {
  const head = bare('Util');
  const big = f('util/main.roc', Buffer.concat([Buffer.from(head), Buffer.alloc(n - head.length, 32)]));
  return B(zstd(before ? tar([big, mainRoc([utilEntry]), zeta]) : tar([mainRoc([utilEntry]), zeta, big])));
};
const pkgWire = (b, deps = [], exposed = ['Zeta']) => wire(b, 'package', exposed, null, deps);

// ---- the archive cases (the test app archive-test.roc, GET /archive?url=) ----
const gh2 = (repo, tag, hash) => `https://github.com/t/${repo}/releases/download/${tag}/${hash}.tar.zst`;
const okJson = (json) => ({ status: 200, headers: { 'content-type': 'application/json' }, json });
const refusedJson = (detail) => ({ status: 422, problem: { type: '/errors/not-a-candidate', detail } });
const writeFile = (file, data) => { mkdirSync(dirname(file), { recursive: true }); writeFileSync(file, data); };
const encodeName = (s) => s.replace(/[%?:\\*<>|"]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase().padStart(2, '0')}`);
const fileOf = (dir, url) => { const u = new URL(url); return join(dir, 'github', encodeName(u.host), ...u.pathname.split('/').filter(Boolean).map(encodeName)); };
function archiveCase(name, rules, items) {
  const dir = join(casesDir, 'archive', name);
  rmSync(dir, { recursive: true, force: true });
  const reqs = [], exps = [], log = [];
  let n = 0;
  for (const it of items) {
    const b = it.b;
    const url = gh2('p314', `1.0.${n++}`, b.hash);
    reqs.push(JSON.stringify({ method: 'GET', path: `/archive?url=${encodeURIComponent(url)}` }));
    log.push(`GET ${url}`);
    writeFile(fileOf(dir, url), b.bytes);
    exps.push(JSON.stringify(it.expect));
  }
  writeFile(join(dir, 'requests.jsonl'), `${reqs.join('\n')}\n`);
  writeFile(join(dir, 'expect', 'responses.jsonl'), `${exps.join('\n')}\n`);
  writeFile(join(dir, 'expect', 'github.log'), `${log.join('\n')}\n`);
  writeFile(join(dir, 'rules'), `${rules}\n`);
  writeFile(join(dir, 'app'), 'archive\n');
  console.log(`wrote archive/${name} (${items.length} requests)`);
}
const acc = (b, w) => ({ b, expect: okJson(w) });
const ref = (b, detail) => ({ b, expect: refusedJson(detail) });

const utilTar = (entries, others, before = false) => B(zstd(before ? tar([...others, mainRoc(entries), zeta]) : tar([mainRoc(entries), zeta, ...others])));

// # P1 P3 P4 P12: path entries that hold. The deps are the deps of main.roc only. The order of the archive does not change the row.
{
  const a = utilTar([ent('semver', SEMVER), utilEntry], [utilMain, f('util/Util.roc', mod('Util'))]);
  const b = utilTar([ent('semver', SEMVER), utilEntry], [utilMain, f('util/Util.roc', mod('Util'))], true);
  const c = utilTar([ent('util', 'sub/../util/main.roc')], [d('util/'), utilMain]);
  const e = utilTar([ent('util', './util/main.roc')], [utilMain]);
  const jA = joyApp(false), jB = joyApp(true);
  archiveCase('p314-accepted', `${RULES} P1 P2 P3 P4 P10 P11 P12`, [
    acc(a, pkgWire(a, [SEMVER_DEP])), acc(b, pkgWire(b, [SEMVER_DEP])), acc(c, pkgWire(c)), acc(e, pkgWire(e)),
    acc(jA, joyWire(jA)), acc(jB, joyWire(jB)),
    acc(machine, pkgWire(machine, [JSON_DEP], ['Machine'])),
    acc(stdA, pkgWire(stdA, [PF_DEP], ['Std'])), acc(stdB, pkgWire(stdB, [PF_DEP], ['Std'])),
    acc(platB, wire(platB, 'platform', ['Stdout'], null, [], ['x64mac'])),
  ]);
}

// # P3 to P7, P9, P10: refused path entries, the detail names the holder file, the alias and the failed condition
{
  const appNested = f('util/main.roc', 'app [main!] {}\n\nmain! = |_args| Ok({})\n');
  const platNested = f('util/main.roc', `platform ""\n\trequires {\n\t\tmain! : List(Str) => Try({}, [Exit(I32)])\n\t}\n\texposes [Stdout]\n\tpackages {}\n\tprovides { "roc_main": main_for_host! }\n\ttargets: {\n\t\tfiles: "targets/",\n\t\texe: { x64mac: ["libhost.a", app] },\n\t}\n`);
  const t = (why) => pe('main.roc', 'util', 'util/main.roc', why);
  const big = (n, before) => withBig(n, before);
  const bigText = pe('main.roc', 'util', 'util/main.roc', 'the file util/main.roc has 1048577 bytes, more than the header limit of 1048576 bytes');
  const nestedHidden = f('util/main.roc', `package [Util] {\n${ent('json', JSON_URL)}}\n`);
  const items = [
    ref(utilTar([ent('util', '/util/main.roc')], [utilMain]), pe('main.roc', 'util', '/util/main.roc', 'the path is not relative')),
    ref(utilTar([ent('util', '../util/main.roc')], [utilMain]), pe('main.roc', 'util', '../util/main.roc', 'the path leaves the bundle')),
    ref(utilTar([ent('util', 'a/../../util/main.roc')], [utilMain]), pe('main.roc', 'util', 'a/../../util/main.roc', 'the path leaves the bundle')),
    ref(utilTar([utilEntry], [f('util/Util.roc', mod('Util'))]), t('the bundle has no file util/main.roc')),
    ref(utilTar([ent('util', 'util')], [d('util/'), utilMain]), pe('main.roc', 'util', 'util', 'util is a directory, not a file')),
    ref(utilTar([utilEntry], [appNested]), t('the file util/main.roc has an app header, not a package header')),
    ref(utilTar([utilEntry], [appNested], true), t('the file util/main.roc has an app header, not a package header')),
    ref(utilTar([utilEntry], [platNested]), t('the file util/main.roc has a platform header, not a package header')),
    ref(utilTar([utilEntry], [f('util/main.roc', 'module [x]\n\nx = 1\n')]), t('the file util/main.roc has no valid header: it starts with no app, package or platform header')),
    ref(utilTar([platEnt('pf', 'util/main.roc')], [utilMain]), pe('main.roc', 'pf', 'util/main.roc', 'the entry has the word platform: a path entry names a package, not a platform')),
    ref(utilTar([ent('semver', SEMVER), utilEntry], [nestedHidden]), hidden('util/main.roc', 'json', JSON_URL)),
    ref(utilTar([ent('semver', SEMVER), utilEntry], [nestedHidden], true), hidden('util/main.roc', 'json', JSON_URL)),
    ref(utilTar([ent('semver', SEMVER), utilEntry], [f('util/main.roc', `package [Util] {\n${ent('semver', SEMVER_021)}}\n`)]), hidden('util/main.roc', 'semver', SEMVER_021)),
    ref(utilTar([ent('a', 'a/main.roc')], [f('a/main.roc', `package [A] {\n${ent('up', '../../x/main.roc')}}\n`)]), pe('a/main.roc', 'up', '../../x/main.roc', 'the path leaves the bundle')),
    ref(many(33), pe('main.roc', 'm33', 'm33/main.roc', 'more than 32 nested headers')),
    ref(big(1048577, false), bigText),
    ref(big(1048577, true), bigText),
  ];
  archiveCase('p314-refused', `${RULES} P2 P3 P4 P5 P6 P7 P8 P9 P10 P14`, items);
}

// # P7 P8 P9 P11: limits that pass, a cycle, the same file twice, files that no entry names
{
  const cyc = utilTar([ent('a', 'a/main.roc')], [f('a/main.roc', `package [A] {\n${ent('root', '../main.roc')}${ent('b', '../b/main.roc')}}\n`), f('b/main.roc', `package [B] {\n${ent('a', '../a/main.roc')}}\n`)]);
  const twice = utilTar([ent('u1', 'util/main.roc'), ent('u2', './util/../util/main.roc')], [utilMain]);
  const unnamed = utilTar([ent('semver', SEMVER), utilEntry], [utilMain, f('Big.roc', Buffer.alloc(2097152, 32)), f('other/main.roc', Buffer.from([0xff, 0xfe, 0x00]))]);
  const many32 = many(32);
  const ok1m = withBig(1048576, false);
  const plain = B(pkg([ent('semver', SEMVER)]));
  archiveCase('p314-accepted-limits', `${RULES} P7 P8 P9 P11`, [
    acc(many32, pkgWire(many32)), acc(ok1m, pkgWire(ok1m)), acc(cyc, pkgWire(cyc)), acc(twice, pkgWire(twice)), acc(unnamed, pkgWire(unnamed, [SEMVER_DEP])), acc(plain, pkgWire(plain, [SEMVER_DEP])),
  ]);
}

// ---- the answers of 2026-12-19 (docs/slices/314a-path-entries.md section 8) ----
const appHdr = 'app [main!] {}\n\nmain! = |_args| Ok({})\n';
const noFile = (alias, value, resolved) => pe('main.roc', alias, value, `the bundle has no file ${resolved}`);
const badDep = (holder, alias, url) => `${holder} has a header entry ${alias} that is not a package URL with a hash: ${url}`;
{
  const nestedOf = (entries) => f('util/main.roc', `package [Util] {\n${entries.join('')}}\n`);
  const items = [
    // P2 (Q314a-2): a backslash, a drive letter; in main.roc and in a nested header
    ref(utilTar([ent('util', '..\\util\\main.roc')], [utilMain]), pe('main.roc', 'util', '..\\util\\main.roc', 'the path has a backslash')),
    ref(utilTar([ent('util', 'C:/util/main.roc')], [utilMain]), pe('main.roc', 'util', 'C:/util/main.roc', 'the path starts with a drive letter')),
    ref(utilTar([ent('util', 'C:util/main.roc')], [utilMain]), pe('main.roc', 'util', 'C:util/main.roc', 'the path starts with a drive letter')),
    ref(utilTar([utilEntry], [nestedOf([ent('up', '..\\x\\main.roc')])]), pe('util/main.roc', 'up', '..\\x\\main.roc', 'the path has a backslash')),
    // P3 (Q314a-3): exact case
    ref(utilTar([ent('util', 'Util/main.roc')], [utilMain]), noFile('util', 'Util/main.roc', 'Util/main.roc')),
    // P1 (Q314a-4): not a path, a bad dep (green now)
    ref(utilTar([ent('util', 'ftp://x/y')], []), badDep('main.roc', 'util', 'ftp://x/y')),
    ref(utilTar([ent('util', 'file:///x')], []), badDep('main.roc', 'util', 'file:///x')),
    ref(utilTar([ent('util', '')], []), badDep('main.roc', 'util', '')),
    // P6 (Q314a-4, Q314a-8): in a nested header a value with :// is a URL that main.roc must have; a nested roc entry with a URL too
    ref(utilTar([utilEntry], [nestedOf([ent('x', 'ftp://x/y')])]), hidden('util/main.roc', 'x', 'ftp://x/y')),
    ref(utilTar([utilEntry], [nestedOf([ent('x', '')])]), badDep('util/main.roc', 'x', '')),
    ref(utilTar([utilEntry], [nestedOf([ent('roc', JSON_URL)])]), hidden('util/main.roc', 'roc', JSON_URL)),
    // P4 (Q314a-6, Q314a-9): a cycle to an app main.roc; a file that is not .roc
    ref(B(zstd(tar([f('main.roc', `app [main!] {\n${ent('a', 'a/main.roc')}}\n\nmain! = |_args| Ok({})\n`), f('a/main.roc', `package [A] {\n${ent('root', '../main.roc')}}\n`)]))), pe('a/main.roc', 'root', '../main.roc', 'the file main.roc has an app header, not a package header')),
    ref(utilTar([ent('util', 'util/main.txt')], [f('util/main.txt', bare('Util'))]), pe('main.roc', 'util', 'util/main.txt', 'the file util/main.txt is not a .roc file')),
    // P7 (Q314a-7): the first fault in header order; breadth first; a path entry before a URL entry and the other order
    ref(utilTar([ent('b', '../x/main.roc'), ent('a', 'gone/main.roc')], []), pe('main.roc', 'b', '../x/main.roc', 'the path leaves the bundle')),
    ref(utilTar([ent('a', 'a/main.roc'), ent('b', 'b/main.roc')], [f('a/main.roc', `package [A] {\n${ent('gone', '../gone/main.roc')}}\n`), f('b/main.roc', appHdr)]), pe('main.roc', 'b', 'b/main.roc', 'the file b/main.roc has an app header, not a package header')),
    ref(utilTar([ent('a', 'a/main.roc'), ent('b', 'b/main.roc')], [f('b/main.roc', `package [B] {\n${ent('gb', '../gb/main.roc')}}\n`), f('a/main.roc', `package [A] {\n${ent('ga', '../ga/main.roc')}}\n`)]), pe('a/main.roc', 'ga', '../ga/main.roc', 'the bundle has no file ga/main.roc')),
    ref(utilTar([platEnt('pf', '../x/main.roc')], []), pe('main.roc', 'pf', '../x/main.roc', 'the entry has the word platform: a path entry names a package, not a platform')),
    ref(utilTar([utilEntry, ent('bad', 'http://github.com/t/u/releases/download/1.0.0/7Hc1J9u5WrD1NGTHxmFr6t3CQ4F9VXPUCyRcZ1HGnFno.tar.zst')], []), noFile('util', 'util/main.roc', 'util/main.roc')),
    ref(utilTar([ent('bad', 'http://github.com/t/u/releases/download/1.0.0/7Hc1J9u5WrD1NGTHxmFr6t3CQ4F9VXPUCyRcZ1HGnFno.tar.zst'), utilEntry], []), badDep('main.roc', 'bad', 'http://github.com/t/u/releases/download/1.0.0/7Hc1J9u5WrD1NGTHxmFr6t3CQ4F9VXPUCyRcZ1HGnFno.tar.zst')),
    ref(utilTar([utilEntry], [nestedOf([ent('gone', 'gone/main.roc'), ent('json', JSON_URL)])]), pe('util/main.roc', 'gone', 'gone/main.roc', 'the bundle has no file util/gone/main.roc')),
    ref(utilTar([utilEntry], [nestedOf([ent('json', JSON_URL), ent('gone', 'gone/main.roc')])]), hidden('util/main.roc', 'json', JSON_URL)),
  ];
  archiveCase('p314-answers-refused', `${RULES} P1 P2 P3 P4 P6 P7 P14`, items);
  const std2 = utilTar([ent('std', PLAT_URL), utilEntry], [f('util/main.roc', `package [Util] {\n${platEnt('pf', PLAT_URL)}}\n`)]);
  const std3 = utilTar([platEnt('pf', PLAT_URL), utilEntry], [f('util/main.roc', `package [Util] {\n${ent('other', PLAT_URL)}}\n`)]);
  const pin = utilTar([utilEntry], [nestedOf([ent('roc', '0.1.0')])]);
  const roc2 = utilTar([ent('json', JSON_URL), utilEntry], [nestedOf([ent('roc', JSON_URL)])]);
  const named = utilTar([ent('util', 'util/Util.roc')], [f('util/Util.roc', bare('Util'))]);
  const caseOk = utilTar([ent('util', 'Util/main.roc')], [f('Util/main.roc', bare('Util'))]);
  archiveCase('p314-answers-accepted', `${RULES} P3 P4 P6`, [
    acc(std2, pkgWire(std2, [{ ...PF_DEP, alias: 'std', is_platform: false }])), acc(std3, pkgWire(std3, [PF_DEP])),
    acc(pin, pkgWire(pin)), acc(roc2, pkgWire(roc2, [JSON_DEP])), acc(named, pkgWire(named)), acc(caseOk, pkgWire(caseOk)),
  ]);
}

// ================= ingest =================
const RULES_I = 'R-AP68 R-AP9 R-AP41 R-PU6 R-PU38 R-PU14 R-RE19 R-H7 P13';
const ingestOne = (name, b, expect, calls, notes, rules = RULES_I, prefix = '', others = []) => {
  const file = `${prefix}${b.file}`;
  const c = new Case('ingest', name, rules, notes);
  c.repo(); c.release(T, [file, ...others]); c.put(dl(T, file), b.bytes); c.noRocVersion(T);
  c.post(dl(T, file), expect, calls);
  ingestLog(c, T, file, null, expect.status === 201);
  return c;
};
{
  const b = B(pkg([ent('semver', SEMVER), utilEntry], [utilMain]));
  const c = ingestOne('p314-ingest-path-entry-package', b, ok201(b), 2, 'Slice 314a P13: the ingest of a package that has a path entry (util/main.roc, a package file in the bundle): 201. The log has the hash. The deps are those of main.roc.');
  c.db = logRows([[1, FORM(), T, b.hash]]);
  c.write();
}
{
  const b = B(pkg([ent('util', '../util/main.roc')], [utilMain]));
  ingestOne('p314-ingest-path-entry-leaves', b, nac(pe('main.roc', 'util', '../util/main.roc', 'the path leaves the bundle')), 1, 'Slice 314a P2, P13: the ingest of a package whose path entry leaves the bundle: 422 not-a-candidate, the detail names the file, the alias and the condition. No write.').write();
}
{
  const nestedHidden = f('util/main.roc', `package [Util] {\n${ent('json', JSON_URL)}}\n`);
  const b = B(zstd(tar([nestedHidden, mainRoc([ent('semver', SEMVER), utilEntry]), zeta])));
  ingestOne('p314-ingest-path-entry-hidden-url', b, nac(hidden('util/main.roc', 'json', JSON_URL)), 1, 'Slice 314a P6, P10, P13: the nested header comes BEFORE main.roc in the archive and has a URL that main.roc has not: 422 not-a-candidate. No write.').write();
}
{
  // the joy shape: the app has its own prefix (joy-<hash>.tar.zst), and a bare platform is in the release. The app is its own package (slice 314 section 1).
  const j = joyApp(false);
  const platName = `${'C6Jtcve7FRNtkwgmuyRBJnZfJyTrfJWhDcLp6gk4w4Gz'}.tar.zst`;
  const c = ingestOne('p314-ingest-joy-app-with-prefix', j, ok201(j, 'joy-'), 2, 'Slice 314a P12, P13: the app of the joy shape (a path entry joy_runtime: runtime/main.roc to a package file) with the file prefix joy-: its own package, the label has the prefix. 201.', RULES_I, 'joy-', [platName]);
  c.db = logRows([[1, FORM('joy-'), T, j.hash]]);
  c.write();
}

// ================= publish (with a token) =================
const PT = '1.2.0';
const pubOne = (name, b, expect, calls, notes) => {
  const c = new Case('publish', name, 'R-PU1 R-PU2 R-PU6 R-PU38 R-AP8 R-AP26 R-AP75 R-RE19 R-H7 P13', notes);
  c.settings = '{"AUDIENCE":"https://registry.example","ISSUES_URL":"https://github.com/roc-talon/talon/issues"}';
  c.extra.push(['tokens.json', JSON.stringify({ pub: { base: 'publish', claims: { repository: 'acme/joy' } } }, null, 1) + '\n']);
  c.put('https://token.actions.githubusercontent.com/.well-known/jwks', '{"keys":[{"$key":"k1","kid":"kid-1","alg":"RS256","use":"sig","x5t":"test"}]}\n');
  c.release(PT, [b.file]); c.bundle(PT, b); c.noRocVersion(PT);
  c.post(dl(PT, b.file), expect, calls, { token: 'pub' });
  c.log.push(gh('https://token.actions.githubusercontent.com/.well-known/jwks'), gh(api(`repos/${FULL}/releases/tags/${PT}`)), gh(dl(PT, b.file)));
  if (expect.status === 201) c.log.push(gh(`https://raw.githubusercontent.com/${FULL}/${PT}/.roc-version`));
  return c;
};
{
  const b = B(pkg([ent('semver', SEMVER), utilEntry], [utilMain]));
  const e = ok201(b, '', PT); e.json.release.provenance = ['oidc']; delete e.json.release.url;
  pubOne('p314-publish-path-entry-package', b, e, 2, 'Slice 314a P13: a publish with a token of a package that has a path entry: 201, provenance oidc. The same check as the ingest.').write();
  const bad = B(pkg([utilEntry], []));
  pubOne('p314-publish-path-entry-missing-file', bad, nac(pe('main.roc', 'util', 'util/main.roc', 'the bundle has no file util/main.roc')), 1, 'Slice 314a P3, P13: a publish with a token of a package whose path entry names a file that the bundle has not: 422 not-a-candidate, no write.').write();
}

// ================= webhook and poll (the index job; the reconcile sends poll jobs) =================
const WH_RULES = 'R-PU11 R-PU12 R-PU13 R-PU14 R-PU45 R-PU38 R-RE19 R-H7 P13';
const job = (event, id = 'm1', attempts = 1) => ({ queue: 'talon-index', now: 1767225700000, messages: [{ id, attempts, body: { event, action: 'published', installation_id: 0, repository_id: 500, release_id: 9001, repository_ids: [] } }] });
const acked = { outcome: 'ok', acked: ['m1'], retried: [] };
const jobOne = (name, event, b, notes, ok) => {
  const c = new Case('webhook', name, WH_RULES, notes);
  c.repo(); c.releaseById(T, [b.file]); c.release(T, [b.file]); c.bundle(T, b); c.noRocVersion(T);
  c.line(job(event), acked);
  c.log.push(gh(api('repositories/500')), gh(api(`repos/${FULL}/releases/9001`)), gh(api(`repos/${FULL}/releases/tags/${T}`)), gh(dl(T, b.file)));
  if (ok) c.log.push(gh(`https://raw.githubusercontent.com/${FULL}/${T}/.roc-version`));
  c.db = ok ? logRows([[1, FORM(), T, b.hash]]) : logRows([]);
  return c;
};
{
  const b = B(pkg([ent('semver', SEMVER), utilEntry], [utilMain]));
  jobOne('p314-job-path-entry-package', 'release', b, 'Slice 314a P13: the webhook job of a release with a package that has a path entry: indexed, acked.', true).write();
  jobOne('p314-poll-job-path-entry-package', 'poll', b, 'Slice 314a P13: the job that the reconcile sends (event poll) of a release with a package that has a path entry: indexed, acked. The same check as the webhook job.', true).write();
  const bad = B(pkg([utilEntry], [f('util/main.roc', 'app [main!] {}\n\nmain! = |_args| Ok({})\n')]));
  const c = jobOne('p314-job-path-entry-refused', 'release', bad, 'Slice 314a P4, P13: the webhook job of a release whose path entry names an app file: not a candidate. The job acks (R-PU45 "Refusals": no retry) with the line `index job refused`, and writes nothing.', false);
  c.logs.push({ level: 'warn', msg: 'index job refused', repository_id: 500, release_id: 9001, type: '/errors/not-a-candidate' });
  c.write();
}

console.log('done');
