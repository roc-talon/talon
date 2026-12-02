# One-time migration of the W2 cases of worker/tests/cases (slice 273a): the fixture hash h1 (32 bytes 0..31, one leading zero byte) was written
# in the padded form `1thX6...`; the text of roc is `thX6...` (Design Q658). The ETag of a body is sha256(body)[:32] (Reads.etag_of), so each ETag of a changed body is made again.
import glob, hashlib, json, os, re, sys
ROOT = sys.argv[1]
OLD, NEW = "1thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE", "thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE"
dirs = sorted({os.path.dirname(f).removesuffix("/expect") for f in glob.glob(ROOT + "/worker/tests/cases/**/*", recursive=True) if os.path.isfile(f) and OLD in open(f, errors="ignore").read()})
for d in dirs:
    files = [f for f in glob.glob(d + "/**/*", recursive=True) if os.path.isfile(f)]
    etag_map = {}
    resp = d + "/expect/responses.jsonl"
    if os.path.exists(resp):
        for line in open(resp):
            r = json.loads(line)
            e = r.get("headers", {}).get("etag")
            if e and r["status"] == 200 and OLD in r["body"]:
                etag_map[e] = '"' + hashlib.sha256(r["body"].replace(OLD, NEW).encode()).hexdigest()[:32] + '"'
    for f in files:
        t = open(f).read()
        u = t.replace(OLD, NEW)
        for a, b in etag_map.items():
            u = u.replace(a, b).replace(a.replace('"', '\\"'), b.replace('"', '\\"'))
        if u != t:
            open(f, "w").write(u)
    print(os.path.relpath(d, ROOT), len(etag_map))
