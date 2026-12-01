// Redirect Worker: /install.sh and /install.ps1 go to the newest GitHub release asset.
// The location never depends on the request host, headers or query (R-IS9, R-IS10).
const GH = "https://github.com/roc-talon/talon/releases/latest/download/";
const FILES = new Set(["/install.sh", "/install.ps1"]);
const h = (extra) => ({ "cache-control": "no-store", ...extra });
export default {
  fetch(req) {
    const u = new URL(req.url);
    if (!FILES.has(u.pathname)) return new Response("not found\n", { status: 404, headers: h({}) });
    if (req.method !== "GET" && req.method !== "HEAD")
      return new Response("method not allowed\n", { status: 405, headers: h({ allow: "GET, HEAD" }) });
    if (u.protocol === "http:") {
      u.protocol = "https:";
      u.search = "";
      return new Response(null, { status: 308, headers: h({ location: u.toString() }) });
    }
    return new Response(null, { status: 302, headers: h({ location: GH + u.pathname.slice(1) }) });
  },
};
