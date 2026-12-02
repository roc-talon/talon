#!/usr/bin/env python3
"""roc check main.roc of the newest indexed release of each repo, with release 0.1.0 and with nightly-2026-11-30-67e986d (both downloaded by
research/roc-0.1.0). Own HOME and cache under .tmp/package-channels/home. Nothing of the package is run: check only.
Run in a capped scope. Writes .tmp/package-channels/check.json."""
import json, os, pathlib, subprocess, urllib.request, collections, re
repo = pathlib.Path(__file__).resolve().parents[2]; root = repo / ".tmp/package-channels"
B = {"0.1.0": repo / ".tmp/roc-0.1.0/x86/roc-linux_x86_64-0.1.0/roc",
     "nightly-2026-11-30": repo / ".tmp/roc-0.1.0/nl/x-2026-11-30-67e986d/roc_nightly-linux_x86_64-2026-11-30-67e986d/roc"}
R = json.loads((root / "registry.json").read_text())["releases"]; new = {}
for r in R: new[r["repo"]] = max(new.get(r["repo"], r), r, key=lambda x: x["published_at"])
home = root / "home"; (home / "tmp").mkdir(parents=True, exist_ok=True)
env = {"PATH": "/usr/bin:/bin", "HOME": str(home), "XDG_CACHE_HOME": str(home / "cache"), "XDG_CONFIG_HOME": str(home / "config"), "XDG_DATA_HOME": str(home / "data"),
       "TMPDIR": str(home / "tmp"), "ROC_CACHE_DIR": str(home / "cache/roc")}
def run(b, *a, cwd):
    try: p = subprocess.run([str(b), *a], cwd=cwd, env=env, capture_output=True, text=True, errors="replace", timeout=90)
    except subprocess.TimeoutExpired: return "hang", ""
    return p.returncode, p.stdout + p.stderr
out = {}
for n, r in sorted(new.items()):
    d = root / "unb" / n.replace("/", "_"); d.mkdir(parents=True, exist_ok=True)
    f = d / (r["hash"] + ".tar.zst")
    if not f.exists(): f.write_bytes(urllib.request.urlopen(urllib.request.Request(r["url"], headers={"User-Agent": "research"}), timeout=90).read())
    if not (d / r["hash"] / "main.roc").exists(): print(n, "unbundle", run(B["0.1.0"], "unbundle", f.name, cwd=d)[1][-200:] if True else "")
    m = next(iter(d.glob("*/main.roc")), None)
    out[n] = {"tag": r["tag"]}
    for k, b in B.items():
        if not m: out[n][k] = "no main.roc"; continue
        c, t = run(b, "check", "main.roc", cwd=m.parent)
        e = re.search(r"(\d+) errors?", t)
        out[n][k] = "pass" if c == 0 or (c == 2 and (e is None or e[1] == "0")) else ("hang" if c == "hang" else f"fail {c}")
        out[n][k + " text"] = t[-400:] if out[n][k] != "pass" else ""
    print(n, r["tag"], out[n]["0.1.0"], "|", out[n]["nightly-2026-11-30"], flush=True)
(root / "check.json").write_text(json.dumps(out, indent=1))
for k in B: print(k, collections.Counter(v[k] for v in out.values()))
