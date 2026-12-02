# Vectors of the W0 tests of slice 273a: the roc text of a hash is the base58 of the NUMBER (no leading 1).
# The padded text is "1" * (leading zero bytes) + roc text. No value comes from the Roc code.
import hashlib
A = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
def roc(b):
    n = int.from_bytes(b, "big"); s = ""
    while n: n, r = divmod(n, 58); s = A[r] + s
    return s or "1"
def unroc(t):
    n = 0
    for c in t: n = n * 58 + A.index(c)
    return n.to_bytes(32, "big")
def pad(b):
    z = len(b) - len(b.lstrip(b"\0")); return "1" * z + roc(b)
def lst(b): return "[" + ", ".join(map(str, b)) + "]"
sat = unroc("3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu")
assert sat.hex().startswith("00bf460b")
vs = {
 "z0": hashlib.sha256(b"273a-z0").digest(),
 "z0_43": bytes([3]) + hashlib.sha256(b"273a-z0-43").digest()[:31],
 "z1": bytes([0]) + hashlib.sha256(b"273a-z1").digest()[:31],
 "z2": bytes([0, 0]) + hashlib.sha256(b"273a-z2").digest()[:30],
 "sat": sat,
}
for k, b in vs.items():
    assert b[0] != 0 or k != "z0"
    print(f"{k}: bytes={lst(b)}\n  roc={roc(b)} ({len(roc(b))})\n  padded={pad(b)} ({len(pad(b))})")

# ids (R-IK2): sha256(kind byte + bytes)[:8], big-endian, signed. Self check against the id of ReadsTest.roc b1.
def nid(b):
    return int.from_bytes(hashlib.sha256(b"\x01" + b).digest()[:8], "big", signed=True)
assert nid(bytes(range(32))) == 5265119941757224538
print("ids")
for k, b in vs.items():
    print(k, nid(b))
live = {"star": "H3eSzfPVYWLuu72sYBELu47Au5orUA34FBPBfeW88qaX", "star2": "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA", "semver": "BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i"}
for k, t in live.items():
    b = unroc(t); assert roc(b) == t and b[0] != 0
    print(k, t, nid(b), lst(b))
