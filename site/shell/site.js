// The small parts that need no Roc: copy buttons, the key "/", the load of a new version and the mark that the page is alive.
document.addEventListener("click", async (event) => {
  const button = event.target.closest("[data-copy]");
  if (!button || button.dataset.busy) return;
  const label = button.querySelector("[data-copy-label]");
  const before = label.textContent;
  button.dataset.busy = "1";
  try {
    await navigator.clipboard.writeText(button.dataset.copy);
    label.textContent = "Copied";
  } catch {
    label.textContent = "Not copied";
  }
  setTimeout(() => { label.textContent = before; delete button.dataset.busy; }, 1600);
});

document.addEventListener("keydown", (event) => {
  if (event.key !== "/" || event.ctrlKey || event.metaKey || event.altKey) return;
  if (event.target.closest("input, textarea, select, [contenteditable]")) return;
  const field = document.getElementById("q");
  if (!field) return;
  event.preventDefault();
  field.focus();
  field.select();
});

// Slice 341, S-114: the tab cannot read an answer of the server. `reload` asks the server, also for a URL with a `#`.
document.addEventListener("click", (event) => {
  if (event.target.closest("[data-reload]")) location.reload();
});
// The page has the same module, so this import only waits for the mount. The timer: the router changes the URL first (S-116).
import("/_boink/boot.js").then(() => {
  window.app.onPort("reload", () => setTimeout(() => location.reload()));
  // Slice 342, S-124: the README came after the page. Go to the part that the URL names. The app does not know the `#` of a first load.
  window.app.onPort("readme", () => setTimeout(() => {
    if (!location.hash.startsWith("#readme-")) return;
    try {
      document.getElementById(decodeURIComponent(location.hash.slice(1)))?.scrollIntoView({ behavior: "instant" });
    } catch {} // The URL has a bad `%`.
  }));
}, () => {});

// S-115: when the browser blocks the storage, `window.sessionStorage` throws, and Boink 0.0.7 then never answers a read: the page
// would load for ever. An object that throws at the read gives the error that Boink handles. This script runs before the app.
try {
  window.sessionStorage;
} catch (error) {
  Object.defineProperty(window, "sessionStorage", { value: new Proxy({}, { get() { throw error; } }) });
}

// The copy buttons show when this script runs; they need nothing from the app.
document.documentElement.classList.add("live");
