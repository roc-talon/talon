// The W2 cases of slice 313a (docs/slices/313-app-beside-platform.md, sections 3 to 9): a prefix with 2 bundles, one an app.
//   node worker/tests/tools/mk-app-beside.mjs     writes the case dirs `a313-*` of ingest, webhook, reconcile and publish (it removes and writes only those dirs)
// The expected values come from the slice rules (J1 to J17), computed here with no Roc code. The bundles are made here (tar and zstd of mk-bundle.mjs, the BLAKE3 of blake3.mjs).
// Never run mk-ingest.mjs or the other older generators for these cases: they write other dirs.
import { mkdirSync, writeFileSync, rmSync, readdirSync, readFileSync, cpSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tar, zstd } from './mk-bundle.mjs';
import { rocHash } from './blake3.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const casesDir = join(here, '..', 'cases');
const CBOR = 'https://github.com/Karakatiza666/roc-cbor/releases/download/0.2.2/Cn5TmeqTbMewyChxexex2F3izTnMriXRv5ZMLVV3eUYb.tar.zst';
const SEMVER = 'https://github.com/Karakatiza666/roc-semver/releases/download/0.2.0/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst';
const WRONG_H = 'C6Jtcve7FRNtkwgmuyRBJnZfJyTrfJWhDcLp6gk4w4Gz'; // a hash that no bundle has
const mod = (name) => `${name} :: [].{\n\tx : U64\n\tx = 1\n}\n`;

// ---- the bundles (each gets its roc hash as its name) ----
const platHeader = (n) => `platform ""\n\trequires {\n\t\tmain! : List(Str) => Try({}, [Exit(I32)])\n\t}\n\texposes [Stdout${n}]\n\tpackages {\n\t\tcbor: "${CBOR}",\n\t}\n\tprovides { "roc_main": main_for_host! }\n\ttargets: {\n\t\tfiles: "targets/",\n\t\texe: {\n\t\t\tx64mac: ["libhost.a", app],\n\t\t},\n\t}\n`;
const makePlat = (n = '') => zstd(tar([{ path: 'main.roc', data: platHeader(n) }, { path: `Stdout${n}.roc`, data: mod(`Stdout${n}`) }, { path: 'targets/', type: '5' }, { path: 'targets/x64mac/libhost.a', data: `a${n}` }]));
const makePkg = (n = '') => zstd(tar([{ path: 'main.roc', data: `## A made package of slice 313.\npackage\n\t[\n\t\tZeta${n},\n\t]\n\t{\n\t\tsemver: "${SEMVER}",\n\t}\n` }, { path: `Zeta${n}.roc`, data: mod(`Zeta${n}`) }]));
const makeApp = (n = '') => zstd(tar([{ path: 'main.roc', data: `app [main!] {\n\tsemver: "${SEMVER}",\n}\n\nmain! = |_args| Ok({})\n## ${n}\n` }, { path: `Helper${n}.roc`, data: mod(`Helper${n}`) }]));
// The app of joy 0.35.0: a path entry in its header (`joy_runtime`), the file is in the bundle. R-PU38 row 14 refuses it in a full read; the kind read must not (Q313-5).
const makeJoyApp = () => zstd(tar([{ path: 'main.roc', data: `app [main!] {\n\tpf: platform "https://github.com/acme/joy/releases/download/0.35.0/${rocHash(makePlat())}.tar.zst",\n\tjoy_runtime: "runtime/main.roc",\n}\n\nmain! = |_args| Ok({})\n` }, { path: 'runtime/', type: '5' }, { path: 'runtime/main.roc', data: mod('Runtime') }]));
const garbage = Buffer.from('this is not a zstd frame, made by slice 313');

const B = (bytes) => ({ bytes, hash: rocHash(bytes), file: `${rocHash(bytes)}.tar.zst` });
const plat = B(makePlat());
const plat2 = B(makePlat('2'));
const pkg = B(makePkg());
const pkg2 = B(makePkg('2'));
const app = B(makeApp());
const app2 = B(makeApp('2'));
const bad = B(garbage);
const joyApp = B(makeJoyApp());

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
const RULES_I = 'R-AP68 R-AP9 R-AP41 R-PU6 R-PU38 R-PU14 R-DI4 R-DI7 R-ID2 J3 J5 J6';

// ================= ingest =================

// I1/I2: app + platform, both asset orders; the platform URL is accepted (J3, J5, J6). The other bundle is read after the URL asset.
for (const [name, order] of [['a313-ingest-platform-beside-app', [plat, app]], ['a313-ingest-platform-beside-app-swapped', [app, plat]]]) {
  const c = new Case('ingest', name, `${RULES_I} J2`, `Slice 313 section 3: the release ${T} has 2 bundles with no prefix: a platform and an app (joy 0.35.0), in the asset order ${order.map((b) => (b === plat ? 'platform' : 'app')).join(', ')}. The ingest of the platform URL: 201, the leaf is the platform hash. The reads: the URL asset first, then the other bundle, then .roc-version.`);
  c.repo(); c.release(T, order.map((b) => b.file)); c.bundle(T, plat); c.bundle(T, app); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, app.file);
  c.db = logRows([[1, FORM(), T, plat.hash]]);
  c.write();
}

// I3: app + package
{
  const c = new Case('ingest', 'a313-ingest-package-beside-app', `${RULES_I}`, `Slice 313 section 3: a package and an app, asset order app, package. The ingest of the package URL: 201.`);
  c.repo(); c.release(T, [app.file, pkg.file]); c.bundle(T, pkg); c.bundle(T, app); c.noRocVersion(T);
  c.post(dl(T, pkg.file), ok201(pkg), 2);
  ingestLog(c, T, pkg.file, app.file);
  c.db = logRows([[1, FORM(), T, pkg.hash]]);
  c.write();
}

// I3b: the app has a path entry in its header (joy 0.35.0): the platform is still the candidate (Q313-5: the other bundle is read for its kind only)
{
  const c = new Case('ingest', 'a313-ingest-platform-beside-app-path-entry', `${RULES_I} J14`, `Slice 313 Q313-5: the app of the release has a path entry in its header (joy_runtime: "runtime/main.roc", as joy 0.35.0). The other bundle is read for its kind only: its dep URLs and paths are not checked. The ingest of the platform URL: 201.`);
  c.repo(); c.release(T, [plat.file, joyApp.file]); c.bundle(T, plat); c.bundle(T, joyApp); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, joyApp.file);
  c.db = logRows([[1, FORM(), T, plat.hash]]);
  c.write();
}

// I4: the app URL of a pair: 422, the detail names the fix
for (const [name, order, other] of [['a313-ingest-app-url-beside-platform', [plat, app], plat], ['a313-ingest-app-url-beside-package', [app, pkg], pkg]]) {
  const c = new Case('ingest', name, `${RULES_I} J7`, `Slice 313 section 4: the ingest of the URL of the APP of a release that also has a ${other === plat ? 'platform' : 'package'}: 422 not-a-candidate. The detail says that the release also has a package and names a file prefix as the fix (J7, TW24 proposal). The reads: the app (URL asset), then the other bundle; no .roc-version, no write.`);
  c.repo(); c.release(T, order.map((b) => b.file)); c.bundle(T, app); c.bundle(T, other); c.noRocVersion(T);
  c.post(dl(T, app.file), nac(appBeside(T, app.file, other.file)), 1);
  ingestLog(c, T, app.file, other.file, false);
  c.write();
}

// I5: 2 packages, package + platform, 2 apps: no candidate, no change from today (J3)
for (const [name, a, b, what] of [['a313-ingest-two-packages', pkg, pkg2, '2 packages'], ['a313-ingest-package-and-platform', pkg, plat, 'a package and a platform'], ['a313-ingest-two-apps', app, app2, '2 apps']]) {
  const c = new Case('ingest', name, `${RULES_I}`, `Slice 313 section 3: ${what} with no prefix: no candidate (roc rejects one label with 2 hashes, or an app is no dependency but 2 of them stay refused). The ingest of the first URL: 422 not-a-candidate with the text of many_package_assets for 2. Both bundles are read.`);
  c.repo(); c.release(T, [a.file, b.file]); c.bundle(T, a); c.bundle(T, b); c.noRocVersion(T);
  c.post(dl(T, a.file), nac(manyText(T, '', 2)), 1);
  ingestLog(c, T, a.file, b.file, false);
  c.write();
}

// I6: 3 bundles: no candidate and no read of a second bundle
{
  const c = new Case('ingest', 'a313-ingest-three-bundles', `${RULES_I}`, `Slice 313 section 3: 3 bundles with no prefix (platform, app, package): no candidate, as today (a limit for the work of one job). 422 with many_package_assets for 3. The Worker reads the repository and the release only: no bundle is read.`);
  c.repo(); c.release(T, [plat.file, app.file, pkg.file]); c.noRocVersion(T);
  c.post(dl(T, plat.file), nac(manyText(T, '', 3)), 1);
  c.log.push(gh(api(`repos/${FULL}`)), gh(api(`repos/${FULL}/releases/tags/${T}`)));
  c.write();
}

// I7: one bundle beside non-package files: no extra download
{
  const c = new Case('ingest', 'a313-ingest-one-bundle-no-extra-read', `${RULES_I} J5`, `Slice 313 section 4: a release with one bundle (and files that are no bundle) makes no extra download: the reads are the repository, the release, the one bundle and .roc-version.`);
  c.repo(); c.release(T, [plat.file, 'docs.tar.gz', `${plat.file}.intoto.jsonl`]); c.bundle(T, plat); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, null);
  c.write();
}

// I8: one archive cannot be read: bad archive, hash that does not match, too large; the same with a prefix
{
  const c = new Case('ingest', 'a313-ingest-other-bad-archive', `${RULES_I} J3 J15 J17`, `Slice 313 section 3: the other bundle is not a zstd archive (its name is the hash of its bytes). Its kind is not known: no candidate, 422 not-a-candidate, no write. The ingest of the platform URL; the bundles are read in order.`);
  c.repo(); c.release(T, [plat.file, bad.file]); c.bundle(T, plat); c.bundle(T, bad); c.noRocVersion(T);
  c.post(dl(T, plat.file), nac(), 1);
  ingestLog(c, T, plat.file, bad.file, false);
  c.write();
}
{
  const c = new Case('ingest', 'a313-ingest-other-wrong-hash', `${RULES_I} J3 J15 J17`, `Slice 313 section 3: the other bundle has the name of a hash that its bytes do not have (R-PU38 row 8). No candidate: 422 not-a-candidate, no write.`);
  const wrong = { file: `${WRONG_H}.tar.zst`, bytes: app.bytes };
  c.repo(); c.release(T, [plat.file, wrong.file]); c.bundle(T, plat); c.put(dl(T, wrong.file), wrong.bytes); c.noRocVersion(T);
  c.post(dl(T, plat.file), nac(), 1);
  ingestLog(c, T, plat.file, wrong.file, false);
  c.write();
}
{
  const c = new Case('ingest', 'a313-ingest-other-too-large', `${RULES_I} J3 J15 J17`, `Slice 313 section 3: the other bundle has a Content-Length of 100000001 bytes (R-PU38 row 2). No candidate: 422 not-a-candidate, no write.`);
  const big = `${WRONG_H}.tar.zst`;
  c.repo(); c.release(T, [plat.file, big]); c.bundle(T, plat); c.tooLarge(T, big); c.noRocVersion(T);
  c.post(dl(T, plat.file), nac(), 1);
  ingestLog(c, T, plat.file, big, false);
  c.write();
}
{
  const c = new Case('ingest', 'a313-ingest-prefixed-other-bad-archive', `${RULES_I} J3 J15 J17`, `Slice 313 section 3: the same with the prefix engine-: the pair engine-<platform> and engine-<bad archive>. No candidate of that prefix: 422, no write.`);
  const pf = `engine-${plat.file}`, bf = `engine-${bad.file}`;
  c.repo(); c.release(T, [pf, bf]); c.put(dl(T, pf), plat.bytes); c.put(dl(T, bf), bad.bytes); c.noRocVersion(T);
  c.post(dl(T, pf), nac(), 1);
  ingestLog(c, T, pf, bf, false);
  c.write();
}

// I9: a fault of GitHub during the second download is a retry (502 upstream), not "no candidate" (J16)
{
  const c = new Case('ingest', 'a313-ingest-other-5xx', `${RULES_I} J16`, `Slice 313 J16: GitHub answers 503 for the other bundle. This is a fault, not "no candidate": 502 upstream (the client can send the request again). No write. (No answer from GitHub has no W2 form: the fake always answers; W0 tests kind_read_of for it.)`);
  c.repo(); c.release(T, [plat.file, app.file]); c.bundle(T, plat); c.put(dl(T, app.file), 'Service Unavailable', { status: 503 }); c.noRocVersion(T);
  c.post(dl(T, plat.file), { status: 502, problem: { type: '/errors/upstream' } }, 1);
  ingestLog(c, T, plat.file, app.file, false);
  c.write();
}

// I10: a pair with no prefix beside a third bundle with another prefix: 2 candidates
{
  const c = new Case('ingest', 'a313-ingest-pair-beside-third-prefix', `${RULES_I} J1 J4`, `Slice 313 section 3: the bare pair (platform, app) and a third bundle engine-<package>: 2 labels. The ingest of the platform URL: 201 after the 2 reads of its pair. The ingest of the engine- URL: 201 with one read (alone in its prefix).`);
  const ef = `engine-${pkg.file}`;
  c.repo(); c.release(T, [plat.file, app.file, ef]); c.bundle(T, plat); c.bundle(T, app); c.put(dl(T, ef), pkg.bytes); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, app.file);
  const second = ok201(pkg, 'engine-'); second.json.release.log_index = 2;
  c.post(dl(T, ef), second, 2);
  ingestLog(c, T, ef, null);
  c.db = logRows([[1, FORM(), T, plat.hash], [2, FORM('engine-'), T, pkg.hash]]);
  c.write();
}

// I11: the pair has a prefix
{
  const c = new Case('ingest', 'a313-ingest-prefixed-pair', `${RULES_I} J3`, `Slice 313 section 3: the pair engine-<platform> and engine-<app>: the platform URL is the candidate, the group ends with engine-. 201.`);
  const pf = `engine-${plat.file}`, af = `engine-${app.file}`;
  c.repo(); c.release(T, [af, pf]); c.put(dl(T, pf), plat.bytes); c.put(dl(T, af), app.bytes); c.noRocVersion(T);
  c.post(dl(T, pf), ok201(plat, 'engine-'), 2);
  ingestLog(c, T, pf, af);
  c.db = logRows([[1, FORM('engine-'), T, plat.hash]]);
  c.write();
}

// ================= publish (with a token) =================
const PT = '1.2.0'; // the tag of the claims of the test token (worker/tests/oidc/claims-publish.json)
const pub = (name, urlB, otherB, order, expect, log2, calls, notes) => {
  const c = new Case('publish', name, 'R-PU1 R-PU2 R-PU6 R-PU38 R-AP8 R-AP26 R-AP75 R-DI4 J3 J5 J6', notes);
  c.settings = '{"AUDIENCE":"https://registry.example","ISSUES_URL":"https://github.com/roc-talon/talon/issues"}';
  c.extra.push(['tokens.json', JSON.stringify({ pub: { base: 'publish', claims: { repository: 'Acme/Joy' } } }, null, 1) + '\n']);
  c.put('https://token.actions.githubusercontent.com/.well-known/jwks', '{"keys":[{"$key":"k1","kid":"kid-1","alg":"RS256","use":"sig","x5t":"test"}]}\n');
  c.release(PT, order.map((b) => b.file)); c.bundle(PT, urlB); c.bundle(PT, otherB); c.noRocVersion(PT);
  c.post(dl(PT, urlB.file), expect, calls, { token: 'pub' });
  c.log.push(gh('https://token.actions.githubusercontent.com/.well-known/jwks'), gh(api(`repos/${FULL}/releases/tags/${PT}`)), gh(dl(PT, urlB.file)), gh(dl(PT, otherB.file)));
  if (log2) c.log.push(gh(`https://raw.githubusercontent.com/${FULL}/${PT}/.roc-version`));
  return c;
};
{
  const e = ok201(plat, '', PT); e.json.release.provenance = ['oidc']; delete e.json.release.url;
  pub('a313-publish-platform-beside-app', plat, app, [plat, app], e, true, 2, 'Slice 313 section 4: a publish with a token of the platform URL of a release with an app beside it: 201, provenance oidc. The reads: the key set, the release, the URL asset, the other bundle, .roc-version.').write();
  pub('a313-publish-app-url', app, plat, [plat, app], nac(appBeside(PT, app.file, plat.file)), false, 1, 'Slice 313 section 4: a publish with a token of the APP URL of a release that has a platform: 422 not-a-candidate with the fix (a file prefix), no write.').write();
}

// ================= webhook (the index job) =================
const WH_RULES = 'R-PU11 R-PU12 R-PU13 R-PU14 R-PU17 R-PU20 R-PU45 R-DI4 J8 J9 J10 J16';
const job = (id = 'm1', attempts = 1) => ({ queue: 'talon-index', now: 1767225700000, messages: [{ id, attempts, body: { event: 'release', action: 'published', installation_id: 0, repository_id: 500, release_id: 9001, repository_ids: [] } }] });
const acked = { outcome: 'ok', acked: ['m1'], retried: [] };
const jobLog = (c, kinds, full) => {
  c.log.push(gh(api('repositories/500')), gh(api(`repos/${FULL}/releases/9001`)));
  for (const f of kinds) c.log.push(gh(dl(T, f)));
  if (full) c.log.push(gh(api(`repos/${FULL}/releases/tags/${T}`)), gh(dl(T, full)), gh(`https://raw.githubusercontent.com/${FULL}/${T}/.roc-version`));
};
for (const [name, order] of [['a313-job-platform-beside-app', [plat, app]], ['a313-job-app-beside-platform-swapped', [app, plat]]]) {
  const c = new Case('webhook', name, WH_RULES, `Slice 313 section 3, J8, J9: the job of a release with a platform and an app (${order[0] === plat ? 'platform first' : 'app first'}). It reads the 2 bundles in asset order (their kinds), then the platform is the candidate: the release by tag, the full read of the platform, .roc-version, and the row is written (provenance 1). Acked.`);
  c.repo(); c.releaseById(T, order.map((b) => b.file)); c.release(T, order.map((b) => b.file)); c.bundle(T, plat); c.bundle(T, app); c.noRocVersion(T);
  c.line(job(), acked);
  jobLog(c, order.map((b) => b.file), plat.file);
  c.db = logRows([[1, FORM(), T, plat.hash]]);
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-package-and-platform-no-candidate', WH_RULES, `Slice 313 section 3: a package and a platform with no prefix: no candidate. The job reads both bundles, writes nothing, acks (no retry, R-PU13). The same for 2 packages and 2 apps (W0 tests the kinds).`);
  c.repo(); c.releaseById(T, [pkg.file, plat.file]); c.bundle(T, pkg); c.bundle(T, plat);
  c.line(job(), acked);
  jobLog(c, [pkg.file, plat.file], null);
  c.db = logRows([]);
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-other-unreadable-no-retry', WH_RULES, `Slice 313 section 3, J17: the other bundle is not a zstd archive. No candidate: the job acks with no retry and writes nothing.`);
  c.repo(); c.releaseById(T, [plat.file, bad.file]); c.bundle(T, plat); c.bundle(T, bad);
  c.line(job(), acked);
  jobLog(c, [plat.file, bad.file], null);
  c.db = logRows([]);
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-fault-is-retry', WH_RULES, `Slice 313 J16: GitHub answers 503 for the second bundle. This is a fault: the job fails, the queue retries it after 60 s (R-PU13, R-PU45), nothing is written.`);
  c.repo(); c.releaseById(T, [plat.file, app.file]); c.bundle(T, plat); c.put(dl(T, app.file), 'Service Unavailable', { status: 503 });
  c.line(job(), { outcome: 'ok', acked: [], retried: [{ id: 'm1', delay_s: 60 }] });
  jobLog(c, [plat.file, app.file], null);
  c.db = logRows([]);
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-three-bundles-no-read', WH_RULES, `Slice 313 section 3: 3 bundles with no prefix: no candidate and no bundle read (J8 gives no name). Acked, nothing written.`);
  c.repo(); c.releaseById(T, [plat.file, app.file, pkg.file]);
  c.line(job(), acked);
  jobLog(c, [], null);
  c.db = logRows([]);
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-one-bundle-no-extra-read', WH_RULES, `Slice 313 section 4: one bundle beside files that are no bundle: the job makes no extra bundle read before the index (J8). The reads are the old ones: the repository, the release by id, the release by tag, the bundle, .roc-version.`);
  c.repo(); c.releaseById(T, [plat.file, 'docs.tar.gz']); c.release(T, [plat.file, 'docs.tar.gz']); c.bundle(T, plat); c.noRocVersion(T);
  c.line(job(), acked);
  jobLog(c, [], plat.file);
  c.db = logRows([[1, FORM(), T, plat.hash]]);
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-pair-beside-third-prefix', WH_RULES, `Slice 313 section 3, J9: the bare pair (app, platform) and engine-<package>: IndexMany of 2 URLs (platform, engine). The job of the release reads the pair, then sends one job for each package (R-PU13, Q668 (3)): the queue gets 2 messages with the asset names. It writes no row itself.`);
  const ef = `engine-${pkg.file}`;
  c.repo(); c.releaseById(T, [app.file, plat.file, ef]); c.bundle(T, plat); c.bundle(T, app);
  c.line(job(), { ...acked, queue_sent: [
    { body: { action: 'published', installation_id: 0, repository_id: 500, release_id: 9001, asset: plat.file }, delay_s: 0 },
    { body: { action: 'published', installation_id: 0, repository_id: 500, release_id: 9001, asset: ef }, delay_s: 0 },
  ] });
  jobLog(c, [app.file, plat.file], null);
  c.db = logRows([]);
  c.write();
}

{
  const c = new Case('webhook', 'a313-job-platform-beside-app-path-entry', WH_RULES, `Slice 313 Q313-5: the job of a release with a platform and an app that has a path entry in its header (joy 0.35.0). The kind read of the app does not check the path entry: the platform is the candidate and is indexed.`);
  c.repo(); c.releaseById(T, [plat.file, joyApp.file]); c.release(T, [plat.file, joyApp.file]); c.bundle(T, plat); c.bundle(T, joyApp); c.noRocVersion(T);
  c.line(job(), acked);
  jobLog(c, [plat.file, joyApp.file], plat.file);
  c.db = logRows([[1, FORM(), T, plat.hash]]);
  c.write();
}

{
  const c = new Case('webhook', 'a313-job-two-pairs-first-unreadable', `${WH_RULES} J1 J2`, `Slice 313 J1, J2, J8: 2 prefixes, each with a pair. Each prefix is decided alone. The bare pair: the first bundle is a bad archive (Unreadable), so the second bundle of THAT pair is not read (no GET, no file: a read fails the case) and the bare prefix has no candidate. The engine- pair (an app and a package, both readable) is read after it: the engine- package is the candidate and is indexed. The warn line names only the bare prefix. Red on a flow with one stop for all the reads.`);
  const ea = `engine-${app.file}`, ep = `engine-${pkg.file}`;
  c.repo(); c.releaseById(T, [bad.file, app2.file, ea, ep]); c.release(T, [bad.file, app2.file, ea, ep]);
  c.bundle(T, bad); c.put(dl(T, ea), app.bytes); c.put(dl(T, ep), pkg.bytes); c.noRocVersion(T);
  c.line(job(), acked);
  jobLog(c, [bad.file, ea, ep], ep);
  c.db = logRows([[1, FORM('engine-'), T, pkg.hash]]);
  c.logs.push({ level: 'warn', msg: 'acme/joy 1.0.0: no candidate for no prefix (2 package assets)', repository_id: 500, release_id: 9001 });
  c.write();
}

// the rows: an indexed platform whose release later gets an app beside it
const rowsSetup = (c, later) => {
  c.repo(); c.release(T, [plat.file]); c.bundle(T, plat); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, null);
  if (later) later();
};
{
  const c = new Case('webhook', 'a313-job-row-keeps-state', WH_RULES, `Slice 313 section 4, J10: the platform is indexed (request 1, one bundle). The release later gets an app beside it. The job (an edited release): it reads the pair (the platform and the app), the row has no withdrawn value and keeps it (no write). The label has the same hash: no other write.`);
  rowsSetup(c);
  c.releaseById(T, [plat.file, app.file]); c.bundle(T, app);
  c.line(job(), acked);
  jobLog(c, [plat.file, app.file], null);
  c.db = rowsQuery + `1\t${T}\t${N}\n`;
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-withdrawn-row-comes-back', WH_RULES, `Slice 313 section 4, J10 (R-PU17): the platform is indexed, then the row is withdrawn ('edited'), then the release gets an app beside it. The job reads the pair: the platform is the candidate again with its recorded asset, so the row is cleared. Today the pair counts as no candidate and the row stays withdrawn.`);
  rowsSetup(c);
  c.releaseById(T, [plat.file, app.file]); c.bundle(T, app);
  c.line({ sql: [`UPDATE releases SET withdrawn = 'edited', withdrawn_at = 1767225640000 WHERE log_index = 1`] });
  c.line(job(), acked);
  jobLog(c, [plat.file, app.file], null);
  c.db = rowsQuery + `1\t${T}\t${N}\n`;
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-withdrawn-row-stays-two-packages', WH_RULES, `Slice 313 section 3, J10: the platform is indexed, the row is withdrawn ('edited'), the release gets a second PACKAGE beside it: no candidate, the row stays withdrawn.`);
  rowsSetup(c);
  c.releaseById(T, [plat.file, pkg.file]); c.bundle(T, pkg);
  c.line({ sql: [`UPDATE releases SET withdrawn = 'edited', withdrawn_at = 1767225640000 WHERE log_index = 1`] });
  c.line(job(), acked);
  jobLog(c, [plat.file, pkg.file], null);
  c.db = rowsQuery + `1\t${T}\tedited\n`;
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-recorded-asset-gone', WH_RULES, `Slice 313 section 4, J10 (R-PU20): the platform is indexed. The release is changed: the platform asset is gone, and an app and another package are there. The recorded asset is gone: the row is asset-replaced (still, with a pair in the release). The pair (app, package) is read; the package is the candidate; its label has another hash: logged, acked.`);
  rowsSetup(c);
  c.releaseById(T, [app.file, pkg.file]); c.bundle(T, app); c.bundle(T, pkg);
  c.line(job(), acked);
  jobLog(c, [app.file, pkg.file], null);
  c.db = rowsQuery + `1\t${T}\tasset-replaced\n`;
  c.write();
}

// ================= reconcile =================
const CRON_AT = NOW + 3600000 + 1000;
const cronLine = { cron: '*/5 * * * *', time: CRON_AT, now: CRON_AT };
const listJson = (items) => JSON.stringify(items.map(([id, tag, names]) => JSON.parse(releaseJson(tag, names, id))));
const listUrl = api(`repos/${FULL}/releases?per_page=100`);
const reconcileCase = (name, notes, items, extraRead, expectSent, withdrawn, dbExpect, later) => {
  const c = new Case('reconcile', name, 'R-PU21 R-PU23 R-PU17 R-PU20 R-PU24 R-PU37 R-DI4 J11 J12', notes);
  rowsSetup(c);
  c.put(listUrl, listJson(items), { headers: { etag: 'W/"e-joy"', 'x-ratelimit-limit': '5000', 'x-ratelimit-remaining': '4900', 'x-ratelimit-reset': '1767229200', 'x-ratelimit-used': '100', 'x-ratelimit-resource': 'core' } });
  later?.(c);
  if (withdrawn) c.line({ sql: [`UPDATE releases SET withdrawn = '${withdrawn}', withdrawn_at = 1767225640000 WHERE log_index = 1`] });
  c.line(cronLine, { status: 200, json: { outcome: 'ok' }, queue_sent: expectSent });
  c.log.push(gh(api('repositories/500')), gh(listUrl));
  for (const f of extraRead) c.log.push(gh(dl(T, f)));
  c.db = rowsQuery + dbExpect;
  c.write();
};
const poll = (id) => ({ body: { event: 'poll', action: 'published', installation_id: 0, repository_id: 500, release_id: id, repository_ids: [] }, delay_s: 0 });
reconcileCase('a313-reconcile-row-keeps-state',
  `Slice 313 section 4, J11: the platform is indexed (request 1). The list now shows the release ${T} with an app beside the platform. The row has no withdrawn value: it keeps its state. The tag has a row, so it is no new candidate: nothing is sent. No bundle is read (J12: only withdrawn rows).`,
  [[9001, T, [plat.file, app.file]]], [], [], null, `1\t${T}\t${N}\n`);
reconcileCase('a313-reconcile-withdrawn-row-comes-back',
  `Slice 313 section 4, J11, J12 (R-PU17, R-PU24): the platform is indexed, then its row is withdrawn ('deleted'). The list shows the release with an app beside the platform. The reconcile reads the OTHER bundle (the app, J12) and the platform is the candidate with its recorded asset: the row is cleared. Nothing is sent.`,
  [[9001, T, [plat.file, app.file]]], [app.file], [], 'deleted', `1\t${T}\t${N}\n`, (c) => c.bundle(T, app));
reconcileCase('a313-reconcile-withdrawn-row-stays-two-packages',
  `Slice 313 section 3, J12: as the case before, but the second bundle is a PACKAGE. No candidate: the row stays withdrawn. The other bundle is read.`,
  [[9001, T, [plat.file, pkg.file]]], [pkg.file], [], 'deleted', `1\t${T}\tdeleted\n`, (c) => c.bundle(T, pkg));
reconcileCase('a313-reconcile-pair-is-candidate',
  `Slice 313 section 4, J11: the release 2.0.0 has a pair (platform, app) and no row of its label: it is a candidate. Its id goes to the queue (event poll): the job reads the bundles (J9). The cron reads no bundle. The release 3.0.0 has 3 bundles: no candidate.`,
  [[9001, T, [plat.file]], [9002, '2.0.0', [plat2.file, app2.file]], [9003, '3.0.0', [pkg.file, pkg2.file, app.file]]], [], [poll(9002)], null, `1\t${T}\t${N}\n`);

// Q313-9: a fault (503) of the read of the other bundle in the reconcile is a failure of the row: no list etag is stored (else the next read is a 304), the withdrawn row stays, fail_count 1, the backoff of R-PU37 row 3 (5 min).
const checksQuery = '@ SELECT n.value, c.etag, c.fail_count, c.next_check_at FROM repo_checks c JOIN names n ON n.id = c.repo ORDER BY n.value\n';
const listMeta = { headers: { etag: 'W/"e-joy"', 'x-ratelimit-limit': '5000', 'x-ratelimit-remaining': '4900', 'x-ratelimit-reset': '1767229200', 'x-ratelimit-used': '100', 'x-ratelimit-resource': 'core' }, require: { 'if-none-match': null } };
const faultCase = (name, twoRuns, notes) => {
  const c = new Case('reconcile', name, 'R-PU23 R-PU24 R-PU37 R-PU17 J12 J16', notes);
  rowsSetup(c);
  const list = listJson([[9001, T, [plat.file, app.file]]]);
  c.put(listUrl, list, listMeta);
  c.put(dl(T, app.file), 'Service Unavailable', { status: 503 });
  if (twoRuns) { c.put(listUrl, list, listMeta, 2); c.put(dl(T, app.file), app.bytes, undefined, 2); }
  c.line({ sql: [`UPDATE releases SET withdrawn = 'deleted', withdrawn_at = 1767225640000 WHERE log_index = 1`] });
  c.line(cronLine, { status: 200, json: { outcome: 'ok' }, queue_sent: [] });
  c.log.push(gh(api('repositories/500')), gh(listUrl), gh(dl(T, app.file)));
  if (twoRuns) {
    const at2 = CRON_AT + 300001;
    c.line({ cron: '*/5 * * * *', time: at2, now: at2 }, { status: 200, json: { outcome: 'ok' }, queue_sent: [] });
    c.log.push(gh(api('repositories/500')), gh(listUrl), gh(dl(T, app.file)));
    c.db = rowsQuery + `1\t${T}\t${N}\n` + checksQuery + `acme/joy\tW/"e-joy"\t0\t${at2 + 3600000}\n`;
  } else {
    c.db = rowsQuery + `1\t${T}\tdeleted\n` + checksQuery + `acme/joy\t${N}\t1\t${CRON_AT + 300000}\n`;
  }
  c.write();
};
faultCase('a313-reconcile-fault-keeps-row', false, `Slice 313 Q313-9, J12, J16: the platform is indexed, its row is withdrawn ('deleted'), the list shows an app beside it. The read of the app answers 503. The row fails: no list etag is stored (the list read has no if-none-match next time), the row stays withdrawn, fail_count is 1, next_check_at is now + 5 min (R-PU37 row 3). The run is ok. Nothing is sent.`);
faultCase('a313-reconcile-fault-then-comes-back', true, `Slice 313 Q313-9: as the case before, then a second run 5 min later: the app is readable. The list read has no if-none-match (no etag was stored), the other bundle is read, the row is cleared, fail_count is 0 and the etag is stored.`);

console.log('done');
