// Tests for install-site/worker.js (docs/install-site.md section 3, "Worker"). Plain node, no dependency, no network.
// Rules : R-IS9 (redirect Worker), R-IS10 (no host other than GitHub).
// Usage: node install-site/test.mjs
const GH = "https://github.com/roc-talon/talon/releases/latest/download/";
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

// R-IS9: exact 302 for both files, empty body, no cache, no cookie.
for (const f of FILES) {
  const r = await call(`https://roc-talon.org/${f}`);
  check(`GET /${f}: 302 to the exact GitHub URL`, r.status === 302 && loc(r) === GH + f, `${r.status} ${loc(r)}`);
  check(`GET /${f}: empty body`, r.body === "", JSON.stringify(r.body));
  check(`GET /${f}: cache-control no-store, no set-cookie`, r.h.get("cache-control") === "no-store" && !r.h.has("set-cookie"));
}

// R-IS9: the query is ignored.
for (const f of FILES) {
  for (const q of ["?x=1", "?", "?a=b&c=https://evil.example/x.sh", "?url=//evil.example"]) {
    const r = await call(`https://roc-talon.org/${f}${q}`);
    check(`GET /${f}${q}: query ignored`, r.status === 302 && loc(r) === GH + f, `${r.status} ${loc(r)}`);
  }
}

// R-IS9: HEAD is the same as GET.
for (const f of FILES) {
  const g = await call(`https://roc-talon.org/${f}`);
  const h = await call(`https://roc-talon.org/${f}`, { method: "HEAD" });
  check(`HEAD /${f}: same status, location and cache-control as GET`,
    h.status === g.status && loc(h) === loc(g) && h.h.get("cache-control") === g.h.get("cache-control") && h.body === "",
    `${h.status} ${loc(h)}`);
}

// R-IS9: other methods are 405 with Allow, a short text, no cache.
for (const f of FILES) {
  for (const m of ["POST", "PUT", "DELETE", "PATCH"]) {
    const r = await call(`https://roc-talon.org/${f}`, { method: m, body: "x=1" });
    check(`${m} /${f}: 405, Allow: GET, HEAD, short text, no-store`,
      r.status === 405 && r.h.get("allow") === "GET, HEAD" && r.h.get("cache-control") === "no-store" && shortText(r.body) && !r.h.has("location"),
      `${r.status} allow=${r.h.get("allow")} body=${JSON.stringify(r.body)}`);
  }
}

// R-IS9: other paths are 404 with a short text (path match is exact and case-sensitive).
for (const p of ["/", "/install.sh/", "/install.shx", "/Install.sh", "/INSTALL.PS1", "/install.ps1/", "/install", "/foo", "/install.sh/x", "/x/install.sh"]) {
  const r = await call(`https://roc-talon.org${p}`);
  check(`GET ${p}: 404, short text, no-store, no location`,
    r.status === 404 && r.h.get("cache-control") === "no-store" && shortText(r.body) && !r.h.has("location") && !r.h.has("set-cookie"),
    `${r.status} body=${JSON.stringify(r.body)}`);
}
{
  const r = await call("https://roc-talon.org/install.shx?x=1");
  check("GET /install.shx?x=1: 404", r.status === 404, String(r.status));
}

// R-IS9: http gives 308 to https on the same path. The query is dropped. The body is empty.
for (const f of FILES) {
  for (const q of ["", "?x=1", "?a=b&c=d"]) {
    for (const m of ["GET", "HEAD"]) {
      const r = await call(`http://roc-talon.org/${f}${q}`, { method: m });
      check(`${m} http://roc-talon.org/${f}${q}: 308 to https, same path, no query, empty body, no-store`,
        r.status === 308 && loc(r) === `https://roc-talon.org/${f}` && r.body === "" && r.h.get("cache-control") === "no-store" && !r.h.has("set-cookie"),
        `${r.status} ${loc(r)}`);
    }
  }
}
{
  const r = await call("http://roc-talon.org/foo");
  check("GET http://roc-talon.org/foo: 404, not a redirect", r.status === 404 && !r.h.has("location"), String(r.status));
}

// R-IS9: the host is irrelevant. A workers.dev host gives the same answers.
for (const f of FILES) {
  const r = await call(`https://talon-install.some-account.workers.dev/${f}`);
  check(`GET workers.dev /${f}: 302 to the same GitHub URL`, r.status === 302 && loc(r) === GH + f && r.body === "", `${r.status} ${loc(r)}`);
  const r2 = await call(`http://talon-install.some-account.workers.dev/${f}?x=1`);
  check(`GET http workers.dev /${f}: 308 to https on the same host, same path`,
    r2.status === 308 && loc(r2) === `https://talon-install.some-account.workers.dev/${f}`, `${r2.status} ${loc(r2)}`);
}
{
  const r = await call("https://talon-install.some-account.workers.dev/");
  check("GET workers.dev /: 404", r.status === 404, String(r.status));
}
for (const host of ["roc-talon.org", "www.roc-talon.org", "localhost:8787", "127.0.0.1", "evil.example", "[::1]:8787", "ROC-TALON.ORG"]) {
  const r = await call(`https://${host}/install.sh`);
  check(`GET https://${host}/install.sh: location is the GitHub URL`, r.status === 302 && loc(r) === GH + "install.sh", `${r.status} ${loc(r)}`);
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
    check(`GET /${f} with hostile headers: same 302 and location as without`, r.status === 302 && loc(r) === loc(plain) && loc(r) === GH + f, `${r.status} ${loc(r)}`);
    let r2;
    try { r2 = await call(`http://roc-talon.org/${f}`, { headers: evil }); } catch (e) { r2 = { status: 0, h: new Headers(), body: String(e) }; }
    check(`GET http /${f} with hostile headers: 308 to https://roc-talon.org/${f}`, r2.status === 308 && loc(r2) === `https://roc-talon.org/${f}`, `${r2.status} ${loc(r2)}`);
  }
}

// R-IS10: no 302 location goes to a host other than GitHub.
{
  const urls = [];
  for (const f of FILES) for (const q of ["", "?x=1", "?to=https://evil.example/"]) {
    for (const base of ["https://roc-talon.org", "https://talon-install.a.workers.dev", "https://evil.example", "https://localhost:8787"]) urls.push(`${base}/${f}${q}`);
  }
  let badLoc = "";
  for (const u of urls) {
    const r = await call(u);
    if (r.status !== 302 || !loc(r)?.startsWith("https://github.com/roc-talon/talon/releases/latest/download/")) badLoc += ` [${u} -> ${r.status} ${loc(r)}]`;
  }
  check(`every 302 location starts with ${GH} (${urls.length} requests)`, badLoc === "", badLoc);
}

// R-IS9: no body that a shell could run, no cache, no cookie, on all answers.
{
  const reqs = [];
  for (const base of ["https://roc-talon.org", "http://roc-talon.org", "https://x.workers.dev"]) {
    for (const p of ["/install.sh", "/install.ps1", "/", "/install.shx", "/Install.sh", "/install.sh/"]) {
      for (const m of ["GET", "HEAD", "POST"]) reqs.push([`${base}${p}`, m]);
    }
  }
  let badAns = "";
  for (const [u, m] of reqs) {
    const r = await call(u, { method: m, body: m === "POST" ? "x" : undefined });
    const redirect = r.status === 302 || r.status === 308;
    const okBody = redirect ? r.body === "" : (r.status === 404 || r.status === 405) && (m === "HEAD" || shortText(r.body));
    if (!okBody || r.h.get("cache-control") !== "no-store" || r.h.has("set-cookie") || ![302, 308, 404, 405].includes(r.status)) {
      badAns += ` [${m} ${u} -> ${r.status} ${JSON.stringify(r.body.slice(0, 40))} cc=${r.h.get("cache-control")}]`;
    }
  }
  check(`all ${reqs.length} answers: no runnable body, cache-control no-store, no set-cookie`, badAns === "", badAns);
}

clearTimeout(timer);
console.log(`${pass} passed, ${fail} failed`);
process.exit(fail === 0 ? 0 : 1);
