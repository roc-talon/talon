"""Slice 325 survey of README Markdown: sizes, raw HTML tags, images, links, fences, tables.
Usage: python3 -I research/slice-325/survey.py <dir with *.md>
Counts are rough (regex, fenced code skipped), good enough to choose the design."""
import os
import re
import sys
from collections import Counter

d = sys.argv[1]
files = sorted(f for f in os.listdir(d) if f.endswith(".md"))
tag_files = Counter()  # files that use each raw HTML tag
tag_uses = Counter()
sizes = []
img_hosts = Counter()
rel_img = 0
rel_link = 0
files_rel = set()
tables = 0
task = 0
fence_langs = Counter()
html_files = set()
details = []
align = set()
for f in files:
    text = open(os.path.join(d, f), encoding="utf-8", errors="replace").read()
    sizes.append((len(text.encode()), f))
    # drop fenced code
    out, infence = [], False
    for line in text.split("\n"):
        m = re.match(r"^\s{0,3}(```+|~~~+)\s*([\w+-]*)", line)
        if m:
            if not infence:
                fence_langs[m.group(2) or "(none)"] += 1
            infence = not infence
            continue
        if not infence:
            out.append(line)
    body = "\n".join(out)
    body_nocode = re.sub(r"`[^`\n]*`", "", body)
    seen = set()
    for m in re.finditer(r"<([a-zA-Z][a-zA-Z0-9]*)\b([^>]*)>", body_nocode):
        t = m.group(1).lower()
        if t in ("http", "https", "mailto"):
            continue
        tag_uses[t] += 1
        seen.add(t)
        if re.search(r"\balign\s*=", m.group(2)):
            align.add(f)
    for t in seen:
        tag_files[t] += 1
    if seen:
        html_files.add(f)
    for m in re.finditer(r"!\[[^\]]*\]\(\s*<?([^)\s>]+)", body_nocode):
        u = m.group(1)
        if re.match(r"https?://", u):
            img_hosts[re.sub(r"https?://([^/]+).*", r"\1", u)] += 1
        else:
            rel_img += 1
            files_rel.add(f)
    for m in re.finditer(r"<img[^>]*\bsrc\s*=\s*[\"']([^\"']+)", body_nocode, re.I):
        u = m.group(1)
        if re.match(r"https?://", u):
            img_hosts[re.sub(r"https?://([^/]+).*", r"\1", u)] += 1
        else:
            rel_img += 1
            files_rel.add(f)
    for m in re.finditer(r"(?<!!)\[[^\]]*\]\(\s*<?([^)\s>]+)", body_nocode):
        u = m.group(1)
        if not re.match(r"(https?:|mailto:|#)", u):
            rel_link += 1
            files_rel.add(f)
    if re.search(r"^\s*\|?\s*:?-{3,}:?\s*\|", body, re.M):
        tables += 1
    if re.search(r"^\s*[-*] \[[ xX]\] ", body, re.M):
        task += 1

sizes.sort()
n = len(sizes)
print(f"files: {n}")
print(f"size bytes: min {sizes[0][0]}, median {sizes[n // 2][0]}, p90 {sizes[int(n * 0.9)][0]}, max {sizes[-1][0]} ({sizes[-1][1]})")
print("largest:", ", ".join(f"{s} {f}" for s, f in sizes[-5:]))
print(f"files with raw HTML: {len(html_files)}")
print("raw HTML tags (files using it / uses):")
for t, c in tag_files.most_common():
    print(f"  {t}: {c} / {tag_uses[t]}")
print(f"files with align= attribute: {len(align)}")
print(f"image hosts (absolute): {dict(img_hosts.most_common())}")
print(f"relative images: {rel_img}; relative links: {rel_link}; files with a relative URL: {len(files_rel)}")
print(f"files with a GFM table: {tables}; with a task list: {task}")
print(f"fence info words: {dict(fence_langs.most_common())}")
