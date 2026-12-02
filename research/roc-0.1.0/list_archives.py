# Lists every member of each release archive (no extraction): path, type, mode, size, link target.
# Usage: python3 -I research/roc-0.1.0/list_archives.py <archive>...
import sys, tarfile, zipfile
for p in sys.argv[1:]:
    print("==", p.rsplit("/", 1)[-1])
    if p.endswith(".zip"):
        with zipfile.ZipFile(p) as z:
            for i in z.infolist():
                mode = (i.external_attr >> 16) & 0o177777
                print(f"{oct(mode)} {i.file_size:>10} {i.filename}")
    else:
        with tarfile.open(p) as t:
            for m in t.getmembers():
                k = "d" if m.isdir() else "l" if m.issym() else "h" if m.islnk() else "f"
                print(f"{k} {oct(m.mode)} {m.size:>10} {m.name}" + (f" -> {m.linkname}" if k in "lh" else ""))
