# Slice 304: change the roc pin in the main.roc of a bundle (tar.zst made by `roc bundle`), and print the hash name of the new archive from a BLAKE3 hex digest.
# Usage: repack.py patch <in.tar.zst> <out.tar.zst> <old pin> <new pin>      (needs the zstd tool; same tar members, mtime 0, owner 0)
#        repack.py name <blake3 hex>                                          (the base58 name of the digest, as `roc bundle` names an archive)
import io, subprocess, sys, tarfile

if sys.argv[1] == "name":
    alphabet = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
    n = int(sys.argv[2], 16)
    s = ""
    while n:
        n, r = divmod(n, 58)
        s = alphabet[r] + s
    print(s)
else:
    _, _, src, dst, old, new = sys.argv
    raw = subprocess.run(["zstd", "-dc", src], check=True, capture_output=True).stdout
    out = io.BytesIO()
    with tarfile.open(fileobj=io.BytesIO(raw)) as tin, tarfile.open(fileobj=out, mode="w", format=tarfile.USTAR_FORMAT) as tout:
        for m in tin.getmembers():
            data = tin.extractfile(m).read()
            if m.name == "main.roc":
                assert old.encode() in data
                data = data.replace(old.encode(), new.encode())
            m.size = len(data)
            tout.addfile(m, io.BytesIO(data))
    comp = subprocess.run(["zstd", "-q", "-c", "-19"], input=out.getvalue(), check=True, capture_output=True).stdout
    open(dst, "wb").write(comp)
