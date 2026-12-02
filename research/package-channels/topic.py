#!/usr/bin/env python3
"""Print cached Zulip topic files (fetched from raw.githubusercontent.com/roc-lang/zulip-export/HEAD/zulip_json/<stream>/<topic>.json): topic.py <file>... ; option --grep <regex> filters messages."""
import json, sys, re, html, datetime
a = sys.argv[1:]; g = None
if a and a[0] == "--grep": g = re.compile(a[1], re.I); a = a[2:]
for f in a:
    d = json.load(open(f)); L = d if isinstance(d, list) else d.get("messages", d.get("data", []))
    print("###", f, len(L))
    for m in L:
        m = m if isinstance(m, dict) else {}
        c = html.unescape(re.sub(r"<[^>]+>", "", m.get("content", "")))
        t = datetime.datetime.fromtimestamp(m.get("timestamp", 0), datetime.UTC).strftime("%Y-%m-%d %H:%M")
        if not g or g.search(c): print(f"[{t} #{m.get('id')}] {m.get('sender_full_name')}: {c[:900]}")
