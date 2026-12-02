#!/usr/bin/env python3
"""Full-text check of the release notes on the cached pages: which releases since 2026-06-15 name a nightly or the Roc release 0.1.0."""
import pathlib, re, html as H, collections, json
root = pathlib.Path(__file__).resolve().parents[2] / ".tmp/package-channels"
SKIP = {"roc-lang/nightlies", "roc-lang/roc", "lukewilliamboswell/roc-fuzz", "karakatiza666/roc-reify-nightlies"}  # roc-fuzz = roc-star (renamed)
tot = named = 0; rel = []; new = {}; newn = 0; forms = collections.Counter(); pre_n = pre_t = 0
for repo in (root / "repos.txt").read_text().split():
    if repo in SKIP: continue
    seen = set()
    for f in sorted((root / "html").glob(re.sub(r"[^A-Za-z0-9._-]+", "__", repo + "/releases?page=") + "*")):
        for s in re.split(r'data-release-anchor="', f.read_text())[1:]:
            m = re.search(r"/releases/tag/([^\"?#]+)\"", s); t = re.search(r'datetime="([^"]+)"', s)
            if not m or m[1] in seen or not t or t[1] < "2026-06-15": continue
            seen.add(m[1])
            if not re.search(r"\d+\.\d+\.\d+", m[1]) or re.search(r"inputs|runtime-|tools-", m[1]): continue
            x = H.unescape(re.sub(r"<[^>]+>", "", s)); pre = ">Pre-release<" in s
            n = bool(re.search(r"nightly-20\d\d-", x)); r = re.search(r"(?:Needs |Requires |Use |with |on |uses )?Roc (?:release |version )?`?v?0\.1\.0[-_A-Za-z0-9]*`?[^\n]{0,60}", x)
            if pre: pre_t += 1; pre_n += n
            else: tot += 1; named += n
            for k in re.findall(r"[^.\n]{0,40}nightly-20\d\d-[^\n]{0,60}", x)[:1]: forms[re.sub(r"nightly-\S+", "N", re.sub(r"\s+", " ", k)).strip()[:70]] += 1
            if r: rel.append((repo, m[1], "PRE" if pre else "", t[1][:10], r[0][:110]))
            if not pre and (repo not in new or t[1] > new[repo][0]): new[repo] = (t[1], n, m[1])
print("final releases since 2026-06-15:", tot, "name a nightly:", named, "| prereleases:", pre_t, "name a nightly:", pre_n)
print("newest final per repo:", len(new), "name a nightly:", sum(v[1] for v in new.values()))
print(*rel, sep="\n")
print(*forms.most_common(14), sep="\n")
