// The small parts that need no Roc: copy buttons, the key "/" and the mark that the page is alive.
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

// The copy buttons show when this script runs; they need nothing from the app.
document.documentElement.classList.add("live");

// Boink 0.0.5 does not catch the promise of a view transition that a newer one ended (Back two times, quickly).
// That is not an error: the page did change. Only this message is kept out of the console.
addEventListener("unhandledrejection", (event) => {
  if (event.reason instanceof DOMException && /^Transition was /.test(event.reason.message)) event.preventDefault();
});
