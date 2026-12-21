// Tests for install-site/worker.js (docs/install-site.md section 3, "Worker"). Plain node, no dependency, no network.
// Rules : R-IS9 (redirect Worker, Design Q674), R-IS10 (no host other than GitHub).
// Usage: node install-site/test.mjs
const GH = "https://github.com/roc-talon/talon/releases/latest/download/";
const REPO = "https://github.com/roc-talon/talon";
import { readFileSync } from "node:fs";
const FILES = ["install.sh", "install.ps1"];
let pass = 0, fail = 0;
const ok = (m) => { pass++; console.log("ok   " + m); };
const bad = (m, extra) => { fail++; console.log("FAIL " + m + (extra ? " -- " + extra : "")); };
const check = (name, cond, extra) => (cond ? ok(name) : bad(name, extra));

// Time limit for the whole run.
const timer = setTimeout(() => { console.log("FAIL time limit of 30 s"); process.exit(1); }, 30000);

let worker;
try {
  worker = (await import(new URL("./worker.js", import.meta.url).href)).default;
  if (typeof worker?.fetch !== "function") throw new Error("default export has no fetch function");
} catch (e) {
  console.log("FAIL cannot load install-site/worker.js: " + e.message);
  console.log("0 passed, 1 failed");
  process.exit(1);
}

const call = async (url, init = {}) => {
  const res = await worker.fetch(new Request(url, init), {}, {});
  const body = await res.text();
  return { status: res.status, h: res.headers, body };
};
const loc = (r) => r.h.get("location");

// A body that a shell could run: a shebang, or more than a short line of text.
const shortText = (b) => b.length <= 100 && !b.startsWith("#!") && !b.includes("curl") && b.trim().split("\n").length <= 1;

const noStoreNoCookie = (r) => r.h.get("cache-control") === "no-store" && !r.h.has("set-cookie");
const METHODS_BAD = ["POST", "PUT", "DELETE", "PATCH"];
const UNKNOWN = ["/foo", "/install.sh/", "/install.shx", "/Install.sh", "/INSTALL.PS1", "/install.ps1/", "/install", "/install.sh/x", "/x/install.sh", "/index.html"];

// R-IS9 Q674 row 4: exact 302 for both files, empty body, no cache, no cookie.
for (const f of FILES) {
  const r = await call(`https://roc-talon.org/${f}`);
  check(`R-IS9 row 4: GET /${f}: 302 to the exact GitHub URL`, r.status === 302 && loc(r) === GH + f, `${r.status} ${loc(r)}`);
  check(`R-IS9 row 4: GET /${f}: empty body`, r.body === "", JSON.stringify(r.body));
  check(`R-IS9: GET /${f}: cache-control no-store, no set-cookie`, noStoreNoCookie(r));
}

// R-IS9 row 4: the query is ignored.
for (const f of FILES) {
  for (const q of ["?x=1", "?", "?a=b&c=https://evil.example/x.sh", "?url=//evil.example"]) {
    const r = await call(`https://roc-talon.org/${f}${q}`);
    check(`R-IS9 row 4: GET /${f}${q}: query ignored`, r.status === 302 && loc(r) === GH + f, `${r.status} ${loc(r)}`);
  }
}

// R-IS9 row 5 (Q674): "/" is 302 to the repository.
for (const q of ["", "?x=1", "?to=https://evil.example/"]) {
  const r = await call(`https://roc-talon.org/${q}`);
  check(`R-IS9 row 5: GET https://roc-talon.org/${q}: 302 to the repo, empty body, no-store`,
    r.status === 302 && loc(r) === REPO && r.body === "" && noStoreNoCookie(r), `${r.status} ${loc(r)}`);
}

// R-IS9: HEAD is the same as GET (rows 2 to 6).
for (const u of ["https://roc-talon.org/install.sh", "https://roc-talon.org/install.ps1", "https://roc-talon.org/", "https://roc-talon.org/foo",
  "http://roc-talon.org/install.sh", "http://roc-talon.org/", "https://www.roc-talon.org/install.sh", "http://www.roc-talon.org/x?y=1"]) {
  const g = await call(u);
  const h = await call(u, { method: "HEAD" });
  check(`R-IS9: HEAD ${u}: same status, location and cache-control as GET, empty body`,
    h.status === g.status && loc(h) === loc(g) && h.h.get("cache-control") === g.h.get("cache-control") && (g.status >= 400 || h.body === ""),
    `${h.status} ${loc(h)} vs ${g.status} ${loc(g)}`);
}

// R-IS9 row 1 (Q674): other methods are 405 with Allow, a short text, no cache, for every host and path.
{
  const targets = ["https://roc-talon.org/install.sh", "https://roc-talon.org/install.ps1", "https://roc-talon.org/", "https://roc-talon.org/foo",
    "https://www.roc-talon.org/", "https://www.roc-talon.org/install.sh", "http://roc-talon.org/install.sh", "http://www.roc-talon.org/foo", "https://x.workers.dev/install.sh"];
  for (const u of targets) {
    for (const m of METHODS_BAD) {
      const r = await call(u, { method: m, body: "x=1" });
      check(`R-IS9 row 1: ${m} ${u}: 405, Allow: GET, HEAD, short text, no-store, no location`,
        r.status === 405 && r.h.get("allow") === "GET, HEAD" && r.h.get("cache-control") === "no-store" && shortText(r.body) && !r.h.has("location") && !r.h.has("set-cookie"),
        `${r.status} allow=${r.h.get("allow")} loc=${loc(r)} body=${JSON.stringify(r.body)}`);
    }
  }
}

// R-IS9 row 6: other paths are 404 with a short text (path match is exact and case-sensitive).
for (const p of UNKNOWN) {
  const r = await call(`https://roc-talon.org${p}`);
  check(`R-IS9 row 6: GET https://roc-talon.org${p}: 404, short text, no-store, no location`,
    r.status === 404 && r.h.get("cache-control") === "no-store" && shortText(r.body) && !r.h.has("location") && !r.h.has("set-cookie"),
    `${r.status} body=${JSON.stringify(r.body)}`);
}
{
  const r = await call("https://roc-talon.org/install.shx?x=1");
  check("R-IS9 row 6: GET /install.shx?x=1: 404", r.status === 404, String(r.status));
}

// R-IS9 row 3 (Q674): http gives 301 (not 308) to https on the same host and path. The query is dropped. The body is empty.
for (const p of ["/install.sh", "/install.ps1", "/", "/foo", "/install.shx"]) {
  for (const q of ["", "?x=1", "?a=b&c=d"]) {
    for (const m of ["GET", "HEAD"]) {
      const r = await call(`http://roc-talon.org${p}${q}`, { method: m });
      check(`R-IS9 row 3: ${m} http://roc-talon.org${p}${q}: 301 to https, same path, no query, empty body, no-store`,
        r.status === 301 && loc(r) === `https://roc-talon.org${p}` && r.body === "" && noStoreNoCookie(r), `${r.status} ${loc(r)}`);
    }
  }
}

// R-IS9 row 2 (Q674): www, http or https, gives 301 to the apex with the same path. The query is dropped.
for (const scheme of ["http", "https"]) {
  for (const p of ["/", "/install.sh", "/install.ps1", "/foo", "/a/b"]) {
    for (const q of ["", "?x=1"]) {
      const r = await call(`${scheme}://www.roc-talon.org${p}${q}`);
      check(`R-IS9 row 2: GET ${scheme}://www.roc-talon.org${p}${q}: 301 to https://roc-talon.org${p}, empty body, no-store`,
        r.status === 301 && loc(r) === `https://roc-talon.org${p}` && r.body === "" && noStoreNoCookie(r), `${r.status} ${loc(r)}`);
    }
  }
}

// R-IS9: a workers.dev host (or any other host): same rows, no use of the host in a GitHub location.
for (const f of FILES) {
  const r = await call(`https://talon-install.some-account.workers.dev/${f}`);
  check(`R-IS9 row 4: GET workers.dev /${f}: 302 to the same GitHub URL`, r.status === 302 && loc(r) === GH + f && r.body === "", `${r.status} ${loc(r)}`);
  const r2 = await call(`http://talon-install.some-account.workers.dev/${f}?x=1`);
  check(`R-IS9 row 3: GET http workers.dev /${f}: 301 to https on the same host, same path`,
    r2.status === 301 && loc(r2) === `https://talon-install.some-account.workers.dev/${f}`, `${r2.status} ${loc(r2)}`);
}
{
  const r = await call("https://talon-install.some-account.workers.dev/");
  check("R-IS9 row 5: GET workers.dev /: 302 to the repo", r.status === 302 && loc(r) === REPO, `${r.status} ${loc(r)}`);
  const r2 = await call("https://talon-install.some-account.workers.dev/nothing");
  check("R-IS9 row 6: GET workers.dev /nothing: 404", r2.status === 404, String(r2.status));
}
for (const host of ["roc-talon.org", "localhost:8787", "127.0.0.1", "evil.example", "[::1]:8787", "ROC-TALON.ORG"]) {
  const r = await call(`https://${host}/install.sh`);
  check(`R-IS9 row 4: GET https://${host}/install.sh: location is the GitHub URL`, r.status === 302 && loc(r) === GH + "install.sh", `${r.status} ${loc(r)}`);
}

// R-IS9 R-IS10: the location never depends on a header.
{
  const evil = {
    host: "evil.example", "x-forwarded-host": "evil.example", "x-forwarded-proto": "http", "x-forwarded-for": "6.6.6.6",
    "x-original-url": "http://evil.example/x", "x-rewrite-url": "/other", forwarded: "host=evil.example;proto=http",
    referer: "https://evil.example/", origin: "https://evil.example", "user-agent": "curl/8", "accept-language": "de",
    "cf-connecting-ip": "6.6.6.6", cookie: "a=b", authorization: "Bearer x",
  };
  for (const f of FILES) {
    const plain = await call(`https://roc-talon.org/${f}`);
    let r;
    try { r = await call(`https://roc-talon.org/${f}`, { headers: evil }); } catch (e) { r = { status: 0, h: new Headers(), body: String(e) }; }
    check(`R-IS9 R-IS10: GET /${f} with hostile headers: same 302 and location as without`, r.status === 302 && loc(r) === loc(plain) && loc(r) === GH + f, `${r.status} ${loc(r)}`);
    let r2;
    try { r2 = await call(`http://roc-talon.org/${f}`, { headers: evil }); } catch (e) { r2 = { status: 0, h: new Headers(), body: String(e) }; }
    check(`R-IS9 R-IS10: GET http /${f} with hostile headers: 301 to https://roc-talon.org/${f}`, r2.status === 301 && loc(r2) === `https://roc-talon.org/${f}`, `${r2.status} ${loc(r2)}`);
    let r3;
    try { r3 = await call(`https://www.roc-talon.org/${f}`, { headers: evil }); } catch (e) { r3 = { status: 0, h: new Headers(), body: String(e) }; }
    check(`R-IS9 R-IS10: GET https://www /${f} with hostile headers: 301 to https://roc-talon.org/${f}`, r3.status === 301 && loc(r3) === `https://roc-talon.org/${f}`, `${r3.status} ${loc(r3)}`);
  }
  let r4;
  try { r4 = await call("https://roc-talon.org/", { headers: evil }); } catch (e) { r4 = { status: 0, h: new Headers(), body: String(e) }; }
  check("R-IS9 R-IS10: GET / with hostile headers: 302 to the repo", r4.status === 302 && loc(r4) === REPO, `${r4.status} ${loc(r4)}`);
}

// R-IS10: every 302 location is GitHub (the release asset, or the repository).
{
  const urls = [];
  for (const p of ["/install.sh", "/install.ps1", "/"]) for (const q of ["", "?x=1", "?to=https://evil.example/"]) {
    for (const base of ["https://roc-talon.org", "https://talon-install.a.workers.dev", "https://evil.example", "https://localhost:8787"]) urls.push(`${base}${p}${q}`);
  }
  let badLoc = "";
  for (const u of urls) {
    const r = await call(u);
    const want = new URL(u).pathname === "/" ? loc(r) === REPO : !!loc(r)?.startsWith(GH);
    if (r.status !== 302 || !want) badLoc += ` [${u} -> ${r.status} ${loc(r)}]`;
  }
  check(`R-IS10: every 302 location is the GitHub asset or repo (${urls.length} requests)`, badLoc === "", badLoc);
}

// R-IS9: no body that a shell could run, no cache, no cookie, on all answers. Allowed statuses: 301, 302, 404, 405.
{
  const reqs = [];
  for (const base of ["https://roc-talon.org", "http://roc-talon.org", "https://www.roc-talon.org", "http://www.roc-talon.org", "https://x.workers.dev"]) {
    for (const p of ["/install.sh", "/install.ps1", "/", "/install.shx", "/Install.sh", "/install.sh/", "/foo"]) {
      for (const m of ["GET", "HEAD", "POST", "PUT", "DELETE"]) reqs.push([`${base}${p}`, m]);
    }
  }
  let badAns = "";
  for (const [u, m] of reqs) {
    const r = await call(u, { method: m, body: ["POST", "PUT", "DELETE"].includes(m) ? "x" : undefined });
    const redirect = r.status === 301 || r.status === 302;
    const okBody = redirect ? r.body === "" : (r.status === 404 || r.status === 405) && (m === "HEAD" || shortText(r.body));
    if (!okBody || r.h.get("cache-control") !== "no-store" || r.h.has("set-cookie") || ![301, 302, 404, 405].includes(r.status)) {
      badAns += ` [${m} ${u} -> ${r.status} ${JSON.stringify(r.body.slice(0, 40))} cc=${r.h.get("cache-control")}]`;
    }
  }
  check(`R-IS9: all ${reqs.length} answers: status 301/302/404/405, no runnable body, cache-control no-store, no set-cookie`, badAns === "", badAns);
}

// R-IS9 Q674 part 2 (changed 2026-12-21, slice 326: the site Worker takes roc-talon.org/*, so talon-install keeps the two scripts and www): wrangler.toml has exactly the three routes, zone_name roc-talon.org, workers_dev = false.
{
  const toml = readFileSync(new URL("./wrangler.toml", import.meta.url), "utf8").split("\n").filter((l) => !l.trim().startsWith("#")).join("\n");
  const pats = [...toml.matchAll(/pattern\s*=\s*"([^"]*)"/g)].map((m) => m[1]);
  const zones = [...toml.matchAll(/zone_name\s*=\s*"([^"]*)"/g)].map((m) => m[1]);
  check("R-IS9 slice 326: wrangler.toml routes are exactly roc-talon.org/install.sh*, roc-talon.org/install.ps1* and www.roc-talon.org/*",
    pats.length === 3 && pats.includes("roc-talon.org/install.sh*") && pats.includes("roc-talon.org/install.ps1*") && pats.includes("www.roc-talon.org/*"), JSON.stringify(pats));
  check("R-IS9 Q674: wrangler.toml has no wildcard host route (*.roc-talon.org)", !pats.some((p) => p.startsWith("*")), JSON.stringify(pats));
  check("R-IS9 Q674: wrangler.toml zone_name is roc-talon.org for each route", zones.length === 3 && zones.every((z) => z === "roc-talon.org"), JSON.stringify(zones));
  check("R-IS9 Q674: wrangler.toml has workers_dev = false", /^\s*workers_dev\s*=\s*false\s*$/m.test(toml));
}

clearTimeout(timer);
console.log(`${pass} passed, ${fail} failed`);
process.exit(fail === 0 ? 0 : 1);
