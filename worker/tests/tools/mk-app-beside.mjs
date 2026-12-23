// The W2 cases of slice 313a (docs/slices/313-app-beside-platform.md, sections 3 to 9): a prefix with 2 bundles, one an app.
//   node worker/tests/tools/mk-app-beside.mjs     writes the case dirs `a313-*` and `a314c1-*` (it removes and writes only those dirs)
// Slice 314c1 (docs/slices/314c1-registry.md, N1 to N11): an app with no prefix gets the derived label `joy-`. Some `a313-*` cases have the new rule; the `a314c1-*` cases are at the end.
// The expected values come from the slice rules (J1 to J17), computed here with no Roc code. The bundles are made here (tar and zstd of mk-bundle.mjs, the BLAKE3 of blake3.mjs).
// Never run mk-ingest.mjs or the other older generators for these cases: they write other dirs.
import { mkdirSync, writeFileSync, rmSync, readdirSync, readFileSync, cpSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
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
  tooLarge(tag, file) { this.put(dl(tag, file), ''); this.put(`${dl(tag, file)}.gen.json`, JSON.stringify({ kind: 'zeros', bytes: 268435457, content_length: 268435457 })); }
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
// Slice 314c1 (N1, N2): the record of an app with no prefix: the derived group, the real URL.
const D = 'joy-';
const at = (exp, log_index, provenance) => { const e = structuredClone(exp); e.json.release.log_index = log_index; if (provenance) e.json.release.provenance = provenance; return e; };
const app201 = (b, tag = '1.0.0') => { const e = ok201(b, D, tag); e.json.release.url = dl(tag, b.file); return e; };
const ok200 = (exp) => ({ ...exp, status: 200, headers: { ...exp.headers, location: null } });
const occupied = (tag, mine, other) => `the release ${tag} has ${other}, which has the name that the app ${mine} gets from its repository: only ${other} is a candidate for that name. To publish the other app too, give its file another prefix, for example mytool-<hash>.tar.zst`;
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

// I4: the app URL of a pair: the app is a candidate too, with the derived label (slice 314c1 N2, N3; before: 422, J7)
for (const [name, order, other] of [['a313-ingest-app-url-beside-platform', [plat, app], plat], ['a313-ingest-app-url-beside-package', [app, pkg], pkg]]) {
  const c = new Case('ingest', name, `${RULES_I} N2 N3 N6`, `Slice 314c1 N2, N3 (slice 313 refused it): the ingest of the URL of the APP of a release that also has a ${other === plat ? 'platform' : 'package'}, both with no prefix: 201 in the derived group joy-, with the real URL. The reads: the app (URL asset), the other bundle (its kind), .roc-version. 2 D1 calls: the two labels are in one pre-read.`);
  c.repo(); c.release(T, order.map((b) => b.file)); c.bundle(T, app); c.bundle(T, other); c.noRocVersion(T);
  c.post(dl(T, app.file), app201(app), 2);
  ingestLog(c, T, app.file, other.file);
  c.db = logRows([[1, FORM(D), T, app.hash]]);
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
  const c = new Case('ingest', 'a313-ingest-other-too-large', `${RULES_I} J3 J15 J17`, `Slice 313 section 3: the other bundle has a Content-Length of 268435457 bytes (R-PU38 row 2). No candidate: 422 not-a-candidate, no write.`);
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
  c.extra.push(['tokens.json', JSON.stringify({ pub: { base: 'publish', claims: { repository: 'acme/joy' } } }, null, 1) + '\n']);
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
const ea = app201(app, PT); ea.json.release.provenance = ['oidc'];
  pub('a313-publish-app-url', app, plat, [plat, app], ea, true, 2, 'Slice 314c1 N2, N3 (slice 313 refused it): a publish with a token of the APP URL of a release that has a platform: 201 in the derived group joy-, with the real URL, provenance oidc.').write();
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
const pkgMsg = (asset) => ({ body: { action: 'published', installation_id: 0, repository_id: 500, release_id: 9001, asset }, delay_s: 0 });
const both = (...files) => ({ ...acked, queue_sent: files.map(pkgMsg) });
for (const [name, order] of [['a313-job-platform-beside-app', [plat, app]], ['a313-job-app-beside-platform-swapped', [app, plat]]]) {
  const c = new Case('webhook', name, `${WH_RULES} N3`, `Slice 314c1 N3 (slice 313 indexed the platform only), J8, J9: the job of a release with a platform and an app (${order[0] === plat ? 'platform first' : 'app first'}). It reads the 2 bundles in asset order (their kinds). Both are candidates: one message for each file, in asset order (Q668 (3)). It writes no row itself. Acked.`);
  c.repo(); c.releaseById(T, order.map((b) => b.file)); c.bundle(T, plat); c.bundle(T, app); c.release(T, order.map((b) => b.file)); c.noRocVersion(T);
  c.line(job(), both(...order.map((b) => b.file)));
  jobLog(c, order.map((b) => b.file), null);
  c.db = logRows([]);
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
  const c = new Case('webhook', 'a313-job-pair-beside-third-prefix', WH_RULES, `Slice 313 section 3, J9: the bare pair (app, platform) and engine-<package>: IndexMany of 3 URLs (app, platform, engine; slice 314c1 N3, before: 2). The job of the release reads the pair, then sends one job for each file (R-PU13, Q668 (3)): the queue gets 3 messages with the asset names. It writes no row itself.`);
  const ef = `engine-${pkg.file}`;
  c.repo(); c.releaseById(T, [app.file, plat.file, ef]); c.bundle(T, plat); c.bundle(T, app);
  c.line(job(), both(app.file, plat.file, ef));
  jobLog(c, [app.file, plat.file], null);
  c.db = logRows([]);
  c.write();
}

{
  const c = new Case('webhook', 'a313-job-platform-beside-app-path-entry', WH_RULES, `Slice 313 Q313-5: the job of a release with a platform and an app that has a path entry in its header (joy 0.35.0). The kind read of the app does not check the path entry: both are candidates (slice 314c1 N3), one message for each. Nothing is written by this job.`);
  c.repo(); c.releaseById(T, [plat.file, joyApp.file]); c.bundle(T, plat); c.bundle(T, joyApp); c.release(T, [plat.file, joyApp.file]); c.noRocVersion(T);
  c.line(job(), both(plat.file, joyApp.file));
  jobLog(c, [plat.file, joyApp.file], null);
  c.db = logRows([]);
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
  const c = new Case('webhook', 'a313-job-row-keeps-state', WH_RULES, `Slice 313 section 4, J10: the platform is indexed (request 1, one bundle). The release later gets an app beside it. The job (an edited release): it reads the pair (the platform and the app), the row has no withdrawn value and keeps it (no write). Both files are candidates (slice 314c1 N3): one message for each. No other write.`);
  rowsSetup(c);
  c.releaseById(T, [plat.file, app.file]); c.bundle(T, app);
  c.line(job(), both(plat.file, app.file));
  jobLog(c, [plat.file, app.file], null);
  c.db = rowsQuery + `1\t${T}\t${N}\n`;
  c.write();
}
{
  const c = new Case('webhook', 'a313-job-withdrawn-row-comes-back', WH_RULES, `Slice 313 section 4, J10 (R-PU17): the platform is indexed, then the row is withdrawn ('edited'), then the release gets an app beside it. The job reads the pair: the platform is the candidate again with its recorded asset, so the row is cleared. Both files are candidates (slice 314c1 N3): one message for each.`);
  rowsSetup(c);
  c.releaseById(T, [plat.file, app.file]); c.bundle(T, app);
  c.line({ sql: [`UPDATE releases SET withdrawn = 'edited', withdrawn_at = 1767225640000 WHERE log_index = 1`] });
  c.line(job(), both(plat.file, app.file));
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
  const c = new Case('webhook', 'a313-job-recorded-asset-gone', WH_RULES, `Slice 313 section 4, J10 (R-PU20): the platform is indexed. The release is changed: the platform asset is gone, and an app and another package are there. The recorded asset is gone: the row is asset-replaced (still, with a pair in the release). The pair (app, package) is read; both are candidates (slice 314c1 N3): one message for each. The job of the package finds another hash in its label, the job of the app gets the derived label.`);
  rowsSetup(c);
  c.releaseById(T, [app.file, pkg.file]); c.bundle(T, app); c.bundle(T, pkg);
  c.line(job(), both(app.file, pkg.file));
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
  `Slice 313 section 4, J11: the platform is indexed (request 1). The list now shows the release ${T} with an app beside the platform. The row has no withdrawn value: it keeps its state. The app has no row (slice 314c1 N8; before: no candidate): the release goes to the queue. This is how the app of an old release comes in (Joy 0.35.0). No bundle is read (J12: only withdrawn rows).`,
  [[9001, T, [plat.file, app.file]]], [], [poll(9001)], null, `1\t${T}\t${N}\n`);
reconcileCase('a313-reconcile-withdrawn-row-comes-back',
  `Slice 313 section 4, J11, J12 (R-PU17, R-PU24): the platform is indexed, then its row is withdrawn ('deleted'). The list shows the release with an app beside the platform. The reconcile reads the OTHER bundle (the app, J12) and the platform is the candidate with its recorded asset: the row is cleared. The app has no row (slice 314c1 N8): the release goes to the queue.`,
  [[9001, T, [plat.file, app.file]]], [app.file], [poll(9001)], 'deleted', `1\t${T}\t${N}\n`, (c) => c.bundle(T, app));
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
    c.line({ cron: '*/5 * * * *', time: at2, now: at2 }, { status: 200, json: { outcome: 'ok' }, queue_sent: [poll(9001)] });
    c.log.push(gh(api('repositories/500')), gh(listUrl), gh(dl(T, app.file)));
    c.db = rowsQuery + `1\t${T}\t${N}\n` + checksQuery + `acme/joy\tW/"e-joy"\t0\t${at2 + 3600000}\n`;
  } else {
    c.db = rowsQuery + `1\t${T}\tdeleted\n` + checksQuery + `acme/joy\t${N}\t1\t${CRON_AT + 300000}\n`;
  }
  c.write();
};
faultCase('a313-reconcile-fault-keeps-row', false, `Slice 313 Q313-9, J12, J16: the platform is indexed, its row is withdrawn ('deleted'), the list shows an app beside it. The read of the app answers 503. The row fails: no list etag is stored (the list read has no if-none-match next time), the row stays withdrawn, fail_count is 1, next_check_at is now + 5 min (R-PU37 row 3). The run is ok. Nothing is sent.`);
faultCase('a313-reconcile-fault-then-comes-back', true, `Slice 313 Q313-9: as the case before, then a second run 5 min later: the app is readable. The list read has no if-none-match (no etag was stored), the other bundle is read, the row is cleared, fail_count is 0 and the etag is stored. The app has no row (slice 314c1 N8): the release goes to the queue.`);

// ================= slice 314c1: the name of an app with no file prefix (N1 to N11) =================
const RULES_N = 'R-PU6 R-PU14 R-PU19 R-ID2 R-AP68';
const conflict = { status: 409, problem: { type: '/errors/label-conflict' } };
const rec = (log_index, b, prefix, tag, file, more = {}) => ({ log_index, hash: b.hash, group: FORM(prefix), version: tag, url: dl(tag, file), repo: FULL, ...more });
const platRec = (log_index, more) => rec(log_index, plat, '', T, plat.file, more);
const appRec = (log_index, more) => rec(log_index, app, D, T, app.file, more);
const okList = (releases, apps) => ({ status: 200, headers: { 'content-type': 'application/json', 'cache-control': 'max-age=60' }, json: { releases, ...(apps ? { apps } : {}) }, json_len: { releases: releases.length, ...(apps ? { apps: apps.length } : {}) } });
const get = (c, path, exp) => { c.reqs.push({ method: 'GET', path, now: NOW + 1000 }); c.exp.push(exp); c.calls.push('-'); };
const groupPath = (prefix, more = '') => `/v1/releases?group=${encodeURIComponent(FORM(prefix))}${more}`;
const formRows = '@ SELECT r.log_index, n.value, r.url, r.withdrawn FROM releases r JOIN names n ON n.id = r.form ORDER BY r.log_index\n';
const formRow = (i, prefix, tag, file, withdrawn = N) => `${i}\t${FORM(prefix)}\t${dl(tag, file)}\t${withdrawn}\n`;

// The first requests of a case: the POST of the platform and of the app of one release (both files are there). Rows 1 and 2.
const postPair = (c) => {
  c.repo(); c.release(T, [plat.file, app.file]); c.bundle(T, plat); c.bundle(T, app); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, app.file);
  c.post(dl(T, app.file), at(app201(app), 2), 2);
  ingestLog(c, T, app.file, plat.file);
};
const releaseThen = (c, tag, first, second) => { c.release(tag, first); c.put(api(`repos/${FULL}/releases/tags/${tag}`), releaseJson(tag, second), undefined, 2); };

// ---- ingest ----
for (const [name, first, second] of [['a314c1-ingest-app-then-platform', app, plat], ['a314c1-ingest-platform-then-app', plat, app]]) {
  const c = new Case('ingest', name, `${RULES_N} N2 N3`, `Slice 314c1 N2, N3 (design section 3): the ${first === app ? 'app' : 'platform'} is uploaded and indexed alone, then the other file is uploaded and indexed. Both get 201, in any order: the app has the group joy-, the platform has the plain group.${first === app ? ' Before this slice the app took the plain label for ever and the platform got 409.' : ''}`);
  c.repo(); releaseThen(c, T, [first.file], [first.file, second.file]); c.bundle(T, plat); c.bundle(T, app); c.noRocVersion(T);
  const exp = (b) => (b === app ? app201(app) : ok201(plat));
  const pre = (b) => (b === app ? D : '');
  c.post(dl(T, first.file), exp(first), 2);
  ingestLog(c, T, first.file, null);
  c.post(dl(T, second.file), at(exp(second), 2), 2);
  ingestLog(c, T, second.file, first.file);
  c.db = logRows([[1, FORM(pre(first)), T, first.hash], [2, FORM(pre(second)), T, second.hash]]);
  c.write();
}
{
  const c = new Case('ingest', 'a314c1-ingest-app-alone', `${RULES_N} R-AP1 R-AP2 R-AP13 R-AP14 N2 N6 N9`, `Slice 314c1 N2, N6, N9: an app that is alone in its release. Request 1: 201 in joy-. Request 2, the same URL again: 200 with the same row, 1 D1 call, no GitHub read. Requests 3 to 6: the repository, the group, the artifact and the page have the row only in apps, and the status is 200 with an empty releases. Request 7: the plain group has no row.`);
  c.repo(); c.release(T, [app.file]); c.bundle(T, app); c.noRocVersion(T);
  c.post(dl(T, app.file), app201(app), 2);
  ingestLog(c, T, app.file, null);
  c.post(dl(T, app.file), ok200(app201(app)), 1);
  get(c, '/v1/packages/acme/joy/releases', okList([], [appRec(1)]));
  get(c, groupPath(D), okList([], [appRec(1)]));
  const art = okList([], [appRec(1)]); art.json.artifact = { hash: app.hash, kind: 'app' };
  get(c, `/v1/artifacts/${app.hash}`, art);
  get(c, '/v1/releases?after=0', okList([], [appRec(1)]));
  get(c, groupPath(''), okList([]));
  c.db = formRows + formRow(1, D, T, app.file);
  c.write();
}
for (const [name, file1, file2] of [['a314c1-ingest-same-hash-bare-first', app.file, `joy-${app.file}`], ['a314c1-ingest-same-hash-real-first', `joy-${app.file}`, app.file]]) {
  const c = new Case('ingest', name, `${RULES_N} N6`, `Slice 314c1 N6: the same bytes under both names. Request 1: the file ${file1 === app.file ? 'with no prefix' : 'with the prefix joy-'}, 201 in joy-. Request 2: the other name, 200 with the same row and its first URL, 1 D1 call, no GitHub read. One row, one leaf.`);
  c.repo(); c.release(T, [file1]); c.put(dl(T, file1), app.bytes); c.noRocVersion(T);
  const e = app201(app); e.json.release.url = dl(T, file1);
  c.post(dl(T, file1), e, 2);
  ingestLog(c, T, file1, null);
  c.post(dl(T, file2), ok200(e), 1);
  c.db = logRows([[1, FORM(D), T, app.hash]]) + formRows + formRow(1, D, T, file1);
  c.write();
}
{
  const c = new Case('ingest', 'a314c1-ingest-real-after-bare', `${RULES_N} N6`, `Slice 314c1 N6: the app with no prefix is indexed. Then the release gets joy-<another hash>: 409 label-conflict with no GitHub read (the URL gives the label). One leaf.`);
  c.repo(); c.release(T, [app.file]); c.bundle(T, app); c.noRocVersion(T);
  c.post(dl(T, app.file), app201(app), 2);
  ingestLog(c, T, app.file, null);
  c.post(dl(T, `joy-${app2.file}`), conflict, 1);
  c.db = logRows([[1, FORM(D), T, app.hash]]);
  c.write();
}
for (const [name, file1, what] of [['a314c1-ingest-bare-after-real', `joy-${app2.file}`, 'joy-<hash>'], ['a314c1-ingest-another-app', app2.file, 'another app with no prefix']]) {
  const c = new Case('ingest', name, `${RULES_N} N6`, `Slice 314c1 N6: ${what} is indexed, then the file is deleted and an app with no prefix and another hash is uploaded. Its label is joy- too: 409 label-conflict. The kind is known only after the read of the bundle, so the repository, the release and the bundle are read first (design section 5), but no .roc-version, and there is no write. One leaf.`);
  c.repo(); releaseThen(c, T, [file1], [app.file]); c.put(dl(T, file1), app2.bytes); c.bundle(T, app); c.noRocVersion(T);
  const e = app201(app2); e.json.release.url = dl(T, file1);
  c.post(dl(T, file1), e, 2);
  ingestLog(c, T, file1, null);
  c.post(dl(T, app.file), conflict, 1);
  ingestLog(c, T, app.file, null, false);
  c.db = logRows([[1, FORM(D), T, app2.hash]]);
  c.write();
}
{
  const c = new Case('ingest', 'a314c1-ingest-name-occupied', `${RULES_N} N5`, `Slice 314c1 N5: the release has an app with no prefix and joy-<another hash>, and nothing is indexed. Request 1, the URL with no prefix: 422 that names the joy- file (a proposal, TW24), no .roc-version, no write. Request 2, the joy- URL: 201.`);
  const jf = `joy-${app2.file}`;
  c.repo(); c.release(T, [app.file, jf]); c.bundle(T, app); c.put(dl(T, jf), app2.bytes); c.noRocVersion(T);
  c.post(dl(T, app.file), nac(occupied(T, app.file, jf)), 1);
  ingestLog(c, T, app.file, null, false);
  c.post(dl(T, jf), ok201(app2, D), 2);
  ingestLog(c, T, jf, null);
  c.db = logRows([[1, FORM(D), T, app2.hash]]);
  c.write();
}

{
  const c = new Case('ingest', 'a314c1-ingest-occupied-indexed', `${RULES_N} N5 N6`, `Slice 314c1 N5 before N6 (Q-C6): the release has an app with no prefix and joy-<another hash>, and the joy- file is indexed (request 1). Request 2, the URL with no prefix: N5 and N6 both apply, and the answer is the 422 that names the joy- file, not the 409. No .roc-version, no write. One leaf.`);
  const jf = `joy-${app2.file}`;
  c.repo(); c.release(T, [app.file, jf]); c.bundle(T, app); c.put(dl(T, jf), app2.bytes); c.noRocVersion(T);
  c.post(dl(T, jf), ok201(app2, D), 2);
  ingestLog(c, T, jf, null);
  c.post(dl(T, app.file), nac(occupied(T, app.file, jf)), 1);
  ingestLog(c, T, app.file, null, false);
  c.db = logRows([[1, FORM(D), T, app2.hash]]);
  c.write();
}
{
  const c = new Case('ingest', 'a314c1-ingest-package-both-names', `${RULES_N} N2 N6`, `Slice 314c1 N6 (Q-C3): the same package under two names. Request 1: joy-<hash>, 201 in joy-. Request 2: <hash> with no prefix: 201 with the plain label, not a 200 with the row of joy-: that row is not an app. Request 3, the same URL again: 200 with row 2. Request 4: both rows are in releases. (Guard: the same as before this slice.)`);
  const jf = `joy-${pkg.file}`;
  c.repo(); c.release(T, [jf, pkg.file]); c.bundle(T, pkg); c.put(dl(T, jf), pkg.bytes); c.noRocVersion(T);
  c.post(dl(T, jf), ok201(pkg, D), 2);
  ingestLog(c, T, jf, null);
  c.post(dl(T, pkg.file), at(ok201(pkg), 2), 2);
  ingestLog(c, T, pkg.file, null);
  c.post(dl(T, pkg.file), ok200(at(ok201(pkg), 2)), 1);
  get(c, '/v1/packages/acme/joy/releases', { status: 200, json_len: { releases: 2 } });
  c.db = logRows([[1, FORM(D), T, pkg.hash], [2, FORM(), T, pkg.hash]]) + formRows + formRow(1, D, T, jf) + formRow(2, '', T, pkg.file);
  c.write();
}

// ---- publish ----
const pubCase = (name, rules, notes) => {
  const c = new Case('publish', name, `R-PU1 R-PU5 R-PU15 R-PU16 R-RE13 R-AP69 ${rules}`, notes);
  c.settings = '{"AUDIENCE":"https://registry.example","ISSUES_URL":"https://github.com/roc-talon/talon/issues"}';
  c.extra.push(['tokens.json', JSON.stringify({ pub: { base: 'publish', claims: { repository: 'acme/joy', repository_id: '500', repository_owner_id: '50' } } }, null, 1) + '\n']);
  c.put('https://token.actions.githubusercontent.com/.well-known/jwks', '{"keys":[{"$key":"k1","kid":"kid-1","alg":"RS256","use":"sig","x5t":"test"}]}\n');
  return c;
};
const JWKS = gh('https://token.actions.githubusercontent.com/.well-known/jwks');
const factsBody = (b) => ({ json: { url: dl(PT, b.file), compat: [{ nightly: 'nightly-2026-10-31-f7bef6b', target: 'any', result: 'pass', error_digest: null }] }, token: 'pub' });
const compatQuery = '@ SELECT log_index, source, result FROM compat ORDER BY log_index\n';
const viaQuery = '@ SELECT release, via FROM provenance ORDER BY release, via\n';
{
  const c = pubCase('a314c1-publish-app-facts', 'N2 N3', `Slice 314c1, design section 5: the platform of 1.2.0 is indexed (ingest). Then the app of the same release is published with a token and one fact. 201 in joy-. The fact and the oidc provenance are on the row of the app (2), not on the row of the platform (1), also when the label of the URL as sent is the label of the platform.`);
  c.repo(); c.release(PT, [plat.file, app.file]); c.bundle(PT, plat); c.bundle(PT, app); c.noRocVersion(PT);
  c.post(dl(PT, plat.file), ok201(plat, '', PT), 2);
  ingestLog(c, PT, plat.file, app.file);
  c.post(dl(PT, app.file), at(app201(app, PT), 2, ['oidc']), 2, factsBody(app));
  c.log.push(JWKS, gh(api(`repos/${FULL}/releases/tags/${PT}`)), gh(dl(PT, app.file)), gh(dl(PT, plat.file)), gh(`https://raw.githubusercontent.com/${FULL}/${PT}/.roc-version`));
  c.db = logRows([[1, FORM(), PT, plat.hash], [2, FORM(D), PT, app.hash]]) + compatQuery + '2\t1\t0\n' + viaQuery + '1\t3\n2\t0\n';
  c.write();
}
{
  const c = pubCase('a314c1-publish-after-ingest', 'N6 N9', `Slice 314c1: the pair of 1.2.0 is indexed (ingest, rows 1 and 2). The group joy- is read (the answer goes into the cache). Then a publish with a token and one fact of the app URL: 200, the oidc row and the fact are on row 2. The cache of the group joy- is dropped (R-AP69): the next read has both provenance texts. The platform row has no change.`);
  c.repo(); c.release(PT, [plat.file, app.file]); c.bundle(PT, plat); c.bundle(PT, app); c.noRocVersion(PT);
  c.post(dl(PT, plat.file), ok201(plat, '', PT), 2);
  ingestLog(c, PT, plat.file, app.file);
  c.post(dl(PT, app.file), at(app201(app, PT), 2), 2);
  ingestLog(c, PT, app.file, plat.file);
  const row = (provenance) => rec(2, app, D, PT, app.file, { provenance });
  get(c, groupPath(D), okList([], [row(['ingest'])]));
  c.post(dl(PT, app.file), ok200(at(app201(app, PT), 2, ['oidc', 'ingest'])), 2, factsBody(app));
  c.log.push(JWKS);
  c.line({ wait_ms: 300 });
  get(c, groupPath(D), okList([], [row(['oidc', 'ingest'])]));
  c.db = logRows([[1, FORM(), PT, plat.hash], [2, FORM(D), PT, app.hash]]) + compatQuery + '2\t1\t0\n' + viaQuery + '1\t3\n2\t0\n2\t3\n';
  c.write();
}

// ---- webhook ----
const assetJob = (asset) => { const j = job(); j.messages[0].body = { action: 'published', installation_id: 0, repository_id: 500, release_id: 9001, asset }; return j; };
const WN = `${WH_RULES}`;
{
  const c = new Case('webhook', 'a314c1-job-each-of-pair', `${WN} N2 N3`, `Slice 314c1 N2, N3: the two jobs that the job of a pair sends (a313-job-platform-beside-app). Each reads the kinds of the pair, then its own file in full. The platform gets the plain label, the app gets joy-. Both have the provenance 1.`);
  const files = [plat.file, app.file];
  c.repo(); c.releaseById(T, files); c.release(T, files); c.bundle(T, plat); c.bundle(T, app); c.noRocVersion(T);
  for (const f of files) { c.line(assetJob(f), acked); jobLog(c, files, f); }
  c.db = logRows([[1, FORM(), T, plat.hash], [2, FORM(D), T, app.hash]]) + formRows + formRow(1, '', T, plat.file) + formRow(2, D, T, app.file) + viaQuery + '1\t1\n2\t1\n';
  c.write();
}
{
  const c = new Case('webhook', 'a314c1-job-app-alone', `${WN} N2`, `Slice 314c1 N2: the job of a release that has only an app with no prefix: one bundle, so no read of kinds. The row has the label joy- and the real URL.`);
  c.repo(); c.releaseById(T, [app.file]); c.release(T, [app.file]); c.bundle(T, app); c.noRocVersion(T);
  c.line(job(), acked);
  jobLog(c, [], app.file);
  c.db = logRows([[1, FORM(D), T, app.hash]]) + formRows + formRow(1, D, T, app.file);
  c.write();
}
{
  const c = new Case('webhook', 'a314c1-job-real-file-beside-pair', `${WN} N5`, `Slice 314c1 N5: the bare pair (platform, app) and joy-<another app>: the platform and the joy- file are candidates, the bare app is not. 2 messages. (Guard: the same as before this slice.)`);
  const jf = `joy-${app2.file}`;
  c.repo(); c.releaseById(T, [plat.file, app.file, jf]); c.bundle(T, plat); c.bundle(T, app);
  c.line(job(), both(plat.file, jf));
  jobLog(c, [plat.file, app.file], null);
  c.db = logRows([]);
  c.write();
}
{
  const c = new Case('webhook', 'a314c1-job-pair-keeps-and-comes-back', `${WN} N3 N7`, `Slice 314c1 N7: both files of a pair are indexed. Request 3, the job of an edited release: no row changes (without N7 the app row gets asset-replaced, because no file is named joy-<hash>). Then both rows are withdrawn ('edited'). Request 4, the job again: both rows are cleared (R-PU17).`);
  postPair(c);
  const files = [plat.file, app.file];
  c.releaseById(T, files);
  c.line(job(), both(...files)); jobLog(c, files, null);
  c.line({ sql: [`UPDATE releases SET withdrawn = 'edited', withdrawn_at = 1767225640000`] });
  c.line(job('m1'), both(...files)); jobLog(c, files, null);
  c.db = rowsQuery + `1\t${T}\t${N}\n2\t${T}\t${N}\n`;
  c.write();
}
{
  const c = new Case('webhook', 'a314c1-job-app-replaced', `${WN} N6 N7`, `Slice 314c1 N6, N7 (design section 8): the app is indexed, then its file is deleted and another app with no prefix is uploaded. The row becomes asset-replaced. The new app has the same label and another hash: after the read of its bundle, one warn line with the group joy-, no write, acked.`);
  c.repo(); c.release(T, [app.file]); c.bundle(T, app); c.noRocVersion(T);
  c.post(dl(T, app.file), app201(app), 2);
  ingestLog(c, T, app.file, null);
  c.put(api(`repos/${FULL}/releases/tags/${T}`), releaseJson(T, [app2.file]), undefined, 2);
  c.releaseById(T, [app2.file]); c.bundle(T, app2);
  c.line(job(), acked);
  c.log.push(gh(api('repositories/500')), gh(api(`repos/${FULL}/releases/9001`)), gh(api(`repos/${FULL}/releases/tags/${T}`)), gh(dl(T, app2.file)));
  c.logs.push({ level: 'warn', msg: 'index label conflict', repository_id: 500, release_id: 9001, group: FORM(D), version: T });
  c.db = logRows([[1, FORM(D), T, app.hash]]) + rowsQuery + `1\t${T}\tasset-replaced\n`;
  c.write();
}
{
  const c = new Case('webhook', 'a314c1-job-app-in-place-of-platform', `${WN} N2 N6`, `Slice 314c1 design section 8: the platform is indexed, then its file is deleted and an app with no prefix is uploaded. The platform row becomes asset-replaced and keeps the plain label. The app gets its own label joy- (before: a label conflict).`);
  c.repo(); c.release(T, [plat.file]); c.bundle(T, plat); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, null);
  c.put(api(`repos/${FULL}/releases/tags/${T}`), releaseJson(T, [app.file]), undefined, 2);
  c.releaseById(T, [app.file]); c.bundle(T, app);
  c.line(job(), acked);
  jobLog(c, [], app.file);
  c.db = logRows([[1, FORM(), T, plat.hash], [2, FORM(D), T, app.hash]]) + rowsQuery + `1\t${T}\tasset-replaced\n2\t${T}\t${N}\n`;
  c.write();
}

{
  const c = new Case('webhook', 'a314c1-job-occupied-later-comes-back', `${WN} N5 N7`, `Slice 314c1 N5 is for new rows only (Q-C5): both files of a pair are indexed, then joy-<another app> is added to the release. Both rows are withdrawn ('edited'). The job of the release: both rows are cleared, also the row of the bare app. The messages are for the platform and the joy- file.`);
  postPair(c);
  const jf = `joy-${app2.file}`;
  c.releaseById(T, [plat.file, app.file, jf]);
  c.line({ sql: [`UPDATE releases SET withdrawn = 'edited', withdrawn_at = 1767225640000`] });
  c.line(job(), both(plat.file, jf)); jobLog(c, [plat.file, app.file], null);
  c.db = rowsQuery + `1\t${T}\t${N}\n2\t${T}\t${N}\n`;
  c.write();
}

// ---- reconcile ----
const REC_RULES = 'R-PU17 R-PU20 R-PU21 R-PU23 R-PU24 R-PU37';
const cronAt = (time, sent) => [{ cron: '*/5 * * * *', time, now: time }, { status: 200, json: { outcome: 'ok' }, queue_sent: sent }];
{
  const c = new Case('reconcile', 'a314c1-reconcile-two-runs', `${REC_RULES} N7 N8`, `Slice 314c1 N7, N8: both files of a pair are indexed. The first run of the reconcile reads the list (200): no row changes and nothing is sent. The second run, one interval later, reads a list with another etag (200, the same release): the same. No row gets asset-replaced, no bundle is read.`);
  postPair(c);
  const list = listJson([[9001, T, [app.file, plat.file]]]);
  c.put(listUrl, list, listMeta);
  c.put(listUrl, list, { headers: { ...listMeta.headers, etag: 'W/"e-joy2"' }, require: { 'if-none-match': 'W/"e-joy"' } }, 2);
  c.line(...cronAt(CRON_AT, []));
  c.line(...cronAt(CRON_AT + 3600001, []));
  for (let i = 0; i < 2; i++) c.log.push(gh(api('repositories/500')), gh(listUrl));
  c.db = rowsQuery + `1\t${T}\t${N}\n2\t${T}\t${N}\n`;
  c.write();
}
{
  const c = new Case('reconcile', 'a314c1-reconcile-app-comes-back', `${REC_RULES} J12 N7`, `Slice 314c1 N7: both files of a pair are indexed, then the row of the app is withdrawn ('deleted'). The list shows the release with both files. The reconcile reads the other bundle (the platform, J12), not the app: the row of the app is cleared. Nothing is sent.`);
  postPair(c);
  c.put(listUrl, listJson([[9001, T, [plat.file, app.file]]]), listMeta);
  c.line({ sql: [`UPDATE releases SET withdrawn = 'deleted', withdrawn_at = 1767225640000 WHERE log_index = 2`] });
  c.line(...cronAt(CRON_AT, []));
  c.log.push(gh(api('repositories/500')), gh(listUrl), gh(dl(T, plat.file)));
  c.db = rowsQuery + `1\t${T}\t${N}\n2\t${T}\t${N}\n`;
  c.write();
}
{
  const c = new Case('reconcile', 'a314c1-reconcile-rename', `${REC_RULES} R-TP18 N7 N8`, `Slice 314c1 N8: acme/joy has the pair of ${T} (rows 1 and 2) and an app alone in 2.0.0 (row 3). Then the repository has the name acme/fun. The list of acme/fun shows the same releases. The rows are found by version and kind, not by the name in the label: nothing is sent, so no app gets a second leaf under fun-. No row changes.`);
  postPair(c);
  c.release('2.0.0', [app2.file]); c.bundle('2.0.0', app2); c.noRocVersion('2.0.0');
  c.post(dl('2.0.0', app2.file), at(app201(app2, '2.0.0'), 3), 2);
  ingestLog(c, '2.0.0', app2.file, null);
  c.put(api('repositories/500'), repoJson.replace('"name":"joy"', '"name":"fun"').replace('acme/joy', 'acme/fun'));
  const funList = api('repos/acme/fun/releases?per_page=100');
  c.put(funList, listJson([[9002, '2.0.0', [app2.file]], [9001, T, [plat.file, app.file]]]), listMeta);
  c.line(...cronAt(CRON_AT, []));
  c.log.push(gh(api('repositories/500')), gh(funList));
  c.db = rowsQuery + `1\t${T}\t${N}\n2\t${T}\t${N}\n3\t2.0.0\t${N}\n`;
  c.write();
}

{
  const c = new Case('reconcile', 'a314c1-reconcile-app-added', `${REC_RULES} N3 N8`, `Slice 314c1 N8 (Q-C4): the platform is indexed, then an app with no prefix is added to the release. Run 1 sends the release. The job of the app file writes row 2 in joy-. Run 2 reads a list with another etag (200, the same release): nothing is sent, no bundle is read, no row changes.`);
  const files = [plat.file, app.file];
  c.repo(); c.release(T, [plat.file]); c.bundle(T, plat); c.bundle(T, app); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, null);
  c.put(api(`repos/${FULL}/releases/tags/${T}`), releaseJson(T, files), undefined, 2);
  c.releaseById(T, files);
  const list = listJson([[9001, T, files]]);
  c.put(listUrl, list, listMeta);
  c.put(listUrl, list, { headers: { ...listMeta.headers, etag: 'W/"e-joy2"' }, require: { 'if-none-match': 'W/"e-joy"' } }, 2);
  c.line(...cronAt(CRON_AT, [poll(9001)]));
  c.log.push(gh(api('repositories/500')), gh(listUrl));
  c.line(assetJob(app.file), acked); jobLog(c, files, app.file);
  c.line(...cronAt(CRON_AT + 3600001, []));
  c.log.push(gh(api('repositories/500')), gh(listUrl));
  c.db = logRows([[1, FORM(), T, plat.hash], [2, FORM(D), T, app.hash]]) + rowsQuery + `1\t${T}\t${N}\n2\t${T}\t${N}\n`;
  c.write();
}
{
  const c = new Case('reconcile', 'a314c1-reconcile-package-swapped', `${REC_RULES} N6 N8`, `Slice 314c1 N8 (Q-C4): the platform is indexed, then its file is deleted and another platform is uploaded. Run 1: the row becomes asset-replaced and the release is sent, because the kind of the new file is not known. The job reads the bundle: the plain label has another hash, so one warn line with the plain group, no second hash for the label, acked. Run 2, the list is not changed (304): nothing is sent, no bundle is read.`);
  c.repo(); c.release(T, [plat.file]); c.bundle(T, plat); c.noRocVersion(T);
  c.post(dl(T, plat.file), ok201(plat), 2);
  ingestLog(c, T, plat.file, null);
  c.put(api(`repos/${FULL}/releases/tags/${T}`), releaseJson(T, [plat2.file]), undefined, 2);
  c.releaseById(T, [plat2.file]); c.bundle(T, plat2);
  c.put(listUrl, listJson([[9001, T, [plat2.file]]]), listMeta);
  c.put(listUrl, '', { status: 304, headers: { etag: 'W/"e-joy"' }, require: { 'if-none-match': 'W/"e-joy"' } }, 2);
  c.line(...cronAt(CRON_AT, [poll(9001)]));
  c.log.push(gh(api('repositories/500')), gh(listUrl));
  c.line(job(), acked);
  c.log.push(gh(api('repositories/500')), gh(api(`repos/${FULL}/releases/9001`)), gh(api(`repos/${FULL}/releases/tags/${T}`)), gh(dl(T, plat2.file)));
  c.logs.push({ level: 'warn', msg: 'index label conflict', repository_id: 500, release_id: 9001, group: FORM(), version: T });
  c.line(...cronAt(CRON_AT + 3600001, []));
  c.log.push(gh(api('repositories/500')), gh(listUrl));
  c.db = logRows([[1, FORM(), T, plat.hash]]) + rowsQuery + `1\t${T}\tasset-replaced\n`;
  c.write();
}

// ---- reads ----
{
  const c = new Case('reads', 'a314c1-apps-in-answers', 'R-AP1 R-AP2 R-AP13 R-AP14 R-AP3 N9 N10 N11', `Slice 314c1 N9, N11: a pair is indexed (rows 1 and 2) and the app joy-<hash> of 2.0.0 with a real prefix (row 3). The row of the bare app is only in apps. The row of the file with a real prefix stays in releases, also in the same group. The requests: the repository; the plain group; the group joy-; the group joy- after row 2; the artifact of the app; the artifact of the platform; the page after 0; the page after 1.`);
  postPair(c);
  const jf = `joy-${app2.file}`;
  c.release('2.0.0', [jf]); c.put(dl('2.0.0', jf), app2.bytes); c.noRocVersion('2.0.0');
  c.post(dl('2.0.0', jf), at(ok201(app2, D, '2.0.0'), 3), 2);
  ingestLog(c, '2.0.0', jf, null);
  const real = rec(3, app2, D, '2.0.0', jf);
  const aPlat = okList([platRec(1)]); aPlat.json.artifact = { hash: plat.hash, kind: 'platform' };
  const aApp = okList([], [appRec(2)]); aApp.json.artifact = { hash: app.hash, kind: 'app' };
  // R-AP1: the two rows of `releases` are only counted here (the order inside a list is not a rule of this slice).
  get(c, '/v1/packages/acme/joy/releases', { status: 200, json_len: { releases: 2, apps: 1 }, json: { apps: [appRec(2, { kind: 'app' })] } });
  get(c, groupPath(''), okList([platRec(1)]));
  get(c, groupPath(D), okList([real], [appRec(2)]));
  get(c, groupPath(D, '&after=2'), okList([real]));
  get(c, `/v1/artifacts/${app.hash}`, aApp);
  get(c, `/v1/artifacts/${plat.hash}`, aPlat);
  get(c, '/v1/releases?after=0', okList([platRec(1), real], [appRec(2)]));
  get(c, '/v1/releases?after=1', okList([real], [appRec(2)]));
  c.write();
}
{
  const c = new Case('reads', 'a314c1-tag-text', 'R-AP1 R-AP13 N9 N10', `Slice 314c1 N10 (Q-C1): the tag 01.0.0 has the version 1.0.0, so the URL of a row is not its group with the version. A pair is indexed. The platform stays in releases and only the app is in apps.`);
  const O = '01.0.0';
  const fix = (r, b) => ({ ...r, version: '1.0.0', tag: O, url: dl(O, b.file) });
  c.repo(); c.release(O, [plat.file, app.file]); c.bundle(O, plat); c.bundle(O, app); c.noRocVersion(O);
  for (const [b, other, e, i] of [[plat, app, ok201(plat), 1], [app, plat, ok201(app, D), 2]]) {
    const x = at(e, i); x.json.release = fix(x.json.release, b);
    c.post(dl(O, b.file), x, 2); ingestLog(c, O, b.file, other.file);
  }
  const p = { ...platRec(1), version: '1.0.0', url: dl(O, plat.file) }, a = { ...appRec(2), version: '1.0.0', url: dl(O, app.file) };
  get(c, '/v1/packages/acme/joy/releases', okList([p], [a]));
  get(c, groupPath(''), okList([p]));
  get(c, groupPath(D), okList([], [a]));
  c.write();
}
// R-AP14: the last row of a full page is in apps.
const B58 = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';
const nameId = (kind, bytes) => createHash('sha256').update(Buffer.concat([Buffer.from([kind]), Buffer.from(bytes)])).digest().readBigInt64BE(0).toString(); // R-IK2
const textId = (kind, t) => nameId(kind, Buffer.from(t, 'utf8'));
const hashBytes = (h) => { let n = 0n; for (const ch of h) n = n * 58n + BigInt(B58.indexOf(ch)); const out = []; while (n > 0n) { out.unshift(Number(n & 255n)); n >>= 8n; } for (const ch of h) { if (ch === '1') out.unshift(0); else break; } return Buffer.from(out); };
const verCol = (v) => { const [a, b, p] = v.split('.').map(BigInt); return ((a << 48n) + (b << 32n) + (p << 16n) + 65535n - (1n << 63n)).toString(); };
{
  const c = new Case('reads', 'a314c1-page-ends-in-apps', 'R-AP14 N11', `Slice 314c1 N11: 1002 rows. Row 1000 (the last of the first page) and row 1001 are bare apps, the others are packages. The page after 0 has 999 rows in releases and row 1000 in apps: a reader must take the largest log_index of both lists for the next page. The page after 1000 has both lists, the page after 1001 has only row 1002, the page after 1002 is empty.`);
  const g = 'github.com/acme/page/releases/download/{v}/';
  const u = `'https://github.com/acme/page/releases/download/1.0.' || i || '/${app.file}'`;
  const isApp = 'i IN (1000, 1001)';
  const seq = 'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1002)';
  c.extra.push(['seed.sql', [
    `INSERT INTO names (id, kind, value) VALUES (${nameId(1, hashBytes(app.hash))}, 1, X'${hashBytes(app.hash).toString('hex')}'), (${textId(2, g)}, 2, '${g}'), (${textId(2, `${g}page-`)}, 2, '${g}page-');`,
    `${seq} INSERT INTO log (idx, grp, version, hash, time) SELECT i, '${g}' || CASE WHEN ${isApp} THEN 'page-' ELSE '' END, '1.0.' || i, '${app.hash}', 0 FROM n;`,
    `${seq} INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) SELECT i, CASE WHEN ${isApp} THEN ${textId(2, `${g}page-`)} ELSE ${textId(2, g)} END, ((1 << 48) | (i << 16) | 65535) + (-9223372036854775807 - 1), '', ${nameId(1, hashBytes(app.hash))}, NULL, ${u}, NULL, NULL, 1700000000000 + i * 1000, 0, NULL, NULL FROM n;`,
    'INSERT INTO provenance (release, via, claims, time) SELECT log_index, 3, NULL, 0 FROM releases;',
  ].join('\n') + '\n']);
  const row = (i, derived) => ({ log_index: i, version: `1.0.${i}`, group: derived ? `${g}page-` : g });
  get(c, '/v1/releases?after=0', { status: 200, json_len: { releases: 999, apps: 1 }, json_range: { path: 'releases', field: 'log_index', from: 1, to: 999 }, json: { apps: [row(1000, true)] } });
  get(c, '/v1/releases?after=1000', okList([row(1002)], [row(1001, true)]));
  get(c, '/v1/releases?after=1001', okList([row(1002)]));
  get(c, '/v1/releases?after=1002', okList([]));
  c.write();
}

// ---- closure ----
{
  const c = new Case('closure', 'a314c1-closure-apps', 'R-AP17 N9', `Slice 314c1 N9: a pair is indexed. Request 3: the closure of the two hashes: releases has the platform, apps has the app (for tln audit). Request 4: the plain group and the hash of the app: releases has the platform, apps has the app. Request 5: the plain group only: the app is in no list.`);
  postPair(c);
  const ask = (json, exp) => { c.reqs.push({ method: 'POST', path: '/v1/closure', json, now: NOW + 1000 }); c.exp.push(exp); c.calls.push('-'); };
  const group = [{ group: FORM() }];
  const want = (arts, apps) => ({ status: 200, json: { releases: [platRec(1)], ...(apps ? { apps: [appRec(2)] } : {}) }, json_len: { releases: 1, artifacts: arts, ...(apps ? { apps: 1 } : {}) } });
  ask({ groups: [], hashes: [app.hash, plat.hash] }, want(2, true));
  ask({ groups: group, hashes: [app.hash] }, want(2, true));
  ask({ groups: group, hashes: [] }, want(1, false));
  c.write();
}

// ---- yank ----
{
  const c = new Case('yank', 'a314c1-yank-app-of-pair', 'R-YK1 R-YK7 R-AP69 N9', `Slice 314c1: a pair is indexed. The repository and the group joy- are read (they go into the cache). The yank by log index of the row of the app (2): 200 with the record in the group joy-. After it the reads have the yank in apps, and the platform has no yank.`);
  c.settings = '{"AUDIENCE":"https://registry.example","ISSUES_URL":"https://github.com/roc-talon/talon/issues","OPERATOR_KEY":"op-key-7f3a9c1e5b2d4086"}';
  c.extra.push(['tokens.json', JSON.stringify({ a1: { base: 'publish', claims: { repository: 'acme/joy', repository_id: '500', repository_owner_id: '50', event_name: 'workflow_dispatch', ref: 'refs/heads/main', ref_type: 'branch', run_id: '301' } } }, null, 1) + '\n']);
  c.put('https://token.actions.githubusercontent.com/.well-known/jwks', '{"keys":[{"$key":"k1","kid":"kid-1","alg":"RS256","use":"sig","x5t":"test"}]}\n');
  postPair(c);
  const state = (yanked, yank_reason) => {
    const p = { yanked: false, yank_reason: null }, a = { yanked, yank_reason };
    get(c, '/v1/packages/acme/joy/releases', okList([platRec(1, p)], [appRec(2, a)]));
    get(c, groupPath(D), okList([], [appRec(2, a)]));
  };
  state(false, null);
  c.reqs.push({ method: 'PUT', path: '/v1/releases/2/yank', json: { reason: 'broken app' }, token: 'a1', now: NOW + 1000 });
  c.exp.push({ status: 200, json: { release: appRec(2, { yanked: true, yank_reason: 'broken app' }) } }); c.calls.push(2);
  c.log.push(JWKS);
  c.line({ wait_ms: 300 });
  state(true, 'broken app');
  c.db = '@ SELECT log_index, yanked FROM releases ORDER BY log_index\n1\t0\n2\t1\n';
  c.write();
}

// ---- tln move ----
{
  const c = new Case('move', 'a314c1-move-pair', 'R-AP31 R-TP14 R-IK5 N2', `Slice 314c1, design section 5 (newest_sql): a version that has a package and a bare app counts as the package, also when the app has the larger log index. 1: the old name has a package, the newest version of the successor has a pair: 201. 2: the newest version of the old name has a pair, the successor has a package: 201. 3: the successor has only a bare app: the Kind check fails, 422. 4 (Q-C8): the newest version of the successor has only a bare app and an older version has a package: the preference is inside one version only, so the app is compared: 422.`);
  c.settings = '{"AUDIENCE":"https://registry.example"}';
  c.put('https://token.actions.githubusercontent.com/.well-known/jwks', '{"keys":[{"$key":"k1","kid":"kid-1","alg":"RS256","use":"sig","x5t":"test"}]}\n');
  const sql = []; let idx = 0;
  const tm = 1767000000000;
  const repo = (name, id, rows) => {
    const rid = textId(3, name), last = name.split('/')[1];
    sql.push(`INSERT INTO names (id, kind, value) VALUES (${rid}, 3, '${name}');`, `INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time, offer) VALUES (${rid}, ${id}, 10, 0, NULL, ${tm}, ${tm}, NULL);`, `INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed) VALUES (${rid}, NULL, NULL, 1767003600000, 0, 0);`, `INSERT INTO repo_events (repo, seq, action, repository_id_before, repository_id_after, owner_id_before, owner_id_after, successor, claims, time) VALUES (${rid}, 1, 0, NULL, ${id}, NULL, 10, NULL, NULL, ${tm});`);
    for (const [kind, version] of rows) {
      idx++;
      const bytes = createHash('sha256').update(`a314c1-move ${idx}`).digest();
      let n = BigInt(`0x${bytes.toString('hex')}`), h = ''; while (n > 0n) { h = B58[Number(n % 58n)] + h; n /= 58n; }
      const g = `github.com/${name}/releases/download/{v}/${kind === 4 ? `${last}-` : ''}`;
      const aid = nameId(1, bytes);
      sql.push(`INSERT INTO names (id, kind, value) VALUES (${aid}, 1, X'${bytes.toString('hex')}');`, `INSERT OR IGNORE INTO names (id, kind, value) VALUES (${textId(2, g)}, 2, '${g}');`, `INSERT INTO artifacts (artifact, kind, exposes, platform, roc_pin, size) VALUES (${aid}, ${kind === 4 ? APP_KIND : 1}, '${kind === 4 ? '[]' : '["Alpha"]'}', NULL, NULL, 999);`, `INSERT INTO log (idx, grp, version, hash, time) VALUES (${idx}, '${g}', '${version}', '${h}', ${tm});`, `INSERT INTO releases (log_index, form, version, version_text, artifact, repo, url, tag, roc_version, published_at, yanked, withdrawn, withdrawn_at) VALUES (${idx}, ${textId(2, g)}, ${verCol(version)}, '', ${aid}, ${rid}, 'https://github.com/${name}/releases/download/${version}/${h}.tar.zst', '${version}', NULL, 1792497600000, 0, NULL, NULL);`, `INSERT INTO provenance (release, via, claims, time) VALUES (${idx}, 3, NULL, ${tm});`);
    }
  };
  const APP_KIND = 0;
  repo('old/one', 101, [[1, '1.0.0']]); repo('new/one', 201, [[1, '1.0.0'], [1, '1.1.0'], [4, '1.1.0']]);
  repo('old/two', 102, [[1, '1.0.0'], [4, '1.0.0']]); repo('new/two', 202, [[1, '1.0.0']]);
  repo('old/three', 103, [[1, '1.0.0']]); repo('new/three', 203, [[4, '1.0.0']]);
  repo('old/four', 104, [[1, '1.0.0']]); repo('new/four', 204, [[1, '1.0.0'], [4, '1.1.0']]);
  c.extra.push(['seed.sql', sql.join('\n') + '\n']);
  const tokens = {};
  const put = (n, id, exp) => {
    tokens[`t-${n}`] = { base: 'publish', claims: { repository: `new/${n}`, repository_id: String(id), repository_owner_id: '10', event_name: 'workflow_dispatch', ref: 'refs/heads/main', ref_type: 'branch', run_id: `90${id}` } };
    c.line({ method: 'PUT', path: `/v1/packages/old/${n}/successor`, json: { name: `new/${n}` }, token: `t-${n}`, now: NOW }, exp);
  };
  const moved = (n) => ({ status: 201, json: { name: `old/${n}`, state: 'moved', successor: `new/${n}`, state_at: NOW } });
  put('one', 201, moved('one'));
  put('two', 202, moved('two'));
  put('three', 203, { status: 422, problem: { type: '/errors/successor-mismatch', detail: 'the successor new/three fails the Kind check: the newest candidate of the successor is not the same kind as the newest release of the old name' } });
  put('four', 204, { status: 422, problem: { type: '/errors/successor-mismatch', detail: 'the successor new/four fails the Kind check: the newest candidate of the successor is not the same kind as the newest release of the old name' } });
  c.extra.push(['tokens.json', JSON.stringify(tokens, null, 1) + '\n']);
  c.log.push(JWKS);
  c.write();
}

console.log('done');
