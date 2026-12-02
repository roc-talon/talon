# The hash rule of slice 279a (A2) in Python, an oracle for the test vectors. No value comes from the Roc code.
A = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
def roc(n):
    s = ""
    while n:
        n, r = divmod(n, 58); s = A[r] + s
    return s or "1"
def hash_text(t):
    if len(t.encode()) < 32: return ("Short",)
    if len(t.encode()) > 44 or any(c not in A for c in t): return ("NotHash",)
    n = 0
    for c in t: n = n * 58 + A.index(c)
    if n >= 2 ** 256: return ("NotHash",)
    if roc(n) != t: return ("Padded", roc(n))
    return ("Ok", t)
if __name__ == "__main__":
    import sys
    for t in sys.argv[1:]: print(t, len(t), hash_text(t))
