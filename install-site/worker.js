// Redirect Worker for roc-talon.org. It serves no file: every answer is a redirect, a 404 or a 405 (R-IS9, Q674).
// The location never depends on the request headers or query (R-IS10).
const GH = "https://github.com/roc-talon/talon";
const FILES = new Set(["/install.sh", "/install.ps1"]);
const h = (extra) => ({ "cache-control": "no-store", ...extra });
const go = (status, location) => new Response(null, { status, headers: h({ location }) });
export default {
  fetch(req) {
    const u = new URL(req.url);
    if (req.method !== "GET" && req.method !== "HEAD")
      return new Response("method not allowed\n", { status: 405, headers: h({ allow: "GET, HEAD" }) });
    // 301, not 308: Windows PowerShell 5.1 does not follow 308.
    if (u.hostname === "www.roc-talon.org") return go(301, "https://roc-talon.org" + u.pathname);
    if (u.protocol === "http:") return go(301, "https://" + u.host + u.pathname);
    if (FILES.has(u.pathname)) return go(302, GH + "/releases/latest/download" + u.pathname);
    if (u.pathname === "/") return go(302, GH);
    return new Response("not found\n", { status: 404, headers: h({}) });
  },
};
