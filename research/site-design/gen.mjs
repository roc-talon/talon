// Writes the static pages from saved registry answers (.tmp/site-data) and the README facts.
// Each function that returns markup is one component for the Boink templates.
// All class names are complete literal strings.
import { readFileSync, writeFileSync } from "node:fs";
import { facets } from "./facet.mjs";

const here = new URL("./", import.meta.url);
const data = new URL("../../.tmp/site-data/", import.meta.url);
const read = (path) => JSON.parse(readFileSync(new URL(path, data), "utf8"));
const NOW = Date.UTC(2026, 11, 19, 12);
const DAY = 86400000;

// ---------- Data ----------

const TARGETS = {
  arm64mac: ["macOS", "macOS, Apple silicon"],
  x64mac: ["macOS", "macOS, Intel"],
  x64musl: ["Linux", "Linux, x64"],
  x64v1musl: ["Linux", "Linux, x64, older processors"],
  arm64musl: ["Linux", "Linux, ARM64"],
  arm64v1musl: ["Linux", "Linux, ARM64, older processors"],
  x64glibc: ["Linux", "Linux, x64, glibc"],
  x64v1glibc: ["Linux", "Linux, x64, glibc, older processors"],
  arm64glibc: ["Linux", "Linux, ARM64, glibc"],
  x64win: ["Windows", "Windows, x64"],
  x64mingw: ["Windows", "Windows, x64, MinGW"],
  x64v1mingw: ["Windows", "Windows, x64, MinGW, older processors"],
  x64openbsd: ["OpenBSD", "OpenBSD, x64"],
  x64v1openbsd: ["OpenBSD", "OpenBSD, x64, older processors"],
  wasm32: ["WebAssembly", "WebAssembly"],
};
const SYSTEMS = ["macOS", "Linux", "Windows", "OpenBSD", "WebAssembly"];

const prefixOf = (url) => url.split("/").at(-1).replace(/[1-9A-HJ-NP-Za-km-z]{43,44}\.tar.*$/, "");
const shownOf = (prefix) => {
  const cut = prefix.replace(/[^A-Za-z0-9]+$/, "");
  return cut.replace(/^roc-(?=.)/, "");
};
const nameOf = (url) => {
  const [owner, repo] = url.replace("https://github.com/", "").split("/");
  const shown = shownOf(prefixOf(url));
  return { owner, repo, shown, full: [owner, repo, shown].filter(Boolean).join("/") };
};

const all = read("releases.json").releases;
const byName = new Map();
for (const r of all) {
  const name = nameOf(r.url);
  const key = name.full.toLowerCase();
  if (!byName.has(key)) byName.set(key, { ...name, releases: [] });
  byName.get(key).releases.push(r);
}
const MOVED = new Map(read("releases.json").repos.filter((r) => r.state === "moved").map((r) => [r.name, r.successor]));
const semver = (v) => v.split("-")[0].split(".").map(Number);
const newer = (a, b) => {
  const [x, y] = [semver(a.version), semver(b.version)];
  return y[0] - x[0] || y[1] - x[1] || y[2] - x[2] || a.version.length - b.version.length;
};
const KIND = { package: "package", platform: "platform", app: "tool" };
const entries = [...byName.values()].map((e) => {
  const live = e.releases.filter((r) => !r.withdrawn && !r.yanked).sort((a, b) => b.published_at - a.published_at);
  const latest = live[0];
  const artifact = read(`art/${latest.hash}.json`).artifact;
  return {
    ...e, latest, artifact,
    kind: KIND[artifact.kind],
    href: `/packages/${e.full}`,
    systems: SYSTEMS.filter((s) => artifact.target_names.some((t) => TARGETS[t][0] === s)),
  };
});
const find = (full) => entries.find((e) => e.full === full);

// ---------- Text ----------

const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"/g, "&quot;");
const plural = (n, one, many = one + "s") => `${n} ${n === 1 ? one : many}`;
const list = (a) => (a.length < 2 ? a.join("") : `${a.slice(0, -1).join(", ")} and ${a.at(-1)}`);
const size = (n) => (n < 1e6 ? `${Math.max(1, Math.round(n / 1000))} kB` : `${(n / 1e6).toFixed(1)} MB`);
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const date = (ms) => { const d = new Date(ms); return `${d.getUTCDate()} ${MONTHS[d.getUTCMonth()]} ${d.getUTCFullYear()}`; };
const iso = (ms) => new Date(ms).toISOString().slice(0, 10);
const age = (ms) => {
  const days = Math.floor((NOW - ms) / DAY);
  if (days < 1) return "today";
  if (days < 2) return "yesterday";
  if (days < 60) return `${days} days ago`;
  return `${Math.floor(days / 30.4)} months ago`;
};
const time = (ms) => `<time datetime="${iso(ms)}" title="${date(ms)}">${age(ms)}</time>`;
// Lets a long name break after / and - only.
const soft = (s) => esc(s).replace(/([/-])/g, "$1<wbr>");

// ---------- Small parts ----------

const poly = (points, paint) => `<polygon class="${paint}" points="${points.map((p) => p.join(",")).join(" ")}"/>`;

// The facet mark. `cls` is the size and place.
const mark = (e, cls) =>
  `<svg class="${cls}" viewBox="0 0 100 100" aria-hidden="true" stroke-width="0.4" stroke-linejoin="round">${facets(e.kind, e.full).map((f) => poly(f.points, f.paint)).join("")}</svg>`;

// One fixed small sign for each kind: feather fan, block, claw.
const KIND_ICON = {
  package: `<svg class="size-4 shrink-0" viewBox="0 0 16 16" aria-hidden="true"><polygon class="fill-beak" points="16,16 0,14 9,11"/><polygon class="fill-wing" points="16,16 2,4 11,7"/><polygon class="fill-feather" points="16,16 11,0 16,5"/></svg>`,
  platform: `<svg class="size-4 shrink-0" viewBox="0 0 16 16" aria-hidden="true"><polygon class="fill-amber" points="4,7 16,0 10,10"/><polygon class="fill-amber-deep" points="0,16 4,7 10,10"/><polygon class="fill-amber-fold" points="16,0 16,16 0,16 10,10"/></svg>`,
  tool: `<svg class="size-4 shrink-0" viewBox="0 0 16 16" aria-hidden="true"><polygon class="fill-tool-mid" points="16,16 16,5 10,9"/><polygon class="fill-tool" points="16,5 8,0 10,9"/><polygon class="fill-tool-light" points="8,0 0,14 10,9"/></svg>`,
};
// On the violet field the shape alone tells the kinds apart.
const KIND_ICON_FIELD = {
  package: `<svg class="size-4 shrink-0 fill-white" viewBox="0 0 16 16" aria-hidden="true"><polygon points="16,16 0,14 9,11"/><polygon points="16,16 2,4 11,7"/><polygon points="16,16 11,0 16,5"/></svg>`,
  platform: `<svg class="size-4 shrink-0 fill-amber" viewBox="0 0 16 16" aria-hidden="true"><polygon points="0,16 4,7 16,0 16,16"/></svg>`,
  tool: `<svg class="size-4 shrink-0 fill-white" viewBox="0 0 16 16" aria-hidden="true"><polygon points="16,16 16,5 8,0 0,14 10,9"/></svg>`,
};
const KIND_WORD = { package: "Package", platform: "Platform", tool: "Tool" };
const kindFact = (e) =>
  e.kind === "package" ? `Package, ${plural(e.artifact.exposed.length, "module")}`
  : e.kind === "platform" ? `Platform for ${list(e.systems)}`
  : "Tool";

const copyLabel = (what) => `<span data-copy-label aria-live="polite">Copy</span><span class="sr-only"> ${what}</span>`;
const copyButton = (text, what) =>
  `<button type="button" data-copy="${esc(text)}" class="btn btn-quiet">${copyLabel(what)}</button>`;

// The one command of a page. Amber copy button.
const command = (text, what) => `<div class="flex items-stretch bg-ink text-white dark:bg-hollow">
  <code class="min-w-0 grow self-center px-5 py-4 font-mono text-sm break-words sm:text-base">${soft(text)}</code>
  <button type="button" data-copy="${esc(text)}" class="btn btn-accent min-h-14 w-24">${copyLabel(what)}</button>
</div>`;

// ---------- Frame ----------

const LOGO = `<svg class="h-9 w-auto" viewBox="39 156 804 620" aria-hidden="true"><polygon class="fill-white" points="235.3,702.1 295.9,774.9 340.4,653.4"/><polygon class="fill-[#d3bfff]" points="235.3,702.1 366.4,518.2 483.2,587.2"/><polygon class="fill-white" points="267.4,157.4 40.4,325.6 483.2,587.2"/><polygon class="fill-[#d3bfff]" points="414.7,450.6 789.8,502.8 483.2,587.2"/><polygon class="fill-white" points="414.7,450.6 841.4,309.4 586.5,474.5"/><polygon class="fill-[#d3bfff]" points="414.7,450.6 697.5,195.2 589.5,392.7"/></svg>`;
const brand = `<a href="/" class="focus-ring-field flex min-h-11 shrink-0 items-center gap-3 font-title text-2xl font-bold text-white">${LOGO}<span>Talon</span></a>`;
// `show` is "inline-flex" or "hidden lg:inline-flex".
const navLink = (href, text, show) => `<a href="${href}" class="${show} focus-ring-field min-h-11 items-center px-3 font-medium text-white underline-offset-6 hover:underline">${text}</a>`;

// The same form on each page; only its size changes. vt-search makes it one moving thing.
const searchForm = (big, q = "") => big
  ? `<form action="/search" method="get" role="search" class="vt-search relative flex h-16 w-full bg-white sm:h-20">
    <label for="q" class="sr-only">Search packages, platforms and tools by name</label>
    <input id="q" name="q" type="search" autofocus autocomplete="off" autocapitalize="none" spellcheck="false" placeholder="Search by name" class="input grow px-5 text-xl sm:px-7 sm:text-2xl">
    <button class="btn btn-accent w-24 font-title text-lg font-bold sm:w-40 sm:text-2xl">Search</button>
  </form>`
  : `<form action="/search" method="get" role="search" class="vt-search order-last flex h-12 w-full bg-white md:order-none md:w-auto md:max-w-2xl md:grow">
    <label for="q" class="sr-only">Search packages, platforms and tools by name</label>
    <input id="q" name="q" type="search" value="${esc(q)}" autocomplete="off" autocapitalize="none" spellcheck="false" placeholder="Search by name" class="input grow px-4 text-lg">
    <button class="btn btn-accent w-24 font-title text-lg font-bold">Search</button>
  </form>`;

const wide = "mx-auto w-full max-w-7xl px-4 sm:px-8";

const topBar = (q) => `<header class="vt-field bg-field">
  <div class="${wide} flex flex-wrap items-center gap-x-6 gap-y-3 py-4">
    ${brand}
    ${searchForm(false, q)}
    <nav aria-label="Site" class="-mr-3 ml-auto flex">${navLink("/search?kind=package", "Packages", "hidden lg:inline-flex")}${navLink("/search?kind=platform", "Platforms", "hidden lg:inline-flex")}${navLink("https://github.com/roc-talon/talon", "GitHub", "inline-flex")}</nav>
  </div>
</header>`;

const footLink = (href, text) => `<a href="${href}" class="focus-ring inline-flex min-h-11 items-center px-3 hover:text-text hover:underline">${text}</a>`;
const footer = `<footer class="mt-auto border-t border-rule">
  <div class="${wide} flex flex-wrap items-center justify-between gap-x-10 gap-y-2 py-8 text-muted">
    <p class="max-w-prose">Talon is not affiliated with or endorsed by the Roc core team.</p>
    <nav aria-label="Project" class="-mx-3 flex flex-wrap">${footLink("https://github.com/roc-talon/talon#readme", "Guide")}${footLink("https://github.com/roc-talon/talon/issues", "Report a problem")}${footLink("https://www.roc-lang.org", "Roc language")}</nav>
  </div>
</footer>`;

const page = (file, title, body) => writeFileSync(new URL(file, here), `<!doctype html>
<html lang="en" class="scheme-light-dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="theme-color" content="#7c38f5" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#2a1458" media="(prefers-color-scheme: dark)">
<link rel="icon" href="../../logo/icons/favicon.svg" type="image/svg+xml">
<link rel="preload" href="fonts/familjen-grotesk-latin-wght-normal.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="site.css">
<script src="site.js" defer></script>
</head>
<body class="flex min-h-dvh flex-col bg-page font-sans text-base text-text antialiased">
<a href="#main" class="sr-only focus:not-sr-only focus:absolute focus:z-50 focus:bg-white focus:p-4 focus:text-ink">Skip to content</a>
${body}
${footer}
</body>
</html>
`);

// ---------- Cards ----------

const grid = "grid gap-4 sm:grid-cols-2 lg:grid-cols-3";
const cardBox = "relative flex min-h-68 w-full flex-col overflow-hidden bg-sheet p-6 sm:min-h-64";

// The description slot has 2 lines. With no description, it says so and gives the module names.
const cardText = (e) => {
  const m = e.artifact.exposed;
  const some = m.slice(0, 4);
  const rest = m.length - some.length;
  const modules = m.length ? ` <span class="text-text">Exposes ${esc(rest ? `${some.join(", ")} and ${rest} more` : list(some))}.</span>` : "";
  const moved = MOVED.get(`${e.owner}/${e.repo}`.toLowerCase());
  return moved ? `Moved to ${soft(moved)}.` : `No description yet.${modules}`;
};
const card = (e, level = "h2") => `<li class="flex">
  <article class="${cardBox} group has-[a:focus-visible]:outline-3 has-[a:focus-visible]:outline-offset-3 has-[a:focus-visible]:outline-link">
    <${level} class="font-title text-2xl leading-7 font-bold"><a href="${e.href}" class="outline-none after:absolute after:inset-0 after:z-10 group-hover:text-link"><span class="block font-sans text-base leading-6 font-normal text-muted">${soft(e.owner)}/</span>${soft(e.repo)}${e.shown ? `/<wbr>${soft(e.shown)}` : ""}</a></${level}>
    <p class="mt-2 line-clamp-2 text-[0.9375rem] leading-6 text-muted">${cardText(e)}</p>
    <div class="mt-auto pt-6 pr-24">
      <p><span class="font-semibold">${esc(e.latest.version)}</span> <span class="text-muted">${time(e.latest.published_at)}</span></p>
      <p class="text-muted">${kindFact(e)}</p>
    </div>
    ${mark(e, "absolute right-0 bottom-0 size-26 origin-bottom-right motion-safe:transition-transform motion-safe:duration-200 motion-safe:group-hover:scale-112")}
  </article>
</li>`;
const cards = (a, level) => `<ul class="${grid}">
${a.map((e) => card(e, level)).join("\n")}
</ul>`;

const skeletonCard = `<li class="flex"><div class="${cardBox} motion-safe:animate-pulse">
    <div class="skeleton my-1 h-4 w-2/5"></div>
    <div class="skeleton my-1 h-5 w-3/4"></div>
    <div class="skeleton mt-3 h-4 w-full"></div>
    <div class="skeleton mt-2 h-4 w-3/5"></div>
    <div class="skeleton mt-auto h-4 w-1/3"></div>
    <div class="skeleton mt-2 mb-1 h-4 w-1/2"></div>
    <svg class="absolute right-0 bottom-0 size-26 fill-hollow" viewBox="0 0 100 100" aria-hidden="true"><polygon points="100,100 0,100 40,30 100,0"/></svg>
</div></li>`;

// ---------- Home ----------

const count = (kind) => entries.filter((e) => e.kind === kind).length;
const recent = [];
for (const e of [...entries].sort((a, b) => b.latest.published_at - a.latest.published_at)) {
  if (recent.length < 6 && !recent.some((r) => r.repo === e.repo)) recent.push(e);
}
// The logo polygons. The beak always ends just above the search field.
const bird = `<svg class="pointer-events-none absolute bottom-2 left-[47%] w-[22rem] max-w-none sm:bottom-3 sm:left-[46%] sm:w-[42rem] lg:left-[36%] lg:w-[64rem]" viewBox="39 156 804 620" aria-hidden="true" stroke-width="0.5" stroke-linejoin="round">
      <polygon class="fill-bird-beak stroke-bird-beak" points="235.3,702.1 295.9,774.9 340.4,653.4"/>
      <polygon class="fill-feather stroke-feather" points="235.3,702.1 366.4,518.2 483.2,587.2"/>
      <polygon class="fill-bird-wing stroke-bird-wing" points="267.4,157.4 40.4,325.6 483.2,587.2"/>
      <polygon class="fill-feather stroke-feather" points="414.7,450.6 789.8,502.8 483.2,587.2"/>
      <polygon class="fill-fold stroke-fold" points="414.7,450.6 841.4,309.4 586.5,474.5"/>
      <polygon class="fill-feather stroke-feather" points="414.7,450.6 697.5,195.2 589.5,392.7"/>
    </svg>`;
const browse = (kind, text) => `<a href="/search?kind=${kind}" class="focus-ring-field inline-flex min-h-11 items-center gap-2 font-medium text-white underline decoration-1 underline-offset-6 hover:decoration-3">${KIND_ICON_FIELD[kind]}${text}</a>`;
const installRow = (system, text) => `<div class="grid items-center bg-sheet md:grid-cols-[11rem_1fr_auto]">
      <h3 class="px-5 pt-4 font-semibold md:py-4">${system}</h3>
      <code class="px-5 py-3 font-mono text-sm break-words lg:text-base">${esc(text).replace(/https:\S+/, `<span class="whitespace-nowrap">$&</span>`)}</code>
      <div class="px-1 pb-2 md:p-2">${copyButton(text, `the ${system} command`)}</div>
    </div>`;

page("home.html", "Talon: packages and platforms for Roc", `<header class="vt-field relative overflow-hidden bg-field">
  <div class="${wide} relative z-10 flex items-center gap-6 py-4">
    ${brand}
    <nav aria-label="Site" class="flex">${navLink("https://github.com/roc-talon/talon#readme", "Guide", "inline-flex")}${navLink("https://github.com/roc-talon/talon", "GitHub", "inline-flex")}</nav>
  </div>
  <div class="${wide} pt-28 pb-10 sm:pt-44 sm:pb-14">
    <div class="relative max-w-4xl">
      <div class="relative">
        ${bird}
        <h1 class="relative pb-7 font-title text-[2.75rem] leading-none font-bold tracking-tight text-white sm:pb-10 sm:text-7xl lg:text-[5.5rem]">Find a Roc<br>package or<br>platform</h1>
      </div>
      ${searchForm(true)}
    </div>
    <div class="mt-5 flex flex-wrap gap-x-4 max-sm:text-sm sm:gap-x-8">${browse("package", `${count("package")} packages`)}${browse("platform", `${count("platform")} platforms`)}${browse("tool", `${count("tool")} tools`)}</div>
  </div>
</header>
<main id="main" class="${wide} py-14 sm:py-20">
  <section aria-labelledby="recent">
    <div class="mb-6 flex flex-wrap items-baseline justify-between gap-x-8 gap-y-1">
      <h2 id="recent" class="font-title text-3xl font-bold">Recently published</h2>
      <a href="/search?sort=newest" class="link inline-flex min-h-11 items-center">All, newest first</a>
    </div>
    ${cards(recent, "h3")}
  </section>
  <section aria-labelledby="install" class="mt-16 sm:mt-24">
    <h2 id="install" class="font-title text-3xl font-bold">Install Talon</h2>
    <p class="mt-2 mb-6 max-w-prose text-lg text-muted">Talon is a community package manager and compiler manager for Roc. Its command is <code class="font-mono text-base text-text">tln</code>.</p>
    <div class="grid gap-1">
    ${installRow("Linux and macOS", "curl -fsSL https://roc-talon.org/install.sh | sh")}
    ${installRow("Windows", "irm https://roc-talon.org/install.ps1 | iex")}
    </div>
  </section>
</main>`);

// ---------- Search ----------

const q = "roc";
const hits = entries.filter((e) => e.full.toLowerCase().includes(q));
// Relevance: the main package of each repository first, then its other packages; newest first in each.
const inRepo = (e) => (e.repo.toLowerCase().includes(q) ? 0 : 1);
const main = new Set();
for (const e of [...hits].sort((a, b) => a.shown.length - b.shown.length)) {
  if (![...main].some((m) => m.repo === e.repo)) main.add(e);
}
hits.sort((a, b) => !main.has(a) - !main.has(b) || inRepo(a) - inRepo(b) || b.latest.published_at - a.latest.published_at);
const FILTERS = [["all", "All"], ["package", "Packages"], ["platform", "Platforms"], ["tool", "Tools"]];
const filterBar = (query, current, n) => `<nav aria-label="Kind" class="-mx-4 flex overflow-x-auto px-4 sm:mx-0 sm:px-0">${FILTERS.map(([kind, text]) => {
  const icon = KIND_ICON[kind] ?? "";
  return kind === current
    ? `<a href="/search?q=${query}&amp;kind=${kind}" aria-current="page" class="btn btn-strong gap-2 focus-visible:-outline-offset-5 focus-visible:outline-on-strong">${text} <span class="font-normal">${n[kind]}</span></a>`
    : `<a href="/search?q=${query}&amp;kind=${kind}" class="btn gap-2 hover:bg-hollow focus-visible:-outline-offset-3">${icon}${text} <span class="font-normal text-muted">${n[kind]}</span></a>`;
}).join("")}</nav>`;
const sortBar = `<nav aria-label="Sort" class="-ml-3 flex items-center lg:-mr-3 lg:ml-0"><span class="px-3 text-muted max-lg:sr-only">Sort by</span>${[["relevance", "Relevance"], ["newest", "Newest"], ["name", "Name"]].map(([s, text], i) => i === 0
  ? `<a href="/search?q=${q}&amp;sort=${s}" aria-current="true" class="focus-ring inline-flex min-h-11 items-center px-3 font-semibold underline decoration-3 underline-offset-8">${text}</a>`
  : `<a href="/search?q=${q}&amp;sort=${s}" class="focus-ring inline-flex min-h-11 items-center px-3 text-muted hover:text-text hover:underline">${text}</a>`).join("")}</nav>`;
const counts = (a) => ({ all: a.length, package: a.filter((e) => e.kind === "package").length, platform: a.filter((e) => e.kind === "platform").length, tool: a.filter((e) => e.kind === "tool").length });
const resultsFrame = (heading, n, body) => `${topBar(q)}
<main id="main" class="${wide} pt-8 pb-16 sm:pt-12">
  <h1 class="font-title text-3xl font-bold sm:text-4xl">${heading}</h1>
  <div class="mt-5 mb-6 flex flex-wrap items-center justify-between gap-x-8 gap-y-2">
    ${filterBar(q, "all", n)}
    ${sortBar}
  </div>
  ${body}
</main>`;
page("search.html", "roc - Talon search", resultsFrame(`${hits.length} results for “${q}”`, counts(hits), `${cards(hits.slice(0, 24))}
  <nav aria-label="Pages" class="mt-10 flex flex-wrap items-center gap-x-6 gap-y-3">
    <a href="/search?q=roc&amp;kind=all&amp;page=2" rel="next" class="btn btn-strong min-h-12 px-6">Next 24</a>
    <p class="text-muted">1 to 24 of ${hits.length}</p>
  </nav>`));
const blank = `<span class="skeleton inline-block h-4 w-4.5 align-middle"></span>`;
page("search-loading.html", "roc - Talon search", resultsFrame(`Searching for “${q}”`, { all: blank, package: blank, platform: blank, tool: blank }, `<p role="status" class="sr-only">Loading results</p>
  <ul aria-hidden="true" class="${grid}">
${Array(9).fill(skeletonCard).join("\n")}
  </ul>`));

const emptyLink = (href, text, more) => `<li class="bg-sheet"><a href="${href}" class="focus-ring flex h-full flex-col gap-1 p-6 hover:bg-hollow"><span class="font-title text-xl font-bold text-link">${text}</span><span class="text-muted">${more}</span></a></li>`;
page("search-empty.html", "graphql - Talon search", `${topBar("graphql")}
<main id="main" class="${wide} pt-8 pb-16 sm:pt-12">
  <h1 class="font-title text-3xl font-bold sm:text-4xl">Nothing found for “graphql”</h1>
  <p class="mt-4 max-w-prose text-lg text-muted">Search looks only at names, because packages have no descriptions yet. Try a shorter word, or one part of the name, such as <a href="/search?q=graph" class="link">graph</a>.</p>
  <ul class="mt-8 grid gap-4 md:grid-cols-3">
    ${emptyLink("/search?kind=package", "Browse packages", `All ${count("package")}, newest first`)}
    ${emptyLink("/search?kind=platform", "Browse platforms", `All ${count("platform")}, newest first`)}
    ${emptyLink("https://github.com/search?q=graphql+language%3ARoc&amp;type=repositories", "Search GitHub", "For Roc code that is not in the registry")}
  </ul>
  <p class="mt-8 max-w-prose text-muted">Is it your package? <a href="https://github.com/roc-talon/talon#for-package-authors-in-github-actions" class="link">Publish it with <code class="font-mono text-[0.9375rem]">tln publish</code></a>.</p>
</main>`);

// ---------- Package ----------

const nightlies = [...new Set(read("tc.json").toolchains.map((t) => t.tag))].filter((t) => /^nightly-.{18}$/.test(t)).sort();
const shortDate = (tag) => date(Date.parse(tag.slice(8, 18))).replace(/ \d{4}$/, "");
const compatOf = (hash) => { try { return read(`compat/${hash}.json`).runs.sort((a, b) => a.from.localeCompare(b.from)); } catch { return []; } };
const RESULT = { pass: "Passed", fail: "Failed", hang: "Failed", crash: "Failed" };
const round2 = (x) => Math.round(x * 100) / 100;
// One row of the test history: the nightlies from left to right. Passed is tall and violet, failed is low and grey.
const strip = (runs) => {
  const w = 100 / nightlies.length;
  return `<svg class="h-6 w-full" viewBox="0 0 100 10" preserveAspectRatio="none" aria-hidden="true"><rect class="fill-rule" x="0" y="9.4" width="100" height="0.6"/>${runs.map((r) => {
    const a = nightlies.indexOf(r.from), b = nightlies.indexOf(r.to);
    const box = `x="${round2(a * w)}" width="${round2((b - a + 1) * w - 0.3)}"`;
    return r.result === "pass" ? `<rect class="fill-wing dark:fill-feather" ${box} y="0" height="10"/>` : `<rect class="fill-muted" ${box} y="7" height="3"/>`;
  }).join("")}</svg>`;
};
const runText = (runs) => runs.length
  ? runs.map((r) => `<span class="block">${RESULT[r.result]} ${r.from === r.to ? shortDate(r.from) : `${shortDate(r.from)} to ${shortDate(r.to)}`}</span>`).join("")
  : `<span class="text-muted">Not tested yet</span>`;

// An empty sheet with a folded corner: the one look of all missing content.
const stub = (title, text) => `<div class="relative overflow-hidden bg-sheet p-6 pr-20 sm:p-8 sm:pr-28">
      <svg class="absolute top-0 right-0 size-14 sm:size-20" viewBox="0 0 80 80" aria-hidden="true"><polygon class="fill-page" points="0,0 80,0 80,80"/><polygon class="fill-hollow" points="0,0 80,80 22,62"/><polygon class="fill-rule" points="0,0 22,62 6,50"/></svg>
      <p class="font-title text-xl font-bold">${title}</p>
      <p class="mt-1 max-w-prose text-muted">${text}</p>
    </div>`;
const section = (id, title, body) => `<section id="${id}" aria-labelledby="${id}-title" class="scroll-mt-16 pt-12">
    <h2 id="${id}-title" class="mb-5 font-title text-3xl font-bold">${title}</h2>
    ${body}
  </section>`;
const fact = (term, body) => `<div class="border-t border-rule py-4"><dt class="text-sm text-muted">${term}</dt><dd class="mt-0.5 break-words">${body}</dd></div>`;
const miniRow = (name, extra, href, kind) => `<li class="border-t border-rule first:border-t-0"><a href="${href}" class="focus-ring flex min-h-14 items-center gap-x-3 px-5 py-3 hover:bg-hollow">${KIND_ICON[kind]}<span class="min-w-0 font-semibold break-words">${soft(name)}</span><span class="ml-auto text-muted">${extra}</span></a></li>`;

const installOf = (e) =>
  e.kind === "platform" ? `tln add --platform ${e.full}`
  : e.kind === "tool" ? `tln tool install ${e.full}`
  : `tln add ${e.full}`;

function packagePage(file, full) {
  const e = find(full);
  const a = e.artifact;
  const repoUrl = `https://github.com/${e.owner}/${e.repo}`;
  const releases = [...e.releases].sort(newer);
  const siblings = entries.filter((x) => x.owner === e.owner && x.repo === e.repo && x !== e).sort((x, y) => x.full.localeCompare(y.full));
  const groups = new Set(e.releases.map((r) => r.group));
  const users = entries.filter((x) => x !== e && x.artifact.deps.some((d) => groups.has(d.group))).sort((x, y) => x.full.localeCompare(y.full));
  const alias = e.kind === "platform" ? "pf" : (e.shown || e.repo).replace(/^roc-/, "").replace(/-/g, "_");
  const entry = `${alias}: ${e.kind === "platform" ? "platform " : ""}"${e.latest.url}",`;
  const tabs = [["overview", "Overview", ""], ...(a.exposed.length ? [["modules", "Modules", a.exposed.length]] : []), ["dependencies", "Dependencies", a.deps.length], ["versions", "Versions", releases.length], ["compatibility", "Compatibility", ""]];
  const lastTested = releases.find((r) => compatOf(r.hash).length);
  const verdict = compatOf(e.latest.hash).length ? "" : `<p class="mb-5 max-w-prose text-muted">${e.latest.version} is not tested yet.${lastTested ? ` The newest tested release is ${lastTested.version}.` : ""}</p>`;
  const state = (r) => r.yanked ? "Yanked" : r.withdrawn ? "Withdrawn" : "";
  const key = (text, cls, rect) => `<span class="inline-flex items-center gap-2"><svg class="h-4 w-5 ${cls}" viewBox="0 0 20 16" aria-hidden="true">${rect}</svg>${text}</span>`;

  page(file, `${e.full} - Talon`, `${topBar("")}
<main id="main">
  <div class="relative overflow-hidden bg-sheet">
    ${mark(e, "absolute right-0 bottom-0 size-28 sm:size-44 lg:size-80")}
    <div class="${wide} relative pt-8 pb-10 sm:pt-12">
      <div class="max-w-4xl lg:pr-16">
        <p><a href="/search?q=${esc(e.owner)}" class="focus-ring inline-flex min-h-11 items-center text-lg text-muted underline-offset-4 hover:underline sm:text-xl">${esc(e.owner)}/</a></p>
        <h1 class="font-title text-[2.5rem] leading-none font-bold tracking-tight sm:text-7xl">${soft(e.repo)}${e.shown ? `/<wbr>${soft(e.shown)}` : ""}</h1>
        <p class="mt-5 flex flex-wrap items-center gap-x-4 gap-y-1 text-lg sm:pr-48"><span class="inline-flex items-center gap-2 font-semibold">${KIND_ICON[e.kind]}${KIND_WORD[e.kind]}</span><span>${esc(e.latest.version)}</span><span class="text-muted">published ${time(e.latest.published_at)}</span></p>
      </div>
      <div class="mt-8 max-w-lg max-sm:pb-20 lg:max-w-2xl">${command(installOf(e), "the install command")}</div>
    </div>
  </div>
  <nav aria-label="On this page" class="sticky top-0 z-20 border-b border-rule bg-page">
    <div class="${wide}"><ul class="-mx-4 flex overflow-x-auto">${tabs.map(([id, text, n]) => `<li class="shrink-0"><a href="#${id}" class="focus-ring inline-flex min-h-13 items-center gap-2 px-4 font-semibold underline-offset-8 hover:underline hover:decoration-3 focus-visible:-outline-offset-4">${text}${n === "" ? "" : ` <span class="font-normal text-muted">${n}</span>`}</a></li>`).join("")}</ul></div>
  </nav>
  <div class="${wide} grid gap-x-16 pb-20 lg:grid-cols-[minmax(0,1fr)_19rem]">
  <div class="min-w-0">
  ${section("overview", "Overview", `<div class="grid gap-4">
    ${stub("No description yet", `The registry does not hold descriptions or READMEs yet. Read the <a href="${repoUrl}#readme" class="link">README on GitHub</a>.`)}
    ${stub("No examples yet", "Examples from the package author will be shown here.")}
    </div>
    ${e.kind === "tool" ? "" : `<h3 class="mt-10 mb-2 font-title text-xl font-bold">In the app header</h3>
    <p class="mb-4 max-w-prose text-muted">The command writes this line for you.</p>
    <div class="flex flex-col items-start bg-sheet sm:flex-row"><pre class="w-full min-w-0 grow px-5 py-4 font-mono text-sm leading-6 break-all whitespace-pre-wrap">${esc(entry)}</pre><div class="p-1">${copyButton(entry, "the header line")}</div></div>`}`)}
  ${a.exposed.length ? section("modules", "Modules", `<ul class="grid grid-cols-2 gap-1 sm:grid-cols-3">${a.exposed.map((m) => `<li class="bg-sheet px-4 py-3 font-mono text-[0.9375rem] break-words">${esc(m)}</li>`).join("")}</ul>`) : ""}
  ${section("dependencies", "Dependencies", `${a.deps.length ? `<ul class="bg-sheet">${a.deps.map((d) => { const n = nameOf(d.url); return miniRow(n.full, esc(d.version), `/packages/${n.full}`, find(n.full)?.kind ?? "package"); }).join("")}</ul>` : `<p class="text-muted">None.</p>`}
    <h3 class="mt-10 mb-4 font-title text-xl font-bold">Used by</h3>
    ${users.length ? `<ul class="bg-sheet">${users.slice(0, 8).map((u) => miniRow(u.full, esc(u.latest.version), u.href, u.kind)).join("")}</ul>` : `<p class="text-muted">No package in the registry uses it yet.</p>`}`)}
  ${section("versions", "Versions", `<table class="w-full bg-sheet text-left">
      <thead class="text-sm text-muted"><tr><th scope="col" class="px-5 pt-4 pb-2 font-normal">Version</th><th scope="col" class="px-3 pt-4 pb-2 font-normal sm:px-5">Published</th><th scope="col" class="px-5 pt-4 pb-2 text-right font-normal"><span class="sr-only">File</span></th></tr></thead>
      <tbody>${releases.map((r) => `<tr class="border-t border-rule"><th scope="row" class="py-3 pl-5 font-semibold">${state(r) ? `<span class="font-normal text-muted line-through">${esc(r.version)}</span> <span class="inline-block bg-hollow px-2 text-sm font-semibold">${state(r)}</span>` : esc(r.version)}</th><td class="px-3 py-3 whitespace-nowrap text-muted sm:px-5"><time datetime="${iso(r.published_at)}">${date(r.published_at)}</time></td><td class="px-2 text-right"><a href="${esc(r.url)}" class="link inline-flex min-h-11 items-center px-3">Download<span class="sr-only"> ${esc(r.version)}</span></a></td></tr>`).join("")}</tbody>
    </table>`)}
  ${section("compatibility", "Compatibility", !lastTested ? stub("No test results yet", "A bot tests releases on the Roc nightly compilers. It has not tested this one.") : `${verdict}
    <table class="block w-full bg-sheet text-left sm:table">
      <caption class="sr-only">Test results of each release on the Roc nightly compilers</caption>
      <thead class="block text-sm text-muted sm:table-header-group"><tr class="flex sm:table-row"><th scope="col" class="hidden px-5 pt-4 pb-2 font-normal sm:table-cell">Version</th><th scope="col" class="block w-full px-5 pt-4 pb-2 font-normal sm:table-cell sm:w-1/2"><span class="flex justify-between"><span>${shortDate(nightlies[0])}</span><span>Roc nightlies</span><span>${shortDate(nightlies.at(-1))}</span></span></th><th scope="col" class="hidden px-5 pt-4 pb-2 font-normal sm:table-cell">Result</th></tr></thead>
      <tbody class="block sm:table-row-group">${releases.filter((r) => !state(r)).map((r) => { const runs = compatOf(r.hash); return `<tr class="grid grid-cols-[5rem_1fr] border-t border-rule px-5 py-3 sm:table-row sm:p-0"><th scope="row" class="font-semibold whitespace-nowrap sm:px-5 sm:py-3">${esc(r.version)}</th><td class="order-last col-span-2 pt-2 sm:px-5 sm:py-3 sm:align-middle">${strip(runs)}</td><td class="text-[0.9375rem] whitespace-nowrap sm:px-5 sm:py-3">${runText(runs)}</td></tr>`; }).join("")}</tbody>
    </table>
    <p class="mt-4 flex flex-wrap gap-x-6 gap-y-1 text-[0.9375rem] text-muted">${key("Passed", "fill-wing dark:fill-feather", `<rect width="20" height="16"/>`)}${key("Failed", "fill-muted", `<rect y="11" width="20" height="5"/>`)}${key("Not tested", "fill-rule", `<rect y="15" width="20" height="1"/>`)}</p>`)}
  </div>
  <aside aria-label="Facts" class="pt-12 lg:pt-14">
    <dl>
      ${fact("Repository", `<a href="${repoUrl}" class="link">${soft(`${e.owner}/${e.repo}`)}</a>`)}
      ${a.target_names.length ? fact("Runs on", `<ul>${a.target_names.map((t) => TARGETS[t]).sort((x, y) => SYSTEMS.indexOf(x[0]) - SYSTEMS.indexOf(y[0]) || x[1].localeCompare(y[1])).map((t) => t[1]).map((t) => `<li>${t}</li>`).join("")}</ul>`) : ""}
      ${fact("Size", size(a.size))}
      ${fact("Content hash", `<code class="font-mono text-sm break-all">${a.hash}</code><div class="-ml-4">${copyButton(a.hash, "the content hash")}</div>`)}
      ${fact("Download", `<a href="${esc(e.latest.url)}" class="link">${esc(e.latest.version)} (.tar.zst)</a>`)}
      ${fact("License", `<span class="text-muted">Not known yet</span>`)}
      ${fact("Downloads", `<span class="text-muted">Not counted yet</span>`)}
      ${siblings.length ? fact("In the same repository", `<ul class="grid sm:grid-cols-2 lg:grid-cols-1">${siblings.map((s) => `<li><a href="${s.href}" class="focus-ring flex min-h-11 items-center gap-2 hover:text-link hover:underline">${KIND_ICON[s.kind]}<span>${soft(s.shown || s.repo)}</span></a></li>`).join("")}</ul>`) : ""}
    </dl>
  </aside>
  </div>
</main>`);
}
packagePage("package.html", "lukewilliamboswell/roc-parser");
packagePage("platform.html", "roc-lang/basic-cli");
packagePage("tool.html", "Karakatiza666/roc-boink/boink");
packagePage("package-withdrawn.html", "roc-lang/path");

// ---------- Not found ----------

page("notfound.html", "Not found - Talon", `${topBar("")}
<main id="main" class="relative flex grow overflow-hidden">
  ${mark({ kind: "package", full: "roc-lang/unicode" }, "absolute right-0 bottom-0 size-64 sm:size-[32rem]")}
  <div class="${wide} relative pt-12 pb-64 sm:pt-20 sm:pb-72">
    <h1 class="max-w-2xl font-title text-5xl leading-none text-balance font-bold tracking-tight sm:text-7xl">This page does not exist</h1>
    <p class="mt-6 max-w-md text-lg text-muted">The package may have a new name, or it is not in the registry. Search for a part of its name, or go to the <a href="/" class="link">home page</a>.</p>
  </div>
</main>`);
console.log(counts(entries), hits.length, recent.map((e) => e.full));
